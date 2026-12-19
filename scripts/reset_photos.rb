#!/usr/bin/env ruby
# frozen_string_literal: true

require 'yaml'
require 'fileutils'
require_relative 'lib/photo_store'
require_relative 'lib/page_generator'

THUMB_DIR        = 'assets/images/thumbs'
FULL_DIR         = 'assets/images/full'
DATA_FILE        = PhotoStore::DATA_FILE
PLACES_FILE      = '_data/places.yml'
GEO_CACHE        = '_data/geo_cache.json'
PLACE_SLUGS_FILE = '_data/place_slugs.yml'
ARCHIVE_DIR      = PageGenerator::ARCHIVE_DIR
TAG_DIR          = PageGenerator::TAG_DIR
PLACE_DIR        = 'places'

force_flag = ARGV.delete('--force')

unless ARGV.empty?
  warn "エラー: 不明なオプションです -> #{ARGV.join(' ')}"
  warn '使い方: ruby scripts/reset_photos.rb [--force]'
  exit 1
end

unless force_flag
  puts '変換済み画像・アーカイブ・タグ・エリア別ページ・photos.yml / places.yml をすべて初期化します。'
  puts '（source_photos/・.gitkeep・geo_cache.json・place_slugs.yml は保持されます）'
  print "実行するには 'RESET' と入力してください: "
  answer = $stdin.gets&.strip
  unless answer == 'RESET'
    puts '処理を中止しました。'
    exit 0
  end
end

FileUtils.mkdir_p([THUMB_DIR, FULL_DIR, ARCHIVE_DIR, TAG_DIR, PLACE_DIR, '_data'])

# 変換済み画像を削除（Dir.glob('*') のため .gitkeep などの隠しファイルは保持）
FileUtils.rm_f(Dir.glob(File.join(THUMB_DIR, '*')).select { |f| File.file?(f) })
FileUtils.rm_f(Dir.glob(File.join(FULL_DIR, '*')).select { |f| File.file?(f) })

# 生成済みページを削除
FileUtils.rm_rf(Dir.glob(File.join(ARCHIVE_DIR, '*.md')))
FileUtils.rm_rf(Dir.glob(File.join(TAG_DIR, '*.md')))
FileUtils.rm_rf(Dir.glob(File.join(PLACE_DIR, '*.md')))

# メタデータと撮影エリア一覧を空配列で初期化
File.write(DATA_FILE, [].to_yaml)
File.write(PLACES_FILE, [].to_yaml)
puts "Reset #{DATA_FILE} and #{PLACES_FILE} to empty lists."

puts "Preserved #{GEO_CACHE}." if File.exist?(GEO_CACHE)
puts "Preserved #{PLACE_SLUGS_FILE}." if File.exist?(PLACE_SLUGS_FILE)
puts '完了しました。'
