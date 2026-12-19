# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'
require 'yaml'
require 'fileutils'

class ResetPhotosTest < Minitest::Test
  SCRIPT_PATH = File.expand_path('../scripts/reset_photos.rb', __dir__)

  def setup_fixture(dir)
    FileUtils.mkdir_p(
      %w[
        _data
        assets/images/thumbs
        assets/images/full
        archives
        tags
        places
        source_photos
      ].map { |path| File.join(dir, path) }
    )

    File.write(File.join(dir, '_data/photos.yml'), [{ 'id' => 'L1000001' }].to_yaml)
    File.write(File.join(dir, '_data/places.yml'), [{ 'prefecture' => '東京都' }].to_yaml)
    File.write(File.join(dir, '_data/geo_cache.json'), '{"35.7,139.8":"東京都 墨田区"}')
    File.write(File.join(dir, '_data/place_slugs.yml'), { '茨城県 鹿嶋市' => 'kashima' }.to_yaml)

    File.write(File.join(dir, 'assets/images/thumbs/L1000001.avif'), 'thumb')
    File.write(File.join(dir, 'assets/images/thumbs/.gitkeep'), '')
    File.write(File.join(dir, 'assets/images/full/L1000001.avif'), 'full')
    File.write(File.join(dir, 'assets/images/full/.gitkeep'), '')
    File.write(File.join(dir, 'source_photos/L1000001.jpg'), 'raw')

    File.write(File.join(dir, 'archives/2026-12.md'), 'archive')
    File.write(File.join(dir, 'tags/tokyo.md'), 'tag')
    File.write(File.join(dir, 'places/tokyo-sumida.md'), 'place')
  end

  def run_script(dir, *args, stdin_data: '')
    Open3.capture3(RbConfig.ruby, SCRIPT_PATH, *args, chdir: dir, stdin_data: stdin_data)
  end

  def assert_nothing_deleted(dir)
    assert File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
    assert File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
    assert File.exist?(File.join(dir, 'archives/2026-12.md'))
    assert File.exist?(File.join(dir, 'tags/tokyo.md'))
    assert File.exist?(File.join(dir, 'places/tokyo-sumida.md'))
    assert_equal 1, YAML.load_file(File.join(dir, '_data/photos.yml')).size
    assert_equal 1, YAML.load_file(File.join(dir, '_data/places.yml')).size
  end

  def assert_fully_reset(dir)
    # 変換済み画像と生成済みページは削除される
    refute File.exist?(File.join(dir, 'assets/images/thumbs/L1000001.avif'))
    refute File.exist?(File.join(dir, 'assets/images/full/L1000001.avif'))
    assert_equal [], Dir.glob(File.join(dir, 'archives/*.md'))
    assert_equal [], Dir.glob(File.join(dir, 'tags/*.md'))
    assert_equal [], Dir.glob(File.join(dir, 'places/*.md'))

    # メタデータ・撮影エリア一覧は空配列に初期化される
    assert_equal [], YAML.load_file(File.join(dir, '_data/photos.yml'))
    assert_equal [], YAML.load_file(File.join(dir, '_data/places.yml'))

    # フォルダ・.gitkeep・元JPG・キャッシュ・辞書は保持される
    assert File.directory?(File.join(dir, 'assets/images/thumbs'))
    assert File.directory?(File.join(dir, 'assets/images/full'))
    assert File.exist?(File.join(dir, 'assets/images/thumbs/.gitkeep'))
    assert File.exist?(File.join(dir, 'assets/images/full/.gitkeep'))
    assert File.exist?(File.join(dir, 'source_photos/L1000001.jpg'))
    assert_equal '{"35.7,139.8":"東京都 墨田区"}', File.read(File.join(dir, '_data/geo_cache.json'))
    assert_equal({ '茨城県 鹿嶋市' => 'kashima' }, YAML.load_file(File.join(dir, '_data/place_slugs.yml')))
  end

  def test_rejects_wrong_confirmation_inputs
    ["\n", "y\n", "reset\n", "YES\n"].each do |input|
      Dir.mktmpdir do |dir|
        setup_fixture(dir)

        stdout, stderr, status = run_script(dir, stdin_data: input)

        assert status.success?, stderr
        assert_includes stdout, '処理を中止しました。'
        assert_nothing_deleted(dir)
      end
    end
  end

  def test_resets_when_user_types_exact_reset
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      stdout, stderr, status = run_script(dir, stdin_data: "RESET\n")

      assert status.success?, stderr
      assert_includes stdout, 'Reset _data/photos.yml and _data/places.yml to empty lists.'
      assert_includes stdout, 'Preserved _data/geo_cache.json.'
      assert_includes stdout, 'Preserved _data/place_slugs.yml.'
      assert_fully_reset(dir)
    end
  end

  def test_resets_with_force_flag
    Dir.mktmpdir do |dir|
      setup_fixture(dir)

      stdout, stderr, status = run_script(dir, '--force')

      assert status.success?, stderr
      assert_includes stdout, '完了しました。'
      assert_fully_reset(dir)
    end
  end
end
