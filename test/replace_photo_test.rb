# frozen_string_literal: true

require 'minitest/autorun'
require 'yaml'
require 'json'
require 'fileutils'
require_relative 'test_helper'

class ReplacePhotoTest < Minitest::Test
  include TestHelper

  SCRIPT_PATH = File.expand_path('../scripts/replace_photo.rb', __dir__)

  def setup_fixture(dir)
    FileUtils.mkdir_p(
      %w[
        _data
        source_photos
        incoming
        assets/images/thumbs
        assets/images/full
        archives
        tags
        places
      ].map { |p| File.join(dir, p) }
    )

    photos = [
      {
        'id'            => 'L1000002',
        'title'         => 'Katori Morning',
        'date'          => '2026-11-01 09:00:00',
        'date_label'    => '2026.11.01',
        'year_month'    => '2026-11',
        'thumb'         => '/assets/images/thumbs/L1000002.avif',
        'full'          => '/assets/images/full/L1000002.avif',
        'exif'          => 'LEICA Q3 43 · 43mm · f/4 · 1/500s · ISO 100',
        'location'      => '千葉県 香取市',
        'location_en'   => 'Katori, Chiba',
        'lfi_selection' => false,
        'lfi_url'       => nil,
        'tags'          => ['Street Photo']
      },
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

    slugs = {
      '千葉県 香取市'   => 'katori',
      '広島県 広島市中区' => 'hiroshima-nakaku'
    }
    geo_cache = { '34.385,132.455' => '広島県 広島市中区' }

    File.write(File.join(dir, '_data/photos.yml'), photos.to_yaml)
    File.write(File.join(dir, '_data/place_slugs.yml'), slugs.to_yaml)
    File.write(File.join(dir, '_data/geo_cache.json'), JSON.generate(geo_cache))

    File.write(File.join(dir, 'assets/images/thumbs/L1000001.webp'), 'old-thumb-webp')
    File.write(File.join(dir, 'assets/images/full/L1000001.webp'), 'old-full-webp')
    File.write(File.join(dir, 'assets/images/thumbs/L1000002.avif'), 'keep-thumb-avif')
    File.write(File.join(dir, 'assets/images/full/L1000002.avif'), 'keep-full-avif')

    File.write(File.join(dir, 'archives/2026-10.md'), 'old-archive')
    File.write(File.join(dir, 'archives/2026-11.md'), 'keep-archive')
    File.write(File.join(dir, 'tags/tokyo.md'), 'old-tag')
    File.write(File.join(dir, 'tags/night-view.md'), 'old-tag')
    File.write(File.join(dir, 'tags/street-photo.md'), 'keep-tag')
    File.write(File.join(dir, 'places/tokyo-sumida.md'), 'old-place')
    File.write(File.join(dir, 'places/chiba-katori.md'), 'keep-place')

    photos
  end

  def run_script(dir, *args, env: {})
    run_ruby_script(SCRIPT_PATH, dir, *args, env: env)
  end

  # --- 異常系（外部コマンド不要） ---

  def test_usage_when_invalid_arg_count
    with_tmpdir do |dir|
      setup_fixture(dir)

      [[], %w[L1000001 a.jpg extra.jpg]].each do |args|
        stdout, _stderr, status = run_script(dir, *args)

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stdout, '使い方:'
      end
    end
  end

  def test_missing_jpg_exits_without_modifying_data
    with_tmpdir do |dir|
      setup_fixture(dir)
      original_yaml = File.read(File.join(dir, '_data/photos.yml'))
      missing_jpg = File.join(dir, 'incoming/no_such_file.jpg')

      _stdout, stderr, status = run_script(dir, missing_jpg)

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, 'ファイルが見つかりません'
      assert_equal original_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
    end
  end

  def test_missing_photos_yaml_exits_without_modifying_files
    with_tmpdir do |dir|
      setup_fixture(dir)
      jpg = File.join(dir, 'incoming/L1000001.jpg')
      File.write(jpg, 'dummy-jpg')
      FileUtils.rm_f(File.join(dir, '_data/photos.yml'))

      _stdout, stderr, status = run_script(dir, jpg)

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, 'エラー:'
      assert_includes stderr, '見つかりません'
      assert File.exist?(jpg)
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
    end
  end

  def test_invalid_or_broken_photos_yaml_exits_without_modifying_files
    [
      ["id: L1000001\n", '形式が不正'],
      ["- id: L1000001\n- \n", '形式が不正'],
      ["---\n- id: [unclosed\n", 'YAML構文が不正']
    ].each do |broken_yaml, expected_msg|
      with_tmpdir do |dir|
        setup_fixture(dir)
        jpg = File.join(dir, 'incoming/L1000001.jpg')
        File.write(jpg, 'dummy-jpg')
        File.write(File.join(dir, '_data/photos.yml'), broken_yaml)

        _stdout, stderr, status = run_script(dir, jpg)

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stderr, 'エラー:'
        assert_includes stderr, expected_msg
        assert_equal broken_yaml, File.read(File.join(dir, '_data/photos.yml'))
        assert File.exist?(jpg)
        assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
        assert File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
      end
    end
  end

  def test_unregistered_id_exits_without_modifying_files
    with_tmpdir do |dir|
      setup_fixture(dir)
      original_yaml = File.read(File.join(dir, '_data/photos.yml'))
      jpg = File.join(dir, 'incoming/L9999999.jpg')
      File.write(jpg, 'dummy-jpg')

      _stdout, stderr, status = run_script(dir, jpg)

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, "ID 'L9999999'"
      assert_includes stderr, '登録されていません'
      assert_equal original_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert File.exist?(jpg)
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
    end
  end

  # --- 正常系・ロールバック系（ダミー magick / exiftool 使用） ---

  def test_replaces_same_id_preserves_metadata_gps_and_removes_old_extensions
    with_tmpdir do |dir|
      setup_fixture(dir)
      bin_dir = setup_mock_bin(dir)
      magick_log = File.join(dir, 'magick.log')
      jpg = File.join(dir, 'incoming/L1000001.jpg')
      File.write(jpg, 'dummy-jpg')

      exif_payload = [
        {
          'DateTimeOriginal'      => '2026:12:05 18:30:00',
          'Model'                 => 'LEICA Q3 43',
          'FocalLengthIn35mmFormat' => 43,
          'FNumber'               => 2.0,
          'ExposureTime'          => 0.004,
          'ISO'                   => 400,
          'Title'                 => 'Ignored EXIF Title',
          'Subject'               => ['IgnoredTag']
        }
      ]

      stdout, stderr, status = run_script(
        dir,
        jpg,
        env: mock_env(bin_dir, 'MOCK_MAGICK_LOG' => magick_log, 'MOCK_EXIF_JSON' => JSON.generate(exif_payload))
      )

      assert status.success?, stderr
      assert_includes stdout, 'Replacing L1000001 with L1000001.jpg...'
      assert_includes stdout, 'Done! Replaced L1000001 successfully.'
      assert_includes stderr, "既存の location ('東京都 墨田区') を引き継ぎます。"

      # incoming 配下かつ --delete なしのため元JPGは保持
      assert File.exist?(jpg)

      # 旧 .webp と .tmp.avif は残らず、新 .avif と他写真ファイルが揃う
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.tmp.avif'))
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
      assert_equal 'keep-thumb-avif', File.read(File.join(dir, 'assets/images/thumbs/L1000002.avif'))
      assert_equal 'keep-full-avif',  File.read(File.join(dir, 'assets/images/full/L1000002.avif'))

      # magick へのサイズ・品質指定確認（THUMB 75 / FULL 85）
      magick_calls = File.readlines(magick_log, chomp: true)
      assert_equal 2, magick_calls.size
      assert_includes magick_calls[0], '-resize 1000x1000> -strip -quality 75'
      assert_includes magick_calls[0], 'assets/images/thumbs/L1000001.tmp.avif'
      assert_includes magick_calls[1], '-resize 2400x2400> -strip -quality 85'
      assert_includes magick_calls[1], 'assets/images/full/L1000001.tmp.avif'

      # ソート順更新とメタデータ保持・EXIF更新
      saved = YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal %w[L1000001 L1000002], saved.map { |p| p['id'] }

      replaced = saved.first
      assert_equal 'Sumida Dusk', replaced['title']
      assert_equal ['Tokyo', 'Night View'], replaced['tags']
      assert_equal '2026-12-05 18:30:00', replaced['date']
      assert_equal '2026.12.05', replaced['date_label']
      assert_equal '2026-12', replaced['year_month']
      assert_equal '/assets/images/thumbs/L1000001.avif', replaced['thumb']
      assert_equal '/assets/images/full/L1000001.avif', replaced['full']
      assert_equal 'LEICA Q3 43 · 43mm · f/2 · 1/250s · ISO 400', replaced['exif']
      assert_equal '東京都 墨田区', replaced['location']
      assert_equal 'Sumida, Tokyo', replaced['location_en']
      assert_equal true, replaced['lfi_selection']
      assert_equal 'https://lfi-online.de/example', replaced['lfi_url']
      assert_equal 'tokyo-sumida', replaced['place_slug']

      # アーカイブ・タグ・エリアページの再生成整合性
      refute File.exist?(File.join(dir, 'archives/2026-10.md'))
      assert_equal %w[2026-11.md 2026-12.md], Dir.glob('*.md', base: File.join(dir, 'archives')).sort
      assert_equal %w[night-view.md street-photo.md tokyo.md], Dir.glob('*.md', base: File.join(dir, 'tags')).sort
      assert_equal %w[chiba-katori.md tokyo-sumida.md], Dir.glob('*.md', base: File.join(dir, 'places')).sort
    end
  end

  def test_replaces_by_explicit_id_with_exif_title_tags_cached_gps_and_delete
    with_tmpdir do |dir|
      photos = setup_fixture(dir)
      photos[1]['title'] = 'L1000001'
      photos[1]['tags'] = []
      File.write(File.join(dir, '_data/photos.yml'), photos.to_yaml)

      bin_dir = setup_mock_bin(dir)
      jpg = File.join(dir, 'incoming/renamed.jpg')
      File.write(jpg, 'dummy-jpg')

      exif_payload = [
        {
          'DateTimeOriginal' => '2026:10:15 10:00:00',
          'Model'            => 'LEICA Q3 43',
          'FocalLength'      => 43,
          'FNumber'          => 5.6,
          'ExposureTime'     => 2,
          'ISO'              => 100,
          'GPSLatitude'      => 34.385,
          'GPSLongitude'     => 132.455,
          'Title'            => 'Peace Park Dusk',
          'Subject'          => ['Hiroshima', 'River']
        }
      ]

      stdout, stderr, status = run_script(
        dir,
        'L1000001',
        jpg,
        '--delete',
        env: mock_env(bin_dir, 'MOCK_EXIF_JSON' => JSON.generate(exif_payload))
      )

      assert status.success?, stderr
      assert_includes stdout, 'Cleaned up source file:'
      refute File.exist?(jpg)
      refute_includes stderr, '既存の location'

      saved = YAML.load_file(File.join(dir, '_data/photos.yml'))
      replaced = saved.find { |p| p['id'] == 'L1000001' }
      assert_equal 'Peace Park Dusk', replaced['title']
      assert_equal ['Hiroshima', 'River'], replaced['tags']
      assert_equal 'LEICA Q3 43 · 43mm · f/5.6 · 2s · ISO 100', replaced['exif']
      assert_equal '広島県 広島市中区', replaced['location']
      assert_equal 'hiroshima-nakaku', replaced['place_slug']

      assert_equal %w[chiba-katori.md hiroshima-nakaku.md], Dir.glob('*.md', base: File.join(dir, 'places')).sort
      assert_equal %w[hiroshima.md river.md street-photo.md], Dir.glob('*.md', base: File.join(dir, 'tags')).sort
    end
  end

  def test_source_photos_file_is_auto_deleted_even_without_delete_flag
    with_tmpdir do |dir|
      setup_fixture(dir)
      bin_dir = setup_mock_bin(dir)
      source_jpg = File.join(dir, 'source_photos/L1000001.jpg')
      File.write(source_jpg, 'dummy-jpg')

      stdout, stderr, status = run_script(
        dir,
        source_jpg,
        env: mock_env(bin_dir, 'MOCK_EXIF_JSON' => JSON.generate([{ 'DateTimeOriginal' => '2026:10:15 10:00:00' }]))
      )

      assert status.success?, stderr
      assert_includes stdout, 'Cleaned up source file:'
      refute File.exist?(source_jpg)
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
    end
  end

  def test_magick_failure_cleans_up_tmp_files_and_keeps_existing_files
    with_tmpdir do |dir|
      setup_fixture(dir)
      bin_dir = setup_mock_bin(dir)
      original_yaml = File.read(File.join(dir, '_data/photos.yml'))
      counter_file = File.join(dir, 'magick_count')
      jpg = File.join(dir, 'incoming/L1000001.jpg')
      File.write(jpg, 'dummy-jpg')

      _stdout, stderr, status = run_script(
        dir,
        jpg,
        env: mock_env(bin_dir, 'MOCK_MAGICK_COUNT_FILE' => counter_file, 'MOCK_MAGICK_FAIL_AT' => '2')
      )

      refute status.success?
      assert_includes stderr, 'Command failed: magick'

      # 1回目で生成した thumb の .tmp.avif を含めて後始末されている
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.tmp.avif'))
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))

      # 既存の画像・データ・元JPGは維持
      assert_equal 'old-thumb-webp', File.read(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
      assert_equal 'old-full-webp',  File.read(File.join(dir, 'assets/images/full/L1000001.webp'))
      assert_equal original_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert File.exist?(jpg)
    end
  end
  def test_invalid_place_slugs_yaml_exits_without_modifying_files
    [
      ["広島県 広島市中区: [unclosed\n", 'YAML構文が不正'],
      ["- hiroshima\n", '形式が不正']
    ].each do |broken_slugs, expected_msg|
      with_tmpdir do |dir|
        setup_fixture(dir)
        original_yaml = File.read(File.join(dir, '_data/photos.yml'))
        File.write(File.join(dir, '_data/place_slugs.yml'), broken_slugs)
        jpg = File.join(dir, 'incoming/L1000001.jpg')
        File.write(jpg, 'dummy-jpg')

        _stdout, stderr, status = run_script(dir, jpg)

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stderr, 'エラー:'
        assert_includes stderr, expected_msg

        assert_equal original_yaml, File.read(File.join(dir, '_data/photos.yml'))
        assert_equal broken_slugs, File.read(File.join(dir, '_data/place_slugs.yml'))
        assert File.exist?(jpg)
        assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.webp'))
        assert File.exist?(File.join(dir, 'assets/images/full/L1000001.webp'))
        refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      end
    end
  end
end
