# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'
require 'yaml'
require 'fileutils'

class DeletePhotoTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../scripts/delete_photo.rb', __dir__)

  def setup_fixture(dir)
    FileUtils.mkdir_p(
      %w[
        _data
        assets/images/thumbs
        assets/images/full
        archives
        tags
        places
      ].map { |path| File.join(dir, path) }
    )

    photos = [
      {
        'id' => 'L1000001',
        'title' => 'Sumida Dusk',
        'date_label' => '2026.12.01',
        'year_month' => '2026-12',
        'location' => '東京都 墨田区',
        'tags' => ['Tokyo', 'Night View']
      },
      {
        'id' => 'L1000002',
        'title' => 'Kashima Dawn',
        'date_label' => '2026.11.15',
        'year_month' => '2026-11',
        'location' => '茨城県 鹿嶋市',
        'tags' => ['Tokyo', 'Street Photo']
      }
    ]

    File.write(File.join(dir, '_data/photos.yml'), photos.to_yaml)
    File.write(File.join(dir, '_data/place_slugs.yml'), { '茨城県 鹿嶋市' => 'kashima' }.to_yaml)
    File.write(File.join(dir, '_data/geo_cache.json'), '{"ok":true}')

    %w[L1000001.avif L1000002.avif].each do |file|
      File.write(File.join(dir, 'assets/images/thumbs', file), 'thumb')
      File.write(File.join(dir, 'assets/images/full', file), 'full')
    end

    # 削除前の生成済みページ相当
    File.write(File.join(dir, 'archives/2026-12.md'), 'old')
    File.write(File.join(dir, 'archives/2026-11.md'), 'old')
    File.write(File.join(dir, 'tags/tokyo.md'), 'old')
    File.write(File.join(dir, 'tags/night-view.md'), 'old')
    File.write(File.join(dir, 'tags/street-photo.md'), 'old')
    File.write(File.join(dir, 'places/tokyo-sumida.md'), 'old')
    File.write(File.join(dir, 'places/ibaraki-kashima.md'), 'old')
  end

  def run_script(dir, *args, stdin_data: '')
    Open3.capture3(RbConfig.ruby, SCRIPT_PATH, *args, chdir: dir, stdin_data: stdin_data)
  end

  def test_delete_single_photo_with_force_and_regenerate_pages
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      stdout, stderr, status = run_script(dir, 'L1000001', '--force')

      assert status.success?, stderr
      assert_includes stdout, 'Deleted 2 image file(s).'
      assert_includes stdout, 'Updated _data/photos.yml (remaining: 1 photos).'

      # 対象画像だけ削除され、他は残る
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      refute File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000002.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000002.avif'))

      # 0枚になったページは削除、残った写真のページは保持・再生成される
      refute File.exist?(File.join(dir, 'archives/2026-12.md'))
      assert File.exist?(File.join(dir, 'archives/2026-11.md'))
      refute File.exist?(File.join(dir, 'tags/night-view.md'))
      assert File.exist?(File.join(dir, 'tags/tokyo.md'))
      assert File.exist?(File.join(dir, 'tags/street-photo.md'))
      refute File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
      assert File.exist?(File.join(dir, 'places/ibaraki-kashima.md'))

      # YAML データとキャッシュ・辞書の整合性
      remaining = YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal ['L1000002'], remaining.map { |p| p['id'] }
      assert_equal 'ibaraki-kashima', remaining.first['place_slug']

      places = YAML.load_file(File.join(dir, '_data/places.yml'))
      assert_equal ['茨城県'], places.map { |entry| entry['prefecture'] }

      assert_equal({ '茨城県 鹿嶋市' => 'kashima' }, YAML.load_file(File.join(dir, '_data/place_slugs.yml')))
      assert_equal '{"ok":true}', File.read(File.join(dir, '_data/geo_cache.json'))
    end
  end

  def test_delete_multiple_ids_with_extension_normalization
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      _stdout, stderr, status = run_script(dir, 'L1000001.jpg', 'L1000002.dng', '--force')

      assert status.success?, stderr
      assert_equal [], YAML.load_file(File.join(dir, '_data/photos.yml'))
      assert_equal [], YAML.load_file(File.join(dir, '_data/places.yml'))
      assert_equal [], Dir.glob(File.join(dir, 'archives/*.md'))
      assert_equal [], Dir.glob(File.join(dir, 'tags/*.md'))
      assert_equal [], Dir.glob(File.join(dir, 'places/*.md'))
      assert File.exist?(File.join(dir, '_data/place_slugs.yml'))
    end
  end

  def test_cancel_without_force_leaves_all_files_intact
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      stdout, stderr, status = run_script(dir, 'L1000001', stdin_data: "n\n")

      assert status.success?, stderr
      assert_includes stdout, '処理を中止しました。'
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
      assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
      assert_equal 2, YAML.load_file(File.join(dir, '_data/photos.yml')).size
    end
  end

  def test_confirm_with_y_deletes_photo
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      _stdout, stderr, status = run_script(dir, 'L1000001', stdin_data: "y\n")

      assert status.success?, stderr
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert_equal ['L1000002'], YAML.load_file(File.join(dir, '_data/photos.yml')).map { |p| p['id'] }
    end
  end

  def test_delete_orphan_images_only
    Dir.mktmpdir do |dir|
      setup_fixture(dir)
      File.write(File.join(dir, 'assets/images/thumbs/L9999999.webp'), 'orphan-thumb')
      File.write(File.join(dir, 'assets/images/full/L9999999.webp'), 'orphan-full')

      stdout, stderr, status = run_script(dir, 'L9999999', '--force')

      assert status.success?, stderr
      assert_includes stderr, "ID 'L9999999' は _data/photos.yml に登録されていません"
      assert_includes stdout, 'Deleted 2 image file(s).'
      refute File.exist?(File.join(dir, 'assets/images/thumbs/L9999999.webp'))
      refute File.exist?(File.join(dir, 'assets/images/full/L9999999.webp'))
      assert_equal 2, YAML.load_file(File.join(dir, '_data/photos.yml')).size
    end
  end

  def test_error_when_target_not_found_or_no_args
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      stdout_empty, _stderr_empty, status_empty = run_script(dir)
      refute status_empty.success?
      assert_equal 1, status_empty.exitstatus
      assert_includes stdout_empty, '使い方:'

      _stdout_missing, stderr_missing, status_missing = run_script(dir, 'L8888888', '--force')
      refute status_missing.success?
      assert_equal 1, status_missing.exitstatus
      assert_includes stderr_missing, '削除対象のデータ・ファイルが見つかりませんでした。'
    end
  end

  def test_invalid_photos_yaml_exits_without_deleting_files
    ["id: L1000001\n", "- id: L1000001\n- \n"].each do |broken_yaml|
      Dir.mktmpdir do |dir|
        setup_fixture(dir)
        File.write(File.join(dir, '_data/photos.yml'), broken_yaml)

        _stdout, stderr, status = run_script(dir, 'L1000001', '--force')

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stderr, 'エラー:'
        assert_includes stderr, '形式が不正'

        # 不正YAMLも画像・生成済みページも変更・削除されない
        assert_equal broken_yaml, File.read(File.join(dir, '_data/photos.yml'))
        assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
        assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
        assert File.exist?(File.join(dir, 'archives/2026-12.md'))
        assert File.exist?(File.join(dir, 'tags/tokyo.md'))
        assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
      end
    end
  end

  def test_broken_yaml_syntax_exits_without_deleting_files
    Dir.mktmpdir do |dir|
      setup_fixture(dir)
      broken_yaml = "---\n- id: [unclosed\n"
      File.write(File.join(dir, '_data/photos.yml'), broken_yaml)

      _stdout, stderr, status = run_script(dir, 'L1000001', '--force')

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, 'エラー:'
      assert_includes stderr, 'YAML構文が不正'

      assert_equal broken_yaml, File.read(File.join(dir, '_data/photos.yml'))
      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
      assert File.exist?(File.join(dir, 'archives/2026-12.md'))
      assert File.exist?(File.join(dir, 'tags/tokyo.md'))
      assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
    end
  end

  def test_missing_photos_yaml_exits_without_deleting_files
    Dir.mktmpdir do |dir|
      setup_fixture(dir)
      FileUtils.rm_f(File.join(dir, '_data/photos.yml'))

      _stdout, stderr, status = run_script(dir, 'L1000001', '--force')

      refute status.success?
      assert_equal 1, status.exitstatus
      assert_includes stderr, 'エラー:'
      assert_includes stderr, '見つかりません'

      assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
      assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
      assert File.exist?(File.join(dir, 'archives/2026-12.md'))
      assert File.exist?(File.join(dir, 'tags/tokyo.md'))
      assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
    end
  end

  def test_invalid_place_slugs_yaml_exits_without_deleting_files
    [
      ["広島県 広島市中区: [unclosed\n", 'YAML構文が不正'],
      ["- hiroshima\n", '形式が不正']
    ].each do |broken_slugs, expected_msg|
      Dir.mktmpdir do |dir|
        FileUtils.mkdir_p(
          %w[_data assets/images/thumbs assets/images/full archives tags places].map { |p| File.join(dir, p) }
        )
        photos_yaml = [{
          'id'         => 'L1000001',
          'title'      => 'Sumida Dusk',
          'date'       => '2026-12-01 12:00:00',
          'date_label' => '2026.12.01',
          'year_month' => '2026-12',
          'location'   => '東京都 墨田区',
          'tags'       => ['Tokyo']
        }].to_yaml
        File.write(File.join(dir, '_data/photos.yml'), photos_yaml)
        File.write(File.join(dir, '_data/place_slugs.yml'), broken_slugs)
        File.write(File.join(dir, 'assets/images/thumbs/L1000001.avif'), 'keep-thumb')
        File.write(File.join(dir, 'assets/images/full/L1000001.avif'), 'keep-full')
        File.write(File.join(dir, 'archives/2026-12.md'), 'keep')
        File.write(File.join(dir, 'tags/tokyo.md'), 'keep')
        File.write(File.join(dir, 'places/tokyo-sumida.md'), 'keep')

        _stdout, stderr, status = run_script(dir, 'L1000001', '--force')

        refute status.success?
        assert_equal 1, status.exitstatus
        assert_includes stderr, 'エラー:'
        assert_includes stderr, expected_msg

        assert_equal photos_yaml, File.read(File.join(dir, '_data/photos.yml'))
        assert_equal broken_slugs, File.read(File.join(dir, '_data/place_slugs.yml'))
        assert_equal 'keep-thumb', File.read(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
        assert_equal 'keep-full',  File.read(File.join(dir, 'assets/images/full/L1000001.avif'))
        assert_equal 'keep', File.read(File.join(dir, 'archives/2026-12.md'))
        assert_equal 'keep', File.read(File.join(dir, 'tags/tokyo.md'))
        assert_equal 'keep', File.read(File.join(dir, 'places/tokyo-sumida.md'))
      end
    end
  end
end
