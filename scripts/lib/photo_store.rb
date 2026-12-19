# frozen_string_literal: true

require 'yaml'

module PhotoStore
  DATA_FILE = '_data/photos.yml'

  class MissingFileError < StandardError; end
  class InvalidFormatError < StandardError; end

  module_function

  # _data/photos.yml を読み込み、形式を検証してハッシュ配列を返す
  # - allow_missing: true  -> ファイル未作成時は [] を返す（process_photos.rb 用）
  # - allow_missing: false -> ファイル未作成時は MissingFileError（replace_photo.rb 用）
  def load_photos(path = DATA_FILE, allow_missing: false)
    unless File.exist?(path)
      return [] if allow_missing

      raise MissingFileError, "#{path} が見つかりません。"
    end

    loaded = YAML.load_file(path)

    return [] if loaded.nil? || loaded == false

    unless loaded.is_a?(Array) && loaded.all?(Hash)
      raise InvalidFormatError, "#{path} の形式が不正です（ハッシュの配列ではありません）。"
    end

    loaded
  rescue Psych::SyntaxError => e
    raise InvalidFormatError, "#{path} のYAML構文が不正です: #{e.message}"
  end

  # 撮影日時（date）の降順、同時刻（連写など）は ID 降順でソート（非破壊）
  def sort_photos(photos)
    photos.sort_by { |photo| [photo['date'].to_s, photo['id'].to_s] }.reverse
  end
end
