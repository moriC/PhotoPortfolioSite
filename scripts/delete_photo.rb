#!/usr/bin/env ruby
# frozen_string_literal: true

require 'yaml'
require 'fileutils'
require_relative 'lib/place_helper'
require_relative 'lib/photo_store'
require_relative 'lib/page_generator'

THUMB_DIR = 'assets/images/thumbs'
FULL_DIR  = 'assets/images/full'
DATA_FILE = PhotoStore::DATA_FILE

def usage_and_exit
  puts <<~USAGE
    使い方:
      ruby scripts/delete_photo.rb <写真ID> [写真ID2 ...] [--force]

    例:
      1枚削除:   ruby scripts/delete_photo.rb L1012939
      複数削除:  ruby scripts/delete_photo.rb L1012939 L1012940
      確認なし:  ruby scripts/delete_photo.rb L1012939 --force
  USAGE
  exit 1
end

force_flag = ARGV.delete('--force')
target_ids = ARGV.map { |arg| File.basename(arg, '.*') }.uniq

usage_and_exit if target_ids.empty?

begin
  photos = PhotoStore.load_photos(DATA_FILE, allow_missing: false)
  PlaceHelper.load_custom_slugs
rescue PhotoStore::MissingFileError, PhotoStore::InvalidFormatError, PlaceHelper::InvalidSlugFileError => e
  warn "エラー: #{e.message}"
  exit 1
end

matched_photos = photos.select { |p| target_ids.include?(p['id']) }
missing_ids = target_ids - matched_photos.map { |p| p['id'] }

missing_ids.each do |id|
  warn "警告: ID '#{id}' は #{DATA_FILE} に登録されていません（画像ファイルのみ残っている場合は削除します）。"
end

orphan_thumbs = target_ids.flat_map { |id| Dir.glob(File.join(THUMB_DIR, "#{id}.*")) }.select { |f| File.file?(f) }.uniq
orphan_fulls  = target_ids.flat_map { |id| Dir.glob(File.join(FULL_DIR, "#{id}.*")) }.select { |f| File.file?(f) }.uniq

if matched_photos.empty? && orphan_thumbs.empty? && orphan_fulls.empty?
  warn '削除対象のデータ・ファイルが見つかりませんでした。'
  exit 1
end

puts '=== 削除対象 ==='
matched_photos.each do |p|
  puts "  - #{p['id']} | #{p['title']} (#{p['date_label']} / #{p['location'] || '場所なし'})"
end
(orphan_thumbs + orphan_fulls).each do |f|
  puts "  - [ファイル] #{f}"
end
puts ''

unless force_flag
  print '上記の写真データと関連ファイルを削除してよろしいですか？ [y/N]: '
  answer = $stdin.gets&.strip&.downcase
  unless answer == 'y'
    puts '処理を中止しました。'
    exit 0
  end
end

# 1. 画像ファイルの削除（.avif / .webp 等すべて対象）
deleted_files = orphan_thumbs + orphan_fulls
FileUtils.rm_f(deleted_files)
puts "Deleted #{deleted_files.size} image file(s)."

# 2. _data/photos.yml から該当エントリを除外
photos.reject! { |p| target_ids.include?(p['id']) }

# 3. 年月別・タグ別ページの再生成（0枚になった月・タグは自動消去）
PageGenerator.rebuild_all!(photos)

# 4. 撮影エリア別ページ・_data/places.yml・place_slug の再生成（0枚になったエリアは自動消去）
PlaceHelper.rebuild_places!(photos)
File.write(DATA_FILE, photos.to_yaml)
puts "Updated #{DATA_FILE} (remaining: #{photos.size} photos)."
puts 'Regenerated archive, tag, and place pages.'
puts '完了しました。'
