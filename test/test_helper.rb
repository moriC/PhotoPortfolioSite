# frozen_string_literal: true

require 'open3'
require 'rbconfig'
require 'tmpdir'
require 'fileutils'

module TestHelper
  def with_tmpdir
    Dir.mktmpdir do |raw_dir|
      yield File.realpath(raw_dir)
    end
  end

  def setup_mock_bin(dir)
    bin_dir = File.join(dir, 'mock_bin')
    FileUtils.mkdir_p(bin_dir)

    magick_path = File.join(bin_dir, 'magick')
    File.write(magick_path, <<~RUBY)
      #!#{RbConfig.ruby}
      if (log = ENV['MOCK_MAGICK_LOG'])
        File.open(log, 'a') { |f| f.puts(ARGV.join(' ')) }
      end
      if (counter_path = ENV['MOCK_MAGICK_COUNT_FILE'])
        count = File.exist?(counter_path) ? File.read(counter_path).to_i + 1 : 1
        File.write(counter_path, count.to_s)
        if ENV['MOCK_MAGICK_FAIL_AT'] && count == ENV['MOCK_MAGICK_FAIL_AT'].to_i
          warn "mock magick failed on call \#{count}"
          exit 1
        end
      end
      File.write(ARGV.last, "MOCK_AVIF:\#{ARGV.join('|')}")
    RUBY
    File.chmod(0o755, magick_path)

    exiftool_path = File.join(bin_dir, 'exiftool')
    File.write(exiftool_path, <<~RUBY)
      #!#{RbConfig.ruby}
      require 'json'
      if (map_json = ENV['MOCK_EXIF_MAP_JSON'])
        map = JSON.parse(map_json)
        target = File.basename(ARGV.last.to_s)
        if map.key?(target)
          entry = map[target]
          puts JSON.generate(entry.is_a?(Array) ? entry : [entry])
          exit 0
        end
      end
      puts(ENV['MOCK_EXIF_JSON'] || '[{}]')
    RUBY
    File.chmod(0o755, exiftool_path)

    bin_dir
  end

  def mock_env(bin_dir, extra = {})
    { 'PATH' => "#{bin_dir}:#{ENV.fetch('PATH', '')}" }.merge(extra)
  end

  def run_ruby_script(script_path, dir, *args, env: {})
    Open3.capture3(env, RbConfig.ruby, script_path, *args, chdir: dir)
  end
end
