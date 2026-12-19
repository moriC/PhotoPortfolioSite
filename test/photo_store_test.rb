# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require 'yaml'
require 'fileutils'
require_relative '../scripts/lib/photo_store'

class PhotoStoreTest < Minitest::Test
  def test_load_photos_reads_default_data_file
    expected = [
      { 'id' => 'L1000001', 'date' => '2026-12-01 12:00:00', 'title' => 'Sumida Dusk' }
    ]

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p('_data')
        File.write(PhotoStore::DATA_FILE, expected.to_yaml)

        assert_equal expected, PhotoStore.load_photos
      end
    end
  end

  def test_load_photos_returns_empty_array_for_empty_or_comment_only_yaml
    ['', "# comment only\n", "false\n"].each do |content|
      Dir.mktmpdir do |dir|
        path = File.join(dir, 'photos.yml')
        File.write(path, content)

        assert_equal [], PhotoStore.load_photos(path)
      end
    end
  end

  def test_load_photos_missing_file_behavior
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'nonexistent.yml')

      assert_equal [], PhotoStore.load_photos(path, allow_missing: true)

      error = assert_raises(PhotoStore::MissingFileError) do
        PhotoStore.load_photos(path, allow_missing: false)
      end
      assert_includes error.message, '見つかりません'
    end
  end

  def test_load_photos_raises_for_invalid_formats
    invalid_yaml_samples = [
      "id: L1000001\n",           # Hash
      "just a string\n",          # String
      "- L1000001\n- L1000002\n", # 文字列の配列
      "- id: L1000001\n- \n"      # nil が混在した配列
    ]

    invalid_yaml_samples.each do |content|
      Dir.mktmpdir do |dir|
        path = File.join(dir, 'photos.yml')
        File.write(path, content)

        error = assert_raises(PhotoStore::InvalidFormatError) do
          PhotoStore.load_photos(path)
        end
        assert_includes error.message, '形式が不正'
      end
    end
  end

  def test_load_photos_raises_for_broken_yaml_syntax
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'photos.yml')
      File.write(path, "---\n- id: [unclosed\n")

      error = assert_raises(PhotoStore::InvalidFormatError) do
        PhotoStore.load_photos(path)
      end
      assert_includes error.message, 'YAML構文が不正'
    end
  end

  def test_sort_photos_orders_by_date_then_id_descending
    photos = [
      { 'id' => 'L1000001', 'date' => '2026-11-01 10:00:00' },
      { 'id' => 'L1000003', 'date' => '2026-12-01 12:00:00' },
      { 'id' => 'L1000002', 'date' => '2026-12-01 12:00:00' },
      { 'id' => 'L1000004', 'date' => '2026-12-02 09:00:00' }
    ]

    sorted = PhotoStore.sort_photos(photos)

    assert_equal %w[L1000004 L1000003 L1000002 L1000001], sorted.map { |p| p['id'] }
  end

  def test_sort_photos_handles_missing_or_nil_fields_and_empty_array
    assert_equal [], PhotoStore.sort_photos([])

    photos = [
      { 'id' => nil, 'date' => nil },
      { 'id' => 'L1000001', 'date' => '2026-12-01 12:00:00' },
      { 'id' => 'L1000002' }
    ]

    sorted = PhotoStore.sort_photos(photos)

    assert_equal ['L1000001', 'L1000002', nil], sorted.map { |p| p['id'] }
  end

  def test_sort_photos_is_non_destructive
    photos = [
      { 'id' => 'L1000001', 'date' => '2026-11-01 10:00:00' },
      { 'id' => 'L1000002', 'date' => '2026-12-01 12:00:00' }
    ]

    PhotoStore.sort_photos(photos)

    assert_equal %w[L1000001 L1000002], photos.map { |p| p['id'] }
  end
end
