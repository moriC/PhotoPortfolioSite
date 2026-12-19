# frozen_string_literal: true

require 'yaml'
require 'fileutils'

module PlaceHelper
  PLACE_DIR        = 'places'
  PLACES_FILE      = '_data/places.yml'
  PLACE_SLUGS_FILE = '_data/place_slugs.yml'

  class InvalidSlugFileError < StandardError; end

  PREFECTURE_SLUGS = {
    '北海道' => 'hokkaido',
    '青森県' => 'aomori',    '岩手県' => 'iwate',     '宮城県' => 'miyagi',
    '秋田県' => 'akita',     '山形県' => 'yamagata',  '福島県' => 'fukushima',
    '茨城県' => 'ibaraki',   '栃木県' => 'tochigi',   '群馬県' => 'gunma',
    '埼玉県' => 'saitama',   '千葉県' => 'chiba',     '東京都' => 'tokyo',
    '神奈川県' => 'kanagawa',
    '新潟県' => 'niigata',   '富山県' => 'toyama',    '石川県' => 'ishikawa',
    '福井県' => 'fukui',     '山梨県' => 'yamanashi', '長野県' => 'nagano',
    '岐阜県' => 'gifu',      '静岡県' => 'shizuoka',  '愛知県' => 'aichi',
    '三重県' => 'mie',       '滋賀県' => 'shiga',     '京都府' => 'kyoto',
    '大阪府' => 'osaka',     '兵庫県' => 'hyogo',     '奈良県' => 'nara',
    '和歌山県' => 'wakayama',
    '鳥取県' => 'tottori',   '島根県' => 'shimane',   '岡山県' => 'okayama',
    '広島県' => 'hiroshima', '山口県' => 'yamaguchi',
    '徳島県' => 'tokushima', '香川県' => 'kagawa',    '愛媛県' => 'ehime',
    '高知県' => 'kochi',
    '福岡県' => 'fukuoka',   '佐賀県' => 'saga',      '長崎県' => 'nagasaki',
    '熊本県' => 'kumamoto',  '大分県' => 'oita',      '宮崎県' => 'miyazaki',
    '鹿児島県' => 'kagoshima', '沖縄県' => 'okinawa'
  }.freeze

  PREFECTURE_ORDER = PREFECTURE_SLUGS.keys.freeze

  TOKYO_WARD_SLUGS = {
    '千代田区' => 'chiyoda',    '中央区' => 'chuo',       '港区' => 'minato',
    '新宿区'   => 'shinjuku',   '文京区' => 'bunkyo',     '台東区' => 'taito',
    '墨田区'   => 'sumida',     '江東区' => 'koto',       '品川区' => 'shinagawa',
    '目黒区'   => 'meguro',     '大田区' => 'ota',        '世田谷区' => 'setagaya',
    '渋谷区'   => 'shibuya',    '中野区' => 'nakano',     '杉並区' => 'suginami',
    '豊島区'   => 'toshima',    '北区'   => 'kita',       '荒川区' => 'arakawa',
    '板橋区'   => 'itabashi',   '練馬区' => 'nerima',     '足立区' => 'adachi',
    '葛飾区'   => 'katsushika', '江戸川区' => 'edogawa'
  }.freeze

  TOKYO_WARD_ORDER = TOKYO_WARD_SLUGS.keys.freeze

  module_function

  def sort_city_key(pref, city)
    if pref == '東京都'
      ward_idx = TOKYO_WARD_ORDER.index(city)
      return [0, ward_idx, city] if ward_idx
    end

    type_rank = case city
                when /区$/ then 1
                when /市$/ then 2
                when /町$/ then 3
                when /村$/ then 4
                else 5
                end
    [type_rank, 0, city]
  end

  def sanitize_slug(str)
    str.to_s.strip.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-+|-+$/, '')
  end

  def load_custom_slugs
    return {} unless File.exist?(PLACE_SLUGS_FILE)
    data = YAML.load_file(PLACE_SLUGS_FILE)
    data.is_a?(Hash) ? data.transform_keys { |k| k.to_s.strip } : {}
    return {} if data.nil? || data == false

    unless data.is_a?(Hash)
      raise InvalidSlugFileError, "#{PLACE_SLUGS_FILE} の形式が不正です（Hash形式にしてください）"
    end

    data.transform_keys { |k| k.to_s.strip }
  rescue Psych::SyntaxError => e
    raise InvalidSlugFileError, "#{PLACE_SLUGS_FILE} のYAML構文が不正です: #{e.message}"
  end

  def ensure_slug_file_exists!
    return if File.exist?(PLACE_SLUGS_FILE)
    FileUtils.mkdir_p(File.dirname(PLACE_SLUGS_FILE))
    header = <<~YAML
      # 撮影地の英語スラッグ辞書（47都道府県と東京23区は自動変換されます）
      # 書式: "都道府県 市区町村": "ローマ字（市区町村のみ）"
      # 例:
      # "茨城県 鹿嶋市": "kashima"    -> /places/ibaraki-kashima/
      # "神奈川県 鎌倉市": "kamakura" -> /places/kanagawa-kamakura/
    YAML
    File.write(PLACE_SLUGS_FILE, header)
  end

  # 戻り値: [slug, mapped_boolean]
  def resolve_slug(place, custom_slugs)
    normalized = place.to_s.strip
    pref, city = normalized.split(/\s+/, 2)
    pref_slug = PREFECTURE_SLUGS[pref]

    # 1. _data/place_slugs.yml の手動登録を最優先
    if custom_slugs.key?(normalized)
      raw_city_slug = custom_slugs[normalized].to_s.strip
      unless raw_city_slug.empty?
        city_slug = sanitize_slug(raw_city_slug)
        unless city_slug.empty?
          slug = if pref_slug.nil? || city_slug == pref_slug || city_slug.start_with?("#{pref_slug}-")
                   city_slug
                 else
                   "#{pref_slug}-#{city_slug}"
                 end
          return [slug, true]
        end
      end
    end

    # 2. 都道府県のみの場合
    if city.nil? || city.strip.empty?
      return [pref_slug, true] if pref_slug
      return [normalized.gsub(/\s+/, '-'), false]
    end

    # 3. 東京23区は自動変換
    if pref == '東京都' && TOKYO_WARD_SLUGS.key?(city)
      return ["tokyo-#{TOKYO_WARD_SLUGS[city]}", true]
    end

    # 4. 未登録の場合はビルドが壊れないようフォールバック（後で警告）
    fallback_prefix = pref_slug || pref
    ["#{fallback_prefix}-#{city.strip.gsub(/\s+/, '-')}", false]
  end

  def rebuild_places!(photos)
    ensure_slug_file_exists!
    custom_slugs = load_custom_slugs

    all_places = photos.map { |p| p['location'].to_s.strip }.reject(&:empty?).uniq
    slug_map = {}
    unmapped = []

    all_places.each do |place|
      slug, mapped = resolve_slug(place, custom_slugs)
      slug_map[place] = slug
      unmapped << place unless mapped
    end

    # 未登録の撮影地を _data/place_slugs.yml へ追記（コメント・既存設定は保持）
    new_keys = unmapped.reject { |place| custom_slugs.key?(place) }
    unless new_keys.empty?
      sorted_new = new_keys.sort_by do |place|
        pref, city = place.split(/\s+/, 2)
        [PREFECTURE_ORDER.index(pref) || 999, sort_city_key(pref, city.to_s)]
      end
      content_so_far = File.exist?(PLACE_SLUGS_FILE) ? File.read(PLACE_SLUGS_FILE) : ''
      needs_newline = !content_so_far.empty? && !content_so_far.end_with?("\n")
      File.open(PLACE_SLUGS_FILE, 'a') do |f|
        f.puts '' if needs_newline
        sorted_new.each do |place|
          escaped = place.gsub('\\') { '\\\\' }.gsub('"') { '\"' }
          f.puts %("#{escaped}": "")
        end
      end
    end

    # 各写真の place_slug を最新化（ライトボックスのリンク用）
    photos.each do |p|
      loc = p['location'].to_s.strip
      p['place_slug'] = loc.empty? ? nil : slug_map[loc]
    end

    # スラッグ重複チェック
    collisions = slug_map.group_by { |_k, v| v }.select { |_v, pairs| pairs.size > 1 }
    unless collisions.empty?
      warn 'URLスラッグが重複している撮影地があります:'
      collisions.each do |slug, pairs|
        warn "  /#{slug}/ <- #{pairs.map(&:first).join(', ')}"
      end
    end

    # places/*.md の再生成（ファイル名・URLとも英語）
    FileUtils.mkdir_p(PLACE_DIR)
    FileUtils.rm_rf(Dir.glob(File.join(PLACE_DIR, '*.md')))
    all_places.sort.each do |place|
      slug = slug_map[place]
      content = <<~MD
        ---
        layout: place
        title: "#{place}"
        place_name: "#{place}"
        permalink: /places/#{slug}/
        ---
      MD
      File.write(File.join(PLACE_DIR, "#{slug}.md"), content)
    end

    # _data/places.yml を一般的な順で出力
    grouped_places = Hash.new { |h, k| h[k] = [] }
    all_places.each do |place|
      pref, city = place.split(/\s+/, 2)
      city = pref if city.nil? || city.empty?
      grouped_places[pref] << {
        'full_name' => place,
        'city'      => city,
        'slug'      => slug_map[place]
      }
    end

    sorted_places_data = grouped_places.keys
      .sort_by { |pref| [PREFECTURE_ORDER.index(pref) || 999, pref] }
      .map do |pref|
        cities = grouped_places[pref].sort_by { |c| sort_city_key(pref, c['city']) }
        { 'prefecture' => pref, 'cities' => cities }
      end

    File.write(PLACES_FILE, sorted_places_data.to_yaml)
    puts "Generated #{all_places.size} place pages and updated #{PLACES_FILE}"

    unless unmapped.empty?
      puts ''
      puts "英語スラッグ未設定の撮影地が #{unmapped.size} 件あります:"
      unmapped.sort.each { |place| puts "  - #{place}" }
      puts "  → #{PLACE_SLUGS_FILE} にローマ字を記入してスクリプトを再実行してください。"
    end
  end
end
