# frozen_string_literal: true

require 'minitest/autorun'
require 'yaml'
require 'json'
require 'fileutils'
require_relative 'test_helper'

class ProcessPhotosTest < Minitest::Test
  include TestHelper

  SCRIPT_PATH = File.expand_path('../scripts/process_photos.rb', __dir__)

  def run_script(dir, env: {})
    run_ruby_script(SCRIPT_PATH, dir, env: env)
  end

  def test_zero_photos_sorts_preserves_metadata_and_regenerates_pages
    with_tmpdir do |dir|
      FileUtils.mkdir_p(%w[_data source_photos archives tags places].map { |p| File.join(dir, p) })

      # 意図的に順不同・同時刻（L1000002 と L1000003）で配置
      photos = [
        {
          'id'            => 'L1000002',
          'title'         => 'Night View Sample',
          'date'          => '2026-12-01 12:00:00',
          'date_label'    => '2026.12.01',
          'year_month'    => '2026-12',
          'thumb'         => '/assets/images/thumbs/L1000002.avif',
          'full'          => '/assets/images/full/L1000002.avif',
          'exif'          => 'LEICA Q3 43 · 43mm · f/2 · 1/125s · ISO 400',
          'location'      => '東京都 墨田区',
          'location_en'   => 'Sumida, Tokyo',
          'lfi_selection' => false,
          'lfi_url'       => nil,
          'tags'          => ['Tokyo', 'Night View']
        },
        {
          'id'            => 'L1000001',
          'title'         => 'Kashima Dawn',
          'date'          => '2026-11-15 08:00:00',
          'date_label'    => '2026.11.15',
          'year_month'    => '2026-11',
          'thumb'         => '/assets/images/thumbs/L1000001.avif',
          'full'          => '/assets/images/full/L1000001.avif',
          'exif'          => 'LEICA Q3 43 · 43mm · f/4 · 1/500s · ISO 100',
          'location'      => '茨城県 鹿嶋市',
          'location_en'   => 'Kashima, Ibaraki',
          'lfi_selection' => false,
          'lfi_url'       => nil,
          'tags'          => ['Tokyo', 'Street Photo']
        },
        {
          'id'            => 'L1000003',
          'title'         => 'Sumida Dusk',
          'date'          => '2026-12-01 12:00:00',
          'date_label'    => '2026.12.01',
          'year_month'    => '2026-12',
          'thumb'         => '/assets/images/thumbs/L1000003.avif',
          'full'          => '/assets/images/full/L1000003.avif',
          'exif'          => 'LEICA Q3 43 · 43mm · f/2.8 · 1/250s · ISO 200',
          'location'      => '東京都 墨田区',
          'location_en'   => 'Sumida, Tokyo',
          'lfi_selection' => true,
          'lfi_url'       => 'https://lfi-online.de/example',
          'tags'          => ['Tokyo']
        }
      ]

      geo_cache = { '35.7,139.8' => '東京都 墨田区' }
      slugs     = { '茨城県 鹿嶋市' => 'kashima' }

      File.write(File.join(dir, '_data/photos.yml'), photos.to_yaml)
      File.write(File.join(dir, '_data/geo_cache.json'), JSON.generate(geo_cache))
      File.write(File.join(dir, '_data/place_slugs.yml'), slugs.to_yaml)

      # 0枚になった旧ページの削除確認用ダミー
      File.write(File.join(dir, 'archives/2020-01.md'), 'old')
      File.write(File.join(dir, 'tags/obsolete-tag.md'), 'old')
      File.write(File.join(dir, 'places/old-removed.md'), 'old')

      stdout, stderr, status = run_script(dir)

      assert status.success?, stderr
      assert_includes stdout, 'Updated _data/photos.yml (total: 3 photos, added/updated: 0)'
      assert_includes stdout, '最新（先頭）: 2026-12-01 12:00:00 (L1000003)'
      assert_includes stdout, '最古（末尾）: 2026-11-15 08:00:00 (L1000001)'
      assert_includes stdout, 'Generated 2 archive pages'
      assert_includes stdout, 'Generated 3 tag pages'

      # ソート順（date降順・同時刻はid降順）と手動メタデータ・place_slug の保持確認
      saved = YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal %w[L1000003 L1000002 L1000001], saved.map { |p| p['id'] }

      latest = saved.first
      assert_equal 'Sumida Dusk', latest['title']
      assert_equal '東京都 墨田区', latest['location']
      assert_equal 'Sumida, Tokyo', latest['location_en']
      assert_equal true, latest['lfi_selection']
      assert_equal 'https://lfi-online.de/example', latest['lfi_url']
      assert_equal ['Tokyo'], latest['tags']
      assert_equal 'tokyo-sumida', latest['place_slug']
      assert_equal 'ibaraki-kashima', saved.last['place_slug']

      # 年月別ページ再生成と旧ページ削除
      refute File.exist?(File.join(dir, 'archives/2020-01.md'))
      assert File.exist?(File.join(dir, 'archives/2026-11.md'))
      archive_dec = File.join(dir, 'archives/2026-12.md')
      assert File.exist?(archive_dec)
      assert_includes File.read(archive_dec), 'permalink: /archives/2026-12/'

      # タグ別ページ再生成と旧ページ削除
      refute File.exist?(File.join(dir, 'tags/obsolete-tag.md'))
      assert File.exist?(File.join(dir, 'tags/tokyo.md'))
      assert File.exist?(File.join(dir, 'tags/street-photo.md'))
      night_view_tag = File.join(dir, 'tags/night-view.md')
      assert File.exist?(night_view_tag)
      assert_includes File.read(night_view_tag), 'tag_name: "Night View"'
      assert_includes File.read(night_view_tag), 'permalink: /tags/night-view/'

      # 撮影エリア別ページと _data/places.yml
      refute File.exist?(File.join(dir, 'places/old-removed.md'))
      assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
      assert File.exist?(File.join(dir, 'places/ibaraki-kashima.md'))
      places = YAML.load_file(File.join(dir, '_data/places.yml'))
      assert_equal(%w[茨城県 東京都], places.map { |entry| entry['prefecture'] })

      # キャッシュ・辞書の保持（geo_cache.json は pretty_generate 整形されるためパースして比較）
      assert_equal geo_cache, JSON.parse(File.read(File.join(dir, '_data/geo_cache.json')))
      assert_equal slugs, YAML.load_file(File.join(dir, '_data/place_slugs.yml'))
    end
  end

  def test_zero_photos_when_data_file_missing_initializes_empty_outputs
    with_tmpdir do |dir|
      FileUtils.mkdir_p(%w[archives tags places].map { |p| File.join(dir, p) })
      File.write(File.join(dir, 'archives/2020-01.md'), 'old')
      File.write(File.join(dir, 'tags/old.md'), 'old')
      File.write(File.join(dir, 'places/old.md'), 'old')

      stdout, stderr, status = run_script(dir)

      assert status.success?, stderr
      assert_includes stdout, '_data/photos.yml に写真データがありません。'
      assert_includes stdout, 'Generated 0 archive pages'
      assert_includes stdout, 'Generated 0 tag pages'

      %w[source_photos assets/images/thumbs assets/images/full].each do |path|
        assert File.directory?(File.join(dir, path))
      end

      assert_equal [], Dir.glob(File.join(dir, 'archives/*.md'))
      assert_equal [], Dir.glob(File.join(dir, 'tags/*.md'))
      assert_equal [], Dir.glob(File.join(dir, 'places/*.md'))
      assert_equal [], YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal [], YAML.load_file(File.join(dir, '_data/places.yml'))
      assert_equal({}, JSON.parse(File.read(File.join(dir, '_data/geo_cache.json'))))
    end
  end

  def test_invalid_photos_yaml_exits_without_overwriting
    with_tmpdir do |dir|
      FileUtils.mkdir_p(%w[_data archives tags places].map { |p| File.join(dir, p) })
      broken_yaml = "id: L1000001\n"
      File.write(File.join(dir, '_data/photos.yml'), broken_yaml)
      File.write(File.join(dir, 'archives/2026-12.md'), 'keep')
      File.write(File.join(dir, 'tags/tokyo.md'), 'keep')
      File.write(File.join(dir, 'places/tokyo-sumida.md'), 'keep')

      _stdout, stderr, status = run_script(dir)

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, 'エラー:'
      assert_includes stderr, '形式が不正'

      # 不正ファイルも既存ページも書き換え・削除されない
      assert_equal broken_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert_equal 'keep', File.read(File.join(dir, 'archives/2026-12.md'))
      assert_equal 'keep', File.read(File.join(dir, 'tags/tokyo.md'))
      assert_equal 'keep', File.read(File.join(dir, 'places/tokyo-sumida.md'))
    end
  end

  def test_zero_photos_logs_updated_once_and_handles_nil_fields
    with_tmpdir do |dir|
      FileUtils.mkdir_p(%w[_data source_photos archives tags places].map { |p| File.join(dir, p) })

      photos = [
        {
          'id'         => 'L1000001',
          'title'      => 'Valid Entry',
          'date'       => '2026-12-01 12:00:00',
          'year_month' => '2026-12',
          'location'   => '東京都 墨田区',
          'tags'       => ['Tokyo', nil, '   ']
        },
        {
          'id'         => 'L1000002',
          'title'      => 'Missing Fields',
          'date'       => '2026-11-01 12:00:00',
          'year_month' => nil,
          'location'   => nil,
          'tags'       => nil
        }
      ]
      File.write(File.join(dir, '_data/photos.yml'), photos.to_yaml)

      stdout, stderr, status = run_script(dir)

      assert status.success?, stderr
      assert_equal 1, stdout.scan('Updated _data/photos.yml').size
      assert_includes stdout, 'Generated 1 archive pages'
      assert_includes stdout, 'Generated 1 tag pages'

      assert File.exist?(File.join(dir, 'archives/2026-12.md'))
      assert_equal ['archives/2026-12.md'], Dir.glob('archives/*.md', base: dir)
      assert_equal ['tags/tokyo.md'], Dir.glob('tags/*.md', base: dir)
    end
  end

  def test_imports_new_jpg_generates_avif_pages_and_deletes_source
    with_tmpdir do |dir|
      FileUtils.mkdir_p(
        %w[_data source_photos assets/images/thumbs assets/images/full archives tags places].map { |p| File.join(dir, p) }
      )
      bin_dir = setup_mock_bin(dir)
      magick_log = File.join(dir, 'magick.log')

      existing = [
        {
          'id'         => 'L1000002',
          'title'      => 'Katori Morning',
          'date'       => '2026-11-01 09:00:00',
          'date_label' => '2026.11.01',
          'year_month' => '2026-11',
          'thumb'      => '/assets/images/thumbs/L1000002.avif',
          'full'       => '/assets/images/full/L1000002.avif',
          'exif'       => 'LEICA Q3 43 · 43mm · f/4 · 1/500s · ISO 100',
          'location'   => '千葉県 香取市',
          'tags'       => ['Street Photo']
        }
      ]
      slugs = {
        '千葉県 香取市'     => 'katori',
        '広島県 広島市中区' => 'hiroshima-nakaku'
      }
      geo_cache = { '34.385,132.455' => '広島県 広島市中区' }

      File.write(File.join(dir, '_data/photos.yml'), existing.to_yaml)
      File.write(File.join(dir, '_data/place_slugs.yml'), slugs.to_yaml)
      File.write(File.join(dir, '_data/geo_cache.json'), JSON.generate(geo_cache))

      # 大文字拡張子 .JPG でも FNM_CASEFOLD で取り込まれることを確認
      src_jpg = File.join(dir, 'source_photos/L1000010.JPG')
      File.write(src_jpg, 'dummy-jpg')

      exif_payload = [
        {
          'DateTimeOriginal'       => '2026:12:10 14:20:00',
          'Model'                  => 'LEICA Q3 43',
          'FocalLengthIn35mmFormat' => 43,
          'FNumber'                => 2.8,
          'ExposureTime'           => 0.002,
          'ISO'                    => 100,
          'GPSLatitude'            => 34.385,
          'GPSLongitude'           => 132.455,
          'Title'                  => 'Hiroshima River',
          'Subject'                => ['Hiroshima', 'River']
        }
      ]

      stdout, stderr, status = run_script(
        dir,
        env: mock_env(bin_dir, 'MOCK_MAGICK_LOG' => magick_log, 'MOCK_EXIF_JSON' => JSON.generate(exif_payload))
      )

      assert status.success?, stderr
      assert_includes stdout, 'Converting: L1000010.avif'
      assert_includes stdout, 'Generated 2 archive pages'
      assert_includes stdout, 'Generated 3 tag pages'
      assert_includes stdout, 'Updated _data/photos.yml (total: 2 photos, added/updated: 1)'
      assert_includes stdout, 'Cleaned up 1 source file(s) from source_photos/'

      refute File.exist?(src_jpg)
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000010.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000010.avif'))
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000010.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000010.tmp.avif'))

      magick_calls = File.readlines(magick_log, chomp: true)
      assert_equal 2, magick_calls.size
      assert_includes magick_calls[0], '-resize 1000x1000> -strip -quality 75'
      assert_includes magick_calls[0], 'assets/images/thumbs/L1000010.tmp.avif'
      assert_includes magick_calls[1], '-resize 2400x2400> -strip -quality 85'
      assert_includes magick_calls[1], 'assets/images/full/L1000010.tmp.avif'

      saved = YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal %w[L1000010 L1000002], saved.map { |p| p['id'] }

      imported = saved.first
      assert_equal 'Hiroshima River', imported['title']
      assert_equal '2026-12-10 14:20:00', imported['date']
      assert_equal '2026.12.10', imported['date_label']
      assert_equal '2026-12', imported['year_month']
      assert_equal '/assets/images/thumbs/L1000010.avif', imported['thumb']
      assert_equal '/assets/images/full/L1000010.avif', imported['full']
      assert_equal 'LEICA Q3 43 · 43mm · f/2.8 · 1/500s · ISO 100', imported['exif']
      assert_equal '広島県 広島市中区', imported['location']
      assert_equal 'hiroshima-nakaku', imported['place_slug']
      assert_equal ['Hiroshima', 'River'], imported['tags']

      assert_equal %w[2026-11.md 2026-12.md], Dir.glob('*.md', base: File.join(dir, 'archives')).sort
      assert_equal %w[hiroshima.md river.md street-photo.md], Dir.glob('*.md', base: File.join(dir, 'tags')).sort
      assert_equal %w[chiba-katori.md hiroshima-nakaku.md], Dir.glob('*.md', base: File.join(dir, 'places')).sort
    end
  end

  def test_reimport_existing_id_preserves_gps_metadata_and_removes_old_extensions
    with_tmpdir do |dir|
      FileUtils.mkdir_p(
        %w[_data source_photos assets/images/thumbs assets/images/full archives tags places].map { |p| File.join(dir, p) }
      )
      bin_dir = setup_mock_bin(dir)

      existing = [
        {
          'id'            => 'L1000001',
          'title'         => 'Sumida Dusk',
          'date'          => '2026-10-15 10:00:00',
          'date_label'    => '2026.10.15',
          'year_month'    => '2026-10',
          'thumb'         => '/assets/images/thumbs/L1000001.webp',
          'full'          => '/assets/images/full/L1000001.webp',
          'exif'          => 'LEICA Q3 43 · 43mm · f/2.8 · 1/125s · ISO 200',
          'location'      => '東京都 墨田区',
          'location_en'   => 'Sumida, Tokyo',
          'lfi_selection' => true,
          'lfi_url'       => 'https://lfi-online.de/example',
          'tags'          => ['Tokyo', 'Night View']
        }
      ]
      File.write(File.join(dir, '_data/photos.yml'), existing.to_yaml)
      File.write(File.join(dir, 'assets/images/thumbs/L1000001.webp'), 'old-thumb-webp')
      File.write(File.join(dir, 'assets/images/full/L1000001.webp'), 'old-full-webp')
      File.write(File.join(dir, 'archives/2026-10.md'), 'old-archive')

      src_jpg = File.join(dir, 'source_photos/L1000001.jpg')
      File.write(src_jpg, 'dummy-jpg')

      # GPSなしの新JPGで再取り込み
      exif_payload = [
        {
          'DateTimeOriginal' => '2026:12:05 18:30:00',
          'Model'            => 'LEICA Q3 43',
          'FocalLength'      => 43,
          'FNumber'          => 2,
          'ExposureTime'     => 0.004,
          'ISO'              => 400,
          'Title'            => 'Ignored EXIF Title',
          'Subject'          => ['IgnoredTag']
        }
      ]

      stdout, stderr, status = run_script(
        dir,
        env: mock_env(bin_dir, 'MOCK_EXIF_JSON' => JSON.generate(exif_payload))
      )

      assert status.success?, stderr
      assert_includes stderr, "警告: L1000001 にGPS情報がない（または取得できない）ため、既存の location ('東京都 墨田区') を引き継ぎます。"
      assert_includes stdout, 'Updated _data/photos.yml (total: 1 photos, added/updated: 1)'

      refute File.exist?(src_jpg)
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.tmp.avif'))
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))

      saved = YAML.load_file(File.join(dir, '_data/photos.yml'))
      updated = saved.first
      assert_equal 'Sumida Dusk', updated['title']
      assert_equal ['Tokyo', 'Night View'], updated['tags']
      assert_equal '2026-12-05 18:30:00', updated['date']
      assert_equal '2026-12', updated['year_month']
      assert_equal 'LEICA Q3 43 · 43mm · f/2 · 1/250s · ISO 400', updated['exif']
      assert_equal '/assets/images/thumbs/L1000001.avif', updated['thumb']
      assert_equal '/assets/images/full/L1000001.avif', updated['full']
      assert_equal '東京都 墨田区', updated['location']
      assert_equal 'Sumida, Tokyo', updated['location_en']
      assert_equal true, updated['lfi_selection']
      assert_equal 'https://lfi-online.de/example', updated['lfi_url']
      assert_equal 'tokyo-sumida', updated['place_slug']

      refute File.exist?(File.join(dir, 'archives/2026-10.md'))
      assert_equal %w[2026-12.md], Dir.glob('*.md', base: File.join(dir, 'archives')).sort
      assert_equal %w[tokyo-sumida.md], Dir.glob('*.md', base: File.join(dir, 'places')).sort
    end
  end

  def test_magick_failure_cleans_up_tmp_files_and_keeps_source_and_existing_data
    with_tmpdir do |dir|
      FileUtils.mkdir_p(
        %w[_data source_photos assets/images/thumbs assets/images/full archives tags places].map { |p| File.join(dir, p) }
      )
      bin_dir = setup_mock_bin(dir)
      counter_file = File.join(dir, 'magick_count')

      existing = [
        {
          'id'       => 'L1000001',
          'title'    => 'Sumida Dusk',
          'date'     => '2026-10-15 10:00:00',
          'location' => '東京都 墨田区'
        }
      ]
      original_yaml = existing.to_yaml
      File.write(File.join(dir, '_data/photos.yml'), original_yaml)
      File.write(File.join(dir, 'assets/images/thumbs/L1000001.webp'), 'old-thumb-webp')
      File.write(File.join(dir, 'assets/images/full/L1000001.webp'), 'old-full-webp')

      src_jpg = File.join(dir, 'source_photos/L1000001.jpg')
      File.write(src_jpg, 'dummy-jpg')

      _stdout, stderr, status = run_script(
        dir,
        env: mock_env(bin_dir, 'MOCK_MAGICK_COUNT_FILE' => counter_file, 'MOCK_MAGICK_FAIL_AT' => '2')
      )

      refute status.success?
      assert_includes stderr, 'Command failed: magick'

      # 1回目で生成された thumb の .tmp.avif を含めて後始末されている
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))

      # 既存の画像・YAML・元JPGは維持されている
      assert_equal 'old-thumb-webp', File.read(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      assert_equal 'old-full-webp',  File.read(File.join(dir, 'assets/images/full/L1000001.webp'))
      assert_equal original_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert File.exist?(src_jpg)
    end
  end
  def test_invalid_place_slugs_yaml_exits_without_overwriting
    [
      ["広島県 広島市中区: [unclosed\n", 'YAML構文が不正'],
      ["- hiroshima\n", '形式が不正']
    ].each do |broken_slugs, expected_msg|
      with_tmpdir do |dir|
        FileUtils.mkdir_p(
          %w[_data source_photos assets/images/thumbs assets/images/full archives tags places].map { |p| File.join(dir, p) }
        )
        photos_yaml = [{
          'id'       => 'L1000001',
          'title'    => 'Sumida Dusk',
          'date'     => '2026-12-01 12:00:00',
          'location' => '東京都 墨田区'
        }].to_yaml
        File.write(File.join(dir, '_data/photos.yml'), photos_yaml)
        File.write(File.join(dir, '_data/place_slugs.yml'), broken_slugs)
        File.write(File.join(dir, 'archives/2026-12.md'), 'keep')
        File.write(File.join(dir, 'tags/tokyo.md'), 'keep')
        File.write(File.join(dir, 'places/tokyo-sumida.md'), 'keep')
        src_jpg = File.join(dir, 'source_photos/L1000001.jpg')
        File.write(src_jpg, 'dummy-jpg')

        _stdout, stderr, status = run_script(dir)

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stderr, 'エラー:'
        assert_includes stderr, expected_msg

        assert_equal photos_yaml, File.read(File.join(dir, '_data/photos.yml'))
        assert_equal broken_slugs, File.read(File.join(dir, '_data/place_slugs.yml'))
        assert_equal 'keep', File.read(File.join(dir, 'archives/2026-12.md'))
        assert_equal 'keep', File.read(File.join(dir, 'tags/tokyo.md'))
        assert_equal 'keep', File.read(File.join(dir, 'places/tokyo-sumida.md'))
        assert File.exist?(src_jpg)
        refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      end
    end
  end
end
