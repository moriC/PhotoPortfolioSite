#!/usr/bin/env ruby
# frozen_string_literal: true

require 'find'
require 'yaml'
require 'open3'
require 'pathname'

EXCLUDED_DIRS = %w[.git vendor _site .bundle .jekyll-cache node_modules].freeze
TEXT_SKIP_REL_DIRS = %w[source_photos incoming assets/images].freeze
BINARY_EXTS = %w[
  .jpg .jpeg .png .gif .webp .avif .dng .raw .tif .tiff .heic .ico .bmp
  .pdf .zip .tar .gz .tgz .bz2 .xz .7z
  .mp4 .mov .m4v .mp3 .wav .woff .woff2 .ttf .otf .eot
].freeze
MAX_TEXT_SIZE = 1_048_576 # 1MB
SITE_FORBIDDEN = %w[
  scripts test source_photos incoming vendor
  Rakefile Gemfile Gemfile.lock README.md
].freeze
TEMPLATE_CANDIDATES = %w[
  _posts _post _drafts about.markdown about.md index.markdown 404.html feed.xml
].freeze
TEMP_FILE_PATTERN = /\A\.DS_Store\z|\.(?:bak|orig)\z|\.tmp|~\z/.freeze

def section(title)
  puts "\n=== #{title} ==="
end

def human_size(bytes)
  units = %w[B KB MB GB TB]
  size = bytes.to_f
  unit = units.shift
  while size >= 1024.0 && !units.empty?
    size /= 1024.0
    unit = units.shift
  end
  unit == 'B' ? "#{bytes} B" : format('%.1f %s', size, unit)
end

def dir_size(path)
  total = 0
  Find.find(path) do |entry|
    stat = File.lstat(entry)
    total += stat.size if stat.file?
  rescue Errno::ENOENT, Errno::EACCES, Errno::ELOOP
    next
  end
  total
end

def load_yaml_safe(path)
  return [:missing, nil] unless File.exist?(path)

  [:ok, YAML.load_file(path)]
rescue Psych::SyntaxError, Errno::EACCES => e
  [:error, e.message]
end

def collect_repo_entries(root)
  root_path = Pathname.new(root)
  empty_dirs = []
  temp_files = []
  text_files = {}

  Find.find(root) do |full_path|
    next if full_path == root

    base = File.basename(full_path)
    rel = Pathname.new(full_path).relative_path_from(root_path).to_s

    if File.directory?(full_path) && !File.symlink?(full_path)
      Find.prune if EXCLUDED_DIRS.include?(base)
      begin
        empty_dirs << rel if Dir.empty?(full_path)
      rescue Errno::EACCES
        next
      end
      next
    end

    next unless File.file?(full_path) && !File.symlink?(full_path)

    temp_files << rel if TEMP_FILE_PATTERN.match?(base)

    # テキスト検索対象の読み込み（画像・作業ディレクトリ・巨大ファイル・バイナリは除外）
    next if TEXT_SKIP_REL_DIRS.any? { |prefix| rel == prefix || rel.start_with?("#{prefix}/") }
    next if BINARY_EXTS.include?(File.extname(base).downcase)
    next if (File.size?(full_path) || 0) > MAX_TEXT_SIZE

    raw = File.binread(full_path)
    next if raw.include?("\x00")

    text_files[rel] = raw.force_encoding(Encoding::UTF_8).scrub
  rescue Errno::ENOENT, Errno::EACCES
    next
  end

  [empty_dirs.sort, temp_files.sort, text_files]
end

def count_ref_files(text_files, self_rel, &matcher)
  text_files.count do |rel, content|
    rel != self_rel && matcher.call(content)
  end
end

def report_template_refs(root, text_files)
  section('Jekyll テンプレート・データ参照チェック（0ファイル = 未使用候補）')
  zero_count = 0

  {
    '_includes' => ->(name, _stem) { ->(c) { c.include?(name) } },
    '_layouts'  => ->(_name, stem) {
      pat = /layout:\s*['"]?#{Regexp.escape(stem)}['"]?(?:[ \t\r\n]|$)/
      ->(c) { pat.match?(c) }
    },
    '_sass'     => ->(_name, stem) {
      clean = stem.delete_prefix('_')
      ->(c) { c.include?(clean) }
    },
    '_data'     => ->(name, stem) {
      pat = /site\.data\.#{Regexp.escape(stem)}\b/
      ->(c) { c.include?(name) || pat.match?(c) }
    }
  }.each do |dir, matcher_factory|
    dir_path = File.join(root, dir)
    unless Dir.exist?(dir_path)
      puts "[スキップ] #{dir}/ なし"
      next
    end

    files = []
    Find.find(dir_path) do |p|
      next if p == dir_path || File.directory?(p)
      next if File.basename(p).start_with?('.')

      files << p
    end
    files.sort!

    root_path = Pathname.new(root)
    files.each do |file|
      rel = Pathname.new(file).relative_path_from(root_path).to_s
      name = File.basename(file)
      stem = File.basename(name, File.extname(name))
      hits = count_ref_files(text_files, rel, &matcher_factory.call(name, stem))
      label = hits.zero? ? '[要確認]' : '[参照あり]'
      zero_count += 1 if hits.zero?
      puts format('  %-8s %-38s -> %dファイル', label, rel, hits)
    end
  end

  zero_count
end

def report_photo_integrity(root)
  section('写真データ整合性・孤立・残留ファイル')
  issues = 0

  photos_status, photos_data = load_yaml_safe(File.join(root, '_data/photos.yml'))
  photos = []
  case photos_status
  when :error
    puts "[エラー] _data/photos.yml の読み込み失敗: #{photos_data}"
    issues += 1
  when :missing
    puts '[情報] _data/photos.yml が存在しません'
  when :ok
    if photos_data.nil? || photos_data == false
      photos = []
    elsif photos_data.is_a?(Array)
      photos = photos_data.select { |item| item.is_a?(Hash) }
    else
      puts '[エラー] _data/photos.yml が配列形式ではありません'
      issues += 1
    end
  end

  if photos_status == :ok
    expected = {
      'assets/images/thumbs' => photos.map { |p| File.basename(p['thumb'].to_s) }.reject(&:empty?).to_h { |n| [n, true] },
      'assets/images/full'   => photos.map { |p| File.basename(p['full'].to_s) }.reject(&:empty?).to_h { |n| [n, true] }
    }

    expected.each do |rel_dir, map|
      full_dir = File.join(root, rel_dir)
      next unless Dir.exist?(full_dir)

      orphans = Dir.children(full_dir).reject { |f| f.start_with?('.') || map.key?(f) }.sort
      puts "  孤立・旧拡張子画像 (#{rel_dir}): #{orphans.size}件"
      orphans.each { |f| puts "    - #{rel_dir}/#{f}" }
      issues += orphans.size
    end

    missing_refs = []
    photos.each do |photo|
      %w[thumb full].each do |key|
        val = photo[key].to_s.strip
        next if val.empty? || val.start_with?('http://', 'https://')

        target = File.join(root, val.sub(%r{\A/+}, ''))
        missing_refs << "#{photo['id'] || '(no-id)'} (#{key}): #{val}" unless File.exist?(target)
      end
    end
    puts "  画像リンク切れ (_data/photos.yml 参照先なし): #{missing_refs.size}件"
    missing_refs.each { |line| puts "    - #{line}" }
    issues += missing_refs.size

    locations = photos.map { |p| p['location'].to_s.strip }.reject(&:empty?).uniq
    slugs_status, slugs_data = load_yaml_safe(File.join(root, '_data/place_slugs.yml'))
    case slugs_status
    when :error
      puts "  [エラー] _data/place_slugs.yml の読み込み失敗: #{slugs_data}"
      issues += 1
    when :ok
      if slugs_data.is_a?(Hash)
        unused_keys = slugs_data.keys.map { |k| k.to_s.strip }.reject { |k| locations.include?(k) }.sort
        puts "  現在未使用の辞書キー (_data/place_slugs.yml): #{unused_keys.size}件"
        unused_keys.each { |k| puts "    - #{k}" }
        issues += unused_keys.size
      elsif !slugs_data.nil? && slugs_data != false
        puts '  [エラー] _data/place_slugs.yml が Hash 形式ではありません'
        issues += 1
      end
    end
  end

  %w[source_photos incoming].each do |rel_dir|
    full_dir = File.join(root, rel_dir)
    next unless Dir.exist?(full_dir)

    files = Dir.children(full_dir).reject { |f| f.start_with?('.') }.sort
    puts "  作業フォルダ残留 (#{rel_dir}): #{files.size}件"
    files.each { |f| puts "    - #{rel_dir}/#{f}" }
    issues += files.size
  end

  issues
end

root = File.expand_path(ARGV[0] || Dir.pwd)
unless Dir.exist?(root)
  warn "エラー: ディレクトリが見つかりません: #{root}"
  exit 1
end

puts "監査対象: #{root}"
total_issues = 0

# 1. トップレベルとサイズ・初期テンプレート候補
section('トップレベル一覧と概算サイズ')
Dir.children(root).sort.each do |name|
  full = File.join(root, name)
  kind = File.directory?(full) ? 'DIR ' : 'FILE'
  puts format('  %s %9s  %s', kind, human_size(dir_size(full)), name)
end

section('初期テンプレート由来の代表的な確認対象')
found_templates = 0
TEMPLATE_CANDIDATES.each do |name|
  full = File.join(root, name)
  next unless File.exist?(full)

  found_templates += 1
  if File.directory?(full)
    count = Dir.children(full).size
    puts "  DIR  #{name}/ (中身: #{count}件)"
  else
    puts "  FILE #{name} (#{human_size(File.size(full))})"
  end
end
puts '  なし' if found_templates.zero?

# 2. 空ディレクトリ・一時ファイル・テンプレート参照
empty_dirs, temp_files, text_files = collect_repo_entries(root)

section("空ディレクトリ (#{empty_dirs.size}件)")
empty_dirs.each { |d| puts "  - #{d}/" }
puts '  なし' if empty_dirs.empty?
total_issues += empty_dirs.size

section("OS生成物・バックアップ・一時ファイル候補 (#{temp_files.size}件)")
temp_files.each { |f| puts "  - #{f}" }
puts '  なし' if temp_files.empty?
total_issues += temp_files.size

total_issues += report_template_refs(root, text_files)

# 3. 写真データ整合性
total_issues += report_photo_integrity(root)

# 4. _config.yml exclude と _site/ 混入チェック
section('_config.yml の exclude と _site/ 混入チェック')
cfg_status, cfg_data = load_yaml_safe(File.join(root, '_config.yml'))
if cfg_status == :ok && cfg_data.is_a?(Hash)
  excludes = Array(cfg_data['exclude'])
  puts "  exclude: #{excludes.empty? ? '(未設定)' : excludes.join(', ')}"
elsif cfg_status == :error
  puts "  [エラー] _config.yml の読み込み失敗: #{cfg_data}"
  total_issues += 1
else
  puts '  _config.yml が見つかりません'
end

site_dir = File.join(root, '_site')
if Dir.exist?(site_dir)
  leaked = SITE_FORBIDDEN.select { |name| File.exist?(File.join(site_dir, name)) }
  puts "  _site/ 内の開発用ファイル混入: #{leaked.size}件"
  leaked.each { |name| puts "    - _site/#{name}" }
  total_issues += leaked.size
else
  puts '  _site/ 未生成（確認したい場合は scripts/deploy.sh --dry-run の後に再実行）'
end

# 5. Git 未追跡ファイル
section('Git 未追跡ファイル')
begin
  stdout, stderr, status = Open3.capture3('git', 'status', '--short', '--untracked-files=all', chdir: root)
  if status.success?
    untracked = stdout.lines(chomp: true).select { |l| l.start_with?('?? ') }
    puts "  未追跡ファイル: #{untracked.size}件"
    untracked.each { |l| puts "    #{l}" }
  else
    puts "  [スキップ] git status 実行失敗: #{stderr.strip}"
  end
rescue Errno::ENOENT
  puts '  [スキップ] git コマンドが見つかりません'
end

# まとめ
section('サマリー')
puts "  要確認項目の合計: #{total_issues}件（読み取り専用のためファイルは一切変更していません）"
