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

SOURCE_DIR    = 'source_photos'
THUMB_DIR     = 'assets/images/thumbs'
FULL_DIR      = 'assets/images/full'
THUMB_QUALITY = '75'
FULL_QUALITY  = '85'
DATA_FILE     = PhotoStore::DATA_FILE
GEO_CACHE     = '_data/geo_cache.json'
DELETE_SOURCE = true # 処理完了後に source_photos 内のJPGを自動削除する

FileUtils.mkdir_p([SOURCE_DIR, THUMB_DIR, FULL_DIR, '_data'])

# 既存データを読み込み（これをベースに追記・更新する）
begin
  existing_photos = PhotoStore.load_photos(DATA_FILE, allow_missing: true)
  PlaceHelper.load_custom_slugs
rescue PhotoStore::InvalidFormatError, PlaceHelper::InvalidSlugFileError => e
  warn "エラー: #{e.message}"
  exit 1
end
photo_map = existing_photos.each_with_object({}) { |p, h| h[p['id']] = p }
geo_cache = File.exist?(GEO_CACHE) ? JSON.parse(File.read(GEO_CACHE)) : {}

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

source_files = Dir.glob(File.join(SOURCE_DIR, '*.{jpg,jpeg}'), File::FNM_CASEFOLD).sort
processed_files = []

source_files.each do |file|
  id = File.basename(file, '.*')
  thumb_path = File.join(THUMB_DIR, "#{id}.avif")
  full_path  = File.join(FULL_DIR, "#{id}.avif")
  thumb_tmp  = File.join(THUMB_DIR, "#{id}.tmp.avif")
  full_tmp   = File.join(FULL_DIR, "#{id}.tmp.avif")

  # 一時ファイルにAVIFを生成し、成功後に本番ファイルと差し替え（旧拡張子も削除）
  puts "Converting: #{id}.avif"
  begin
    run_cmd('magick', file, '-auto-orient', '-resize', '1000x1000>', '-strip', '-quality', THUMB_QUALITY, thumb_tmp)
    run_cmd('magick', file, '-auto-orient', '-resize', '2400x2400>', '-strip', '-quality', FULL_QUALITY, full_tmp)
  rescue StandardError
    FileUtils.rm_f([thumb_tmp, full_tmp])
    raise
  end

  FileUtils.mv(thumb_tmp, thumb_path)
  FileUtils.mv(full_tmp, full_path)
  old_thumbs = Dir.glob(File.join(THUMB_DIR, "#{id}.*")) - [thumb_path]
  old_fulls  = Dir.glob(File.join(FULL_DIR, "#{id}.*")) - [full_path]
  FileUtils.rm_f(old_thumbs + old_fulls)

  exif_json = run_cmd(
    'exiftool', '-j', '-n',
    '-DateTimeOriginal', '-CreateDate',
    '-Model', '-LensModel',
    '-FocalLength', '-FocalLengthIn35mmFormat',
    '-FNumber', '-ExposureTime', '-ISO',
    '-GPSLatitude', '-GPSLongitude',
    '-Subject', '-Title',
    file
  )
  exif = JSON.parse(exif_json).first || {}

  raw_date = exif['DateTimeOriginal'] || exif['CreateDate']
  parsed_date = if raw_date
                  Time.strptime(raw_date.to_s[0, 19], '%Y:%m:%d %H:%M:%S')
                else
                  File.mtime(file)
                end

  focal = exif['FocalLengthIn35mmFormat'] || exif['FocalLength']
  focal_str = focal ? "#{focal.to_f.round}mm" : nil
  f_str = exif['FNumber'] ? "f/#{exif['FNumber'].to_f.round(1).to_s.sub(/\.0$/, '')}" : nil
  s_str = format_shutter(exif['ExposureTime'])
  iso_str = exif['ISO'] ? "ISO #{exif['ISO']}" : nil

  exif_parts = [exif['Model'], focal_str, f_str, s_str, iso_str].compact

  # 同じIDがすでにあれば、手動編集済みのメタデータ・既存GPS地名を引き継ぐ
  prev = photo_map[id] || {}
  location = reverse_geocode(exif['GPSLatitude'], exif['GPSLongitude'], geo_cache)
  if location.nil? && prev['location']
    location = prev['location']
    warn "警告: #{id} にGPS情報がない（または取得できない）ため、既存の location ('#{location}') を引き継ぎます。"
  end

  exif_tags = Array(exif['Subject']).map(&:to_s).reject(&:empty?)
  tags = prev['tags'] && !prev['tags'].empty? ? prev['tags'] : exif_tags
  title = if prev['title'] && prev['title'] != id
            prev['title']
          else
            exif['Title'] || id
          end

  photo_map[id] = {
    'id'            => id,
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

  processed_files << file
end

# 撮影日時（date）の降順、同時刻（連写など）は ID 降順でソート
photos = PhotoStore.sort_photos(photo_map.values)

File.write(GEO_CACHE, JSON.pretty_generate(geo_cache))

# 年月別・タグ別ページの再生成
counts = PageGenerator.rebuild_all!(photos)
puts "Generated #{counts[:archives]} archive pages"
puts "Generated #{counts[:tags]} tag pages"

PlaceHelper.rebuild_places!(photos)
File.write(DATA_FILE, photos.to_yaml)

puts "Updated #{DATA_FILE} (total: #{photos.size} photos, added/updated: #{processed_files.size})"
if photos.empty?
  puts "#{DATA_FILE} に写真データがありません。"
else
  puts "  最新（先頭）: #{photos.first['date']} (#{photos.first['id']})"
  puts "  最古（末尾）: #{photos.last['date']} (#{photos.last['id']})"
end

# すべて正常に完了したら source_photos のJPGを削除
if DELETE_SOURCE && !processed_files.empty?
  FileUtils.rm_f(processed_files)
  puts "Cleaned up #{processed_files.size} source file(s) from #{SOURCE_DIR}/"
end
