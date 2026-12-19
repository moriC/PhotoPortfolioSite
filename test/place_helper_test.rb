# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require 'yaml'
require 'fileutils'
require_relative '../scripts/lib/place_helper'

class PlaceHelperTest < Minitest::Test
  def test_sanitize_slug
    assert_equal 'yokohama-nakaku', PlaceHelper.sanitize_slug('  Yokohama_Nakaku! ')
    assert_equal 'higashi-hiroshima', PlaceHelper.sanitize_slug('Higashi--Hiroshima')
  end

  def test_resolve_slug_priority_and_auto_mapping
    custom = {
      '茨城県 鹿嶋市' => 'kashima',
      '神奈川県 横浜市中区' => 'yokohama-nakaku'
    }

    # _data/place_slugs.yml の手動登録が最優先
    assert_equal ['ibaraki-kashima', true], PlaceHelper.resolve_slug('茨城県 鹿嶋市', custom)
    assert_equal ['kanagawa-yokohama-nakaku', true], PlaceHelper.resolve_slug('神奈川県 横浜市中区', custom)

    # 東京23区は自動変換
    assert_equal ['tokyo-sumida', true], PlaceHelper.resolve_slug('東京都 墨田区', {})

    # 都道府県のみ
    assert_equal ['tokyo', true], PlaceHelper.resolve_slug('東京都', {})

    # 未登録の市区町村はフォールバック（mapped = false）
    assert_equal ['ibaraki-鹿嶋市', false], PlaceHelper.resolve_slug('茨城県 鹿嶋市', {})
  end

  def test_sort_city_key_ordering
    tokyo_cities = %w[調布市 墨田区 千代田区]
    sorted_tokyo = tokyo_cities.sort_by { |city| PlaceHelper.sort_city_key('東京都', city) }
    assert_equal %w[千代田区 墨田区 調布市], sorted_tokyo

    hiroshima_cities = %w[〇〇村 △△町 三原市 広島市中区]
    sorted_hiroshima = hiroshima_cities.sort_by { |city| PlaceHelper.sort_city_key('広島県', city) }
    assert_equal %w[広島市中区 三原市 △△町 〇〇村], sorted_hiroshima
  end

  def test_rebuild_places_in_isolated_directory
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        # 0枚になった旧ページが削除されることを確認するためのダミー
        File.write('places/old-removed.md', "---\n---\n")

        photos = [
          { 'id' => 'L1000001', 'location' => '東京都 墨田区' },
          { 'id' => 'L1000002', 'location' => '茨城県 鹿嶋市' },
          { 'id' => 'L1000003', 'location' => nil }
        ]

        # 1回目: 未登録の撮影地がある状態
        out, _err = capture_io { PlaceHelper.rebuild_places!(photos) }

        assert File.exist?('_data/place_slugs.yml')
        slugs_yml = YAML.load_file('_data/place_slugs.yml')
        assert_equal '', slugs_yml['茨城県 鹿嶋市'].to_s
        assert_match(/未設定.*1/, out)

        assert File.exist?('places/tokyo-sumida.md')
        refute File.exist?('places/old-removed.md')
        assert_equal 'tokyo-sumida', photos[0]['place_slug']
        assert_equal 'ibaraki-鹿嶋市', photos[1]['place_slug']
        assert_nil photos[2]['place_slug']

        # 2回目: 英語スラッグを登録して再生成
        File.write('_data/place_slugs.yml', { '茨城県 鹿嶋市' => 'kashima' }.to_yaml)
        capture_io { PlaceHelper.rebuild_places!(photos) }

        assert File.exist?('places/ibaraki-kashima.md')
        refute File.exist?('places/ibaraki-鹿嶋市.md')
        assert_equal 'ibaraki-kashima', photos[1]['place_slug']

        places_yml = YAML.load_file('_data/places.yml')
        assert_equal %w[茨城県 東京都], places_yml.map { |entry| entry['prefecture'] }
      end
    end
  end
  def test_place_slug_does_not_duplicate_prefecture_prefix
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        slugs = {
          '広島県 広島市中区' => 'hiroshima-nakaku',
          '東京都 墨田区'     => 'tokyo-sumida',
          '広島県 広島市'     => 'hiroshima'
        }
        File.write('_data/place_slugs.yml', slugs.to_yaml)

        photos = [
          { 'id' => 'L1000001', 'title' => 'Sample 1', 'date' => '2026-12-01 12:00:00', 'location' => '広島県 広島市中区' },
          { 'id' => 'L1000002', 'title' => 'Sample 2', 'date' => '2026-12-01 12:00:00', 'location' => '東京都 墨田区' },
          { 'id' => 'L1000003', 'title' => 'Sample 3', 'date' => '2026-12-01 12:00:00', 'location' => '広島県 広島市' }
        ]

        PlaceHelper.rebuild_places!(photos)

        assert_equal 'hiroshima-nakaku', photos[0]['place_slug']
        assert_equal 'tokyo-sumida',     photos[1]['place_slug']
        assert_equal 'hiroshima',        photos[2]['place_slug']

        assert_equal %w[
          places/hiroshima-nakaku.md
          places/hiroshima.md
          places/tokyo-sumida.md
        ], Dir.glob('places/*.md').sort

        refute File.exist?('places/hiroshima-hiroshima-nakaku.md')
        refute File.exist?('places/tokyo-tokyo-sumida.md')
        refute File.exist?('places/hiroshima-hiroshima.md')
      end
    end
  end

  def test_place_slug_keeps_normal_and_non_prefix_matches
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        slugs = {
          '広島県 広島市南区' => 'minamiku',
          '広島県 東広島市'   => 'higashi-hiroshima'
        }
        File.write('_data/place_slugs.yml', slugs.to_yaml)

        photos = [
          { 'id' => 'L1000004', 'title' => 'Sample 4', 'date' => '2026-12-01 12:00:00', 'location' => '広島県 広島市南区' },
          { 'id' => 'L1000005', 'title' => 'Sample 5', 'date' => '2026-12-01 12:00:00', 'location' => '広島県 東広島市' }
        ]

        PlaceHelper.rebuild_places!(photos)

        assert_equal 'hiroshima-minamiku',          photos[0]['place_slug']
        assert_equal 'hiroshima-higashi-hiroshima', photos[1]['place_slug']
        assert_equal %w[
          places/hiroshima-higashi-hiroshima.md
          places/hiroshima-minamiku.md
        ], Dir.glob('places/*.md').sort
      end
    end
  end
  def test_rebuild_places_escapes_backslash_and_quotes_in_slug_file
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        # YAMLダブルクォート文字列内で未エスケープだと不正エスケープ（\k）になる地名
        unmapped_place = '不明県 "テスト" \\k 地区'
        photos = [
          { 'id' => 'L1000001', 'title' => 'Sample', 'date' => '2026-12-01 12:00:00', 'location' => unmapped_place }
        ]

        capture_io { PlaceHelper.rebuild_places!(photos) }

        raw = File.read('_data/place_slugs.yml')
        parsed = YAML.safe_load(raw)
        assert_kind_of Hash, parsed
        assert_equal '', parsed[unmapped_place]
      end
    end
  end

  def test_rebuild_places_warns_on_slug_collision
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        File.write('_data/place_slugs.yml', { '広島県 広島市' => 'hiroshima' }.to_yaml)

        photos = [
          { 'id' => 'L1000001', 'title' => 'Sample 1', 'date' => '2026-12-01 12:00:00', 'location' => '広島県 広島市' },
          { 'id' => 'L1000002', 'title' => 'Sample 2', 'date' => '2026-12-01 12:00:00', 'location' => '広島県' },
          { 'id' => 'L1000003', 'title' => 'Sample 3', 'date' => '2026-12-01 12:00:00', 'location' => '東京都 墨田区' }
        ]

        _stdout, stderr = capture_io { PlaceHelper.rebuild_places!(photos) }

        assert_match(/重複/, stderr)
        collision_line = stderr.lines.find { |line| line.include?('/hiroshima/') }
        refute_nil collision_line
        places_part = collision_line.split('<-', 2).last.to_s
        assert_equal ['広島県', '広島県 広島市'], places_part.split(',').map(&:strip).sort
        refute_match(/tokyo-sumida|東京都 墨田区/, stderr)

        assert_equal %w[places/hiroshima.md places/tokyo-sumida.md], Dir.glob('places/*.md').sort
      end
    end
  end

  def test_rebuild_places_raises_on_corrupted_or_non_hash_slug_file
    [
      ["広島県 広島市中区: [unclosed\n", /YAML構文が不正/],
      ["- hiroshima\n", /形式が不正/]
    ].each do |broken_yaml, expected_pattern|
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          FileUtils.mkdir_p(%w[_data places])
          File.write('_data/place_slugs.yml', broken_yaml)
          File.write('_data/places.yml', "keep-places\n")
          File.write('places/tokyo-sumida.md', 'keep-md')

          photos = [
            { 'id' => 'L1000001', 'title' => 'Sample', 'date' => '2026-12-01 12:00:00', 'location' => '東京都 墨田区' }
          ]

          err = assert_raises(PlaceHelper::InvalidSlugFileError) do
            capture_io { PlaceHelper.rebuild_places!(photos) }
          end

          assert_match(expected_pattern, err.message)
          assert_equal broken_yaml, File.read('_data/place_slugs.yml')
          assert_equal "keep-places\n", File.read('_data/places.yml')
          assert_equal 'keep-md', File.read('places/tokyo-sumida.md')
          assert_nil photos[0]['place_slug']
        end
      end
    end
  end

  def test_rebuild_places_accepts_comment_only_slug_file
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        FileUtils.mkdir_p(%w[_data places])
        File.write('_data/place_slugs.yml', "# コメントのみ\n")

        photos = [
          { 'id' => 'L1000001', 'title' => 'Sample', 'date' => '2026-12-01 12:00:00', 'location' => '東京都 墨田区' }
        ]

        capture_io { PlaceHelper.rebuild_places!(photos) }

        assert_equal 'tokyo-sumida', photos[0]['place_slug']
      end
    end
  end
end
