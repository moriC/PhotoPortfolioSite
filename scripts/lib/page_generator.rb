# frozen_string_literal: true

require 'fileutils'

module PageGenerator
  ARCHIVE_DIR = 'archives'
  TAG_DIR     = 'tags'

  module_function

  # タグ文字列をURLスラッグへ変換
  def slugify_tag(tag)
    tag.to_s.strip.downcase.gsub(/\s+/, '-')
  end

  # 年月リストを抽出（nil・空文字・空白のみを除外）
  def collect_year_months(photos)
    photos.map { |p| p['year_month'] }
          .compact
          .map { |ym| ym.to_s.strip }
          .reject(&:empty?)
          .uniq
  end

  # タグリストを抽出・ソート（nil・空文字・空白のみを除外）
  def collect_tags(photos)
    photos.flat_map { |p| Array(p['tags']) }
          .compact
          .map { |t| t.to_s.strip }
          .reject(&:empty?)
          .uniq
          .sort
  end

  # 年月別ページを再生成し、生成件数を返す
  def rebuild_archives!(photos, dir: ARCHIVE_DIR)
    FileUtils.mkdir_p(dir)
    FileUtils.rm_rf(Dir.glob(File.join(dir, '*.md')))

    year_months = collect_year_months(photos)
    year_months.each do |ym|
      content = <<~MD
        ---
        layout: archive
        title: "#{ym.tr('-', '.')}"
        year_month: "#{ym}"
        permalink: /archives/#{ym}/
        ---
      MD
      File.write(File.join(dir, "#{ym}.md"), content)
    end
    year_months.size
  end

  # タグ別ページを再生成し、生成件数を返す
  def rebuild_tags!(photos, dir: TAG_DIR)
    FileUtils.mkdir_p(dir)
    FileUtils.rm_rf(Dir.glob(File.join(dir, '*.md')))

    tags = collect_tags(photos)
    slug_map = tags.each_with_object({}) { |tag, h| h[tag] = slugify_tag(tag) }

    # スラッグ重複チェック
    collisions = slug_map.group_by { |_tag, slug| slug }.select { |_slug, pairs| pairs.size > 1 }
    unless collisions.empty?
      warn '⚠️ URLスラッグが重複しているタグがあります:'
      collisions.each do |slug, pairs|
        warn "  /tags/#{slug}/ <- #{pairs.map(&:first).join(', ')}"
      end
    end

    tags.each do |tag|
      slug = slug_map[tag]
      escaped_tag = tag.gsub('\\') { '\\\\' }.gsub('"') { '\"' }
      content = <<~MD
        ---
        layout: tag
        title: "##{escaped_tag}"
        tag_name: "#{escaped_tag}"
        permalink: /tags/#{slug}/
        ---
      MD
      File.write(File.join(dir, "#{slug}.md"), content)
    end
    tags.size
  end

  # 年月別・タグ別ページをまとめて再生成し、件数を Hash で返す
  def rebuild_all!(photos, archive_dir: ARCHIVE_DIR, tag_dir: TAG_DIR)
    {
      archives: rebuild_archives!(photos, dir: archive_dir),
      tags: rebuild_tags!(photos, dir: tag_dir)
    }
  end
end
