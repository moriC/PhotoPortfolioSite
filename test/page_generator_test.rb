# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'yaml'
require_relative '../scripts/lib/page_generator'

class PageGeneratorTest < Minitest::Test
  def test_slugify_tag_normalizes_case_and_whitespace
    assert_equal 'night-view', PageGenerator.slugify_tag('  Night   View  ')
    assert_equal 'tokyo', PageGenerator.slugify_tag('Tokyo')
    assert_equal 'street-photo', PageGenerator.slugify_tag("Street\tPhoto")
    assert_equal '', PageGenerator.slugify_tag(nil)
    assert_equal '', PageGenerator.slugify_tag('')
    assert_equal '', PageGenerator.slugify_tag('   ')
  end

  def test_collect_year_months_filters_invalid_and_deduplicates
    photos = [
      { 'year_month' => '2026-12' },
      { 'year_month' => ' 2026-12 ' },
      { 'year_month' => nil },
      { 'year_month' => '' },
      { 'year_month' => '   ' },
      { 'year_month' => '2026-11' },
      {}
    ]

    assert_equal %w[2026-12 2026-11], PageGenerator.collect_year_months(photos)
    assert_equal [], PageGenerator.collect_year_months([])
  end

  def test_collect_tags_flattens_trims_filters_and_sorts
    photos = [
      { 'tags' => ['Tokyo', '  Night View ', nil, '   ', ''] },
      { 'tags' => ['Street Photo', 'Tokyo'] },
      { 'tags' => nil },
      { 'tags' => 'Architecture' },
      {}
    ]

    assert_equal ['Architecture', 'Night View', 'Street Photo', 'Tokyo'], PageGenerator.collect_tags(photos)
    assert_equal [], PageGenerator.collect_tags([])
  end

  def test_rebuild_archives_creates_dir_and_generates_front_matter
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'archives')
      photos = [
        { 'year_month' => '2026-12' },
        { 'year_month' => ' 2026-11 ' },
        { 'year_month' => nil },
        { 'year_month' => '   ' }
      ]

      count = PageGenerator.rebuild_archives!(photos, dir: target_dir)

      assert_equal 2, count
      assert_equal %w[2026-11.md 2026-12.md], Dir.children(target_dir).sort

      expected = <<~MD
        ---
        layout: archive
        title: "2026.12"
        year_month: "2026-12"
        permalink: /archives/2026-12/
        ---
      MD
      assert_equal expected, File.read(File.join(target_dir, '2026-12.md'))
    end
  end

  def test_rebuild_archives_removes_old_md_and_preserves_other_files
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'archives')
      FileUtils.mkdir_p(target_dir)
      File.write(File.join(target_dir, '2020-01.md'), 'old')
      File.write(File.join(target_dir, 'keep.txt'), 'keep')
      File.write(File.join(target_dir, '.gitkeep'), '')

      count = PageGenerator.rebuild_archives!([{ 'year_month' => '2026-12' }], dir: target_dir)

      assert_equal 1, count
      refute File.exist?(File.join(target_dir, '2020-01.md'))
      assert File.exist?(File.join(target_dir, '2026-12.md'))
      assert File.exist?(File.join(target_dir, 'keep.txt'))
      assert File.exist?(File.join(target_dir, '.gitkeep'))
    end
  end

  def test_rebuild_archives_with_empty_array_clears_md_and_returns_zero
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'archives')
      FileUtils.mkdir_p(target_dir)
      File.write(File.join(target_dir, '2026-12.md'), 'old')
      File.write(File.join(target_dir, 'keep.txt'), 'keep')

      count = PageGenerator.rebuild_archives!([], dir: target_dir)

      assert_equal 0, count
      assert_equal [], Dir.glob('*.md', base: target_dir)
      assert File.exist?(File.join(target_dir, 'keep.txt'))
    end
  end

  def test_rebuild_tags_creates_dir_and_generates_front_matter
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      photos = [
        { 'tags' => ['Tokyo', '  Night View ', nil, '   '] }
      ]

      count = PageGenerator.rebuild_tags!(photos, dir: target_dir)

      assert_equal 2, count
      assert_equal %w[night-view.md tokyo.md], Dir.children(target_dir).sort

      expected = <<~MD
        ---
        layout: tag
        title: "#Night View"
        tag_name: "Night View"
        permalink: /tags/night-view/
        ---
      MD
      assert_equal expected, File.read(File.join(target_dir, 'night-view.md'))
    end
  end

  def test_rebuild_tags_removes_old_md_and_preserves_other_files
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      FileUtils.mkdir_p(target_dir)
      File.write(File.join(target_dir, 'obsolete.md'), 'old')
      File.write(File.join(target_dir, 'keep.txt'), 'keep')
      File.write(File.join(target_dir, '.gitkeep'), '')

      count = PageGenerator.rebuild_tags!([{ 'tags' => ['Tokyo'] }], dir: target_dir)

      assert_equal 1, count
      refute File.exist?(File.join(target_dir, 'obsolete.md'))
      assert File.exist?(File.join(target_dir, 'tokyo.md'))
      assert File.exist?(File.join(target_dir, 'keep.txt'))
      assert File.exist?(File.join(target_dir, '.gitkeep'))
    end
  end

  def test_rebuild_tags_with_empty_or_nil_tags_clears_md_and_returns_zero
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      FileUtils.mkdir_p(target_dir)
      File.write(File.join(target_dir, 'tokyo.md'), 'old')
      File.write(File.join(target_dir, 'keep.txt'), 'keep')

      count = PageGenerator.rebuild_tags!([{ 'tags' => nil }, { 'tags' => ['   '] }], dir: target_dir)

      assert_equal 0, count
      assert_equal [], Dir.glob('*.md', base: target_dir)
      assert File.exist?(File.join(target_dir, 'keep.txt'))
    end
  end

  def test_rebuild_all_uses_default_relative_paths_and_returns_counts
    photos = [
      { 'year_month' => '2026-12', 'tags' => ['Tokyo', 'Night View'] },
      { 'year_month' => '2026-11', 'tags' => ['Street Photo', 'Tokyo'] }
    ]

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p([PageGenerator::ARCHIVE_DIR, PageGenerator::TAG_DIR])
        File.write(File.join(PageGenerator::ARCHIVE_DIR, '2020-01.md'), 'old')
        File.write(File.join(PageGenerator::TAG_DIR, 'old.md'), 'old')

        counts = PageGenerator.rebuild_all!(photos)

        assert_equal({ archives: 2, tags: 3 }, counts)
        assert_equal %w[2026-11.md 2026-12.md], Dir.glob('*.md', base: PageGenerator::ARCHIVE_DIR).sort
        assert_equal %w[night-view.md street-photo.md tokyo.md], Dir.glob('*.md', base: PageGenerator::TAG_DIR).sort
      end
    end
  end
  def test_rebuild_tags_escapes_double_quotes_and_backslashes_in_front_matter
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      tag = 'Leica "Q3" \\ 43'
      photos = [{ 'tags' => [tag] }]

      count = PageGenerator.rebuild_tags!(photos, dir: target_dir)

      assert_equal 1, count
      slug = PageGenerator.slugify_tag(tag)
      content = File.read(File.join(target_dir, "#{slug}.md"))
      front_matter_raw = content[/\A---\n(.*?)\n---\n/m, 1]
      refute_nil front_matter_raw

      front_matter = YAML.safe_load(front_matter_raw)
      assert_equal 'tag', front_matter['layout']
      assert_equal "##{tag}", front_matter['title']
      assert_equal tag, front_matter['tag_name']
      assert_equal "/tags/#{slug}/", front_matter['permalink']
    end
  end

  def test_rebuild_tags_warns_on_slug_collision
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      photos = [
        { 'tags' => ['Night View', 'night-view', 'Tokyo'] }
      ]

      count = nil
      _stdout, stderr = capture_io do
        count = PageGenerator.rebuild_tags!(photos, dir: target_dir)
      end

      assert_match(/重複/, stderr)
      assert_match(%r{/tags/night-view/}, stderr)
      assert_match(/Night View/, stderr)
      assert_match(/night-view/, stderr)
      refute_match(/Tokyo/, stderr)

      # PlaceHelper と同様に警告を出して続行（生成される .md はユニークなスラッグ分）
      assert_equal %w[night-view.md tokyo.md], Dir.glob('*.md', base: target_dir).sort
      assert_equal 3, count
    end
  end

  def test_rebuild_tags_does_not_warn_without_slug_collision
    Dir.mktmpdir do |dir|
      target_dir = File.join(dir, 'tags')
      photos = [{ 'tags' => ['Night View', 'Tokyo'] }]

      _stdout, stderr = capture_io do
        PageGenerator.rebuild_tags!(photos, dir: target_dir)
      end

      assert_equal '', stderr
    end
  end
end
