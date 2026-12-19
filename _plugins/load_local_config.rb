# frozen_string_literal: true

require 'yaml'

Jekyll::Hooks.register :site, :after_init do |site|
  local_config_path = File.join(site.source, '_config.local.yml')
  next unless File.exist?(local_config_path)

  loaded = YAML.safe_load_file(local_config_path, aliases: true)
  next unless loaded.is_a?(Hash)

  # 開発モード（jekyll server / serve）時は localhost 等の URL を維持する
  local_url = %r{\Ahttps?://(?:localhost|127\.0\.0\.1|\[::1?\])(?::\d+)?/?\z}
  if Jekyll.env != 'production' && site.config['url'].to_s.match?(local_url)
    loaded.delete('url')
  end

  site.config.replace(Jekyll::Utils.deep_merge_hashes(site.config, loaded))
  Jekyll.logger.info 'Local Config:', "Loaded #{local_config_path}"
end
