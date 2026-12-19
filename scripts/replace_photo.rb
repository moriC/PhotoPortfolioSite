#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'yaml'
require 'fileutils'
require 'open3'
require 'net/http'
require 'uri'
require 'time'
require_relative 'lib/place_helper'
require_relative 'lib/photo_store'
require_relative 'lib/page_generator'

THUMB_DIR     = 'assets/images/thumbs'
FULL_DIR      = 'assets/images/full'
THUMB_QUALITY = '75'
FULL_QUALITY  = '85'
DATA_FILE     = PhotoStore::DATA_FILE
GEO_CACHE     = '_data/geo_cache.json'

def usage_and_exit
  puts <<~USAGE
    使い方:
      1. ファイル名が同じ場合:
         ruby scripts/replace_photo.rb <新しいJPGのパス>
         例: ruby scripts/replace_photo.rb ~/Desktop/L1012939.jpg

      2. 別名のJPGで既存IDを差し替える場合:
         ruby scripts/replace_photo.rb <差し替え対象のID> <新しいJPGのパス>
         例: ruby scripts/replace_photo.rb L1012939 ~/Desktop/L1012939-2.jpg

      オプション:
         --delete  差し替え完了後に元のJPGファイルを削除する
  USAGE
  exit 1
end

delete_flag = ARGV.delete('--delete')

case ARGV.size
when 1
  new_jpg   = File.expand_path(ARGV[0])
  target_id = File.basename(new_jpg, '.*')
when 2
  target_id = File.basename(ARGV[0], '.*')
  new_jpg   = File.expand_path(ARGV[1])
else
  usage_and_exit
end

unless File.exist?(new_jpg)
  warn "エラー: ファイルが見つかりません -> #{new_jpg}"
  exit 1
end

begin
  photos = PhotoStore.load_photos(DATA_FILE, allow_missing: false)
  PlaceHelper.load_custom_slugs
rescue PhotoStore::MissingFileError, PhotoStore::InvalidFormatError, PlaceHelper::InvalidSlugFileError => e
  warn "エラー: #{e.message}"
  exit 1
end

target_index = photos.find_index { |p| p['id'] == target_id }

unless target_index
  warn "エラー: ID '#{target_id}' は #{DATA_FILE} に登録されていません。"
  exit 1
end

def run_cmd(*cmd)
  stdout, stderr, status = Open3.capture3(*cmd)
  raise "Command failed: #{cmd.join(' ')}\n#{stderr}" unless status.success?

  stdout
end

def format_shutter(val)
  return nil if val.nil?

  f = val.to_f
  return nil if f <= 0

  if f < 1.0
    "1/#{(1.0 / f).round}s"
  else
    f == f.to_i ? "#{f.to_i}s" : "#{f.round(1)}s"
  end
end

def reverse_geocode(lat, lng, cache)
  return nil if lat.nil? || lng.nil?

  key = "#{lat.to_f.round(3)},#{lng.to_f.round(3)}"
  return cache[key] if cache.key?(key)

  uri = URI("https://geoapi.heartrails.com/api/json?method=searchByGeoLocation&x=#{lng}&y=#{lat}")
  res = Net::HTTP.get_response(uri)
  if res.is_a?(Net::HTTPSuccess)
    data = JSON.parse(res.body)
    loc = data.dig('response', 'location', 0)
    if loc
      place = "#{loc['prefecture']} #{loc['city']}".strip
      cache[key] = place
      sleep 0.3
      return place
    end
  end
  cache[key] = nil
  nil
rescue StandardError => e
  warn "Geocode warning (#{key}): #{e.message}"
  nil
end

# 1. 一時ファイルにAVIFを生成し、成功後に本番ファイルと差し替え（WebP等の旧拡張子も削除）
FileUtils.mkdir_p([THUMB_DIR, FULL_DIR])
thumb_path = File.join(THUMB_DIR, "#{target_id}.avif")
full_path  = File.join(FULL_DIR, "#{target_id}.avif")
thumb_tmp  = File.join(THUMB_DIR, "#{target_id}.tmp.avif")
full_tmp   = File.join(FULL_DIR, "#{target_id}.tmp.avif")

puts "Replacing #{target_id} with #{File.basename(new_jpg)}..."
begin
  run_cmd('magick', new_jpg, '-auto-orient', '-resize', '1000x1000>', '-strip', '-quality', THUMB_QUALITY, thumb_tmp)
  run_cmd('magick', new_jpg, '-auto-orient', '-resize', '2400x2400>', '-strip', '-quality', FULL_QUALITY, full_tmp)
rescue StandardError
  FileUtils.rm_f([thumb_tmp, full_tmp])
  raise
end

FileUtils.mv(thumb_tmp, thumb_path)
FileUtils.mv(full_tmp, full_path)
old_thumbs = Dir.glob(File.join(THUMB_DIR, "#{target_id}.*")) - [thumb_path]
old_fulls  = Dir.glob(File.join(FULL_DIR, "#{target_id}.*")) - [full_path]
FileUtils.rm_f(old_thumbs + old_fulls)

# 2. EXIF・GPSの再抽出
geo_cache = File.exist?(GEO_CACHE) ? JSON.parse(File.read(GEO_CACHE)) : {}

exif_json = run_cmd(
  'exiftool', '-j', '-n',
  '-DateTimeOriginal', '-CreateDate',
  '-Model', '-LensModel',
  '-FocalLength', '-FocalLengthIn35mmFormat',
  '-FNumber', '-ExposureTime', '-ISO',
  '-GPSLatitude', '-GPSLongitude',
  '-Subject', '-Title',
  new_jpg
)
exif = JSON.parse(exif_json).first || {}

raw_date = exif['DateTimeOriginal'] || exif['CreateDate']
parsed_date = if raw_date
                Time.strptime(raw_date.to_s[0, 19], '%Y:%m:%d %H:%M:%S')
              else
                File.mtime(new_jpg)
              end

focal = exif['FocalLengthIn35mmFormat'] || exif['FocalLength']
focal_str = focal ? "#{focal.to_f.round}mm" : nil
f_str = exif['FNumber'] ? "f/#{exif['FNumber'].to_f.round(1).to_s.sub(/\.0$/, '')}" : nil
s_str = format_shutter(exif['ExposureTime'])
iso_str = exif['ISO'] ? "ISO #{exif['ISO']}" : nil

exif_parts = [exif['Model'], focal_str, f_str, s_str, iso_str].compact

# 3. 手動設定済みのメタデータを保持しつつ更新
prev = photos[target_index]
location = reverse_geocode(exif['GPSLatitude'], exif['GPSLongitude'], geo_cache)
if location.nil? && prev['location']
  location = prev['location']
  warn "警告: 新しいJPGにGPS情報がない（または取得できない）ため、既存の location ('#{location}') を引き継ぎます。"
end

exif_tags = Array(exif['Subject']).map(&:to_s).reject(&:empty?)
tags = prev['tags'] && !prev['tags'].empty? ? prev['tags'] : exif_tags
title = if prev['title'] && prev['title'] != target_id
          prev['title']
        else
          exif['Title'] || target_id
        end

photos[target_index] = {
  'id'            => target_id,
  'title'         => title,
  'date'          => parsed_date.strftime('%Y-%m-%d %H:%M:%S'),
  'date_label'    => parsed_date.strftime('%Y.%m.%d'),
  'year_month'    => parsed_date.strftime('%Y-%m'),
  'thumb'         => "/#{thumb_path}",
  'full'          => "/#{full_path}",
  'exif'          => exif_parts.join(' · '),
  'location'      => location,
  'location_en'   => prev['location_en'],
  'lfi_selection' => prev['lfi_selection'],
  'lfi_url'       => prev['lfi_url'],
  'tags'          => tags
}

photos = PhotoStore.sort_photos(photos)
PlaceHelper.rebuild_places!(photos)
File.write(DATA_FILE, photos.to_yaml)
File.write(GEO_CACHE, JSON.pretty_generate(geo_cache))

# 4. 年月別・タグ別ページの整合性を再生成
PageGenerator.rebuild_all!(photos)

# 5. source_photos 内のファイル、または --delete 指定時は元JPGを削除
if delete_flag || File.dirname(new_jpg) == File.expand_path('source_photos')
  FileUtils.rm_f(new_jpg)
  puts "Cleaned up source file: #{new_jpg}"
end

puts "Done! Replaced #{target_id} successfully."
