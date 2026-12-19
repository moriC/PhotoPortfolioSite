# frozen_string_literal: true

require 'rake/testtask'

Rake::TestTask.new(:test) do |t|
  t.pattern = 'test/*_test.rb'
  t.verbose = false
end

task default: :test

def jekyll_config_arg
  configs = ['_config.yml']
  local_config = File.expand_path('_config.local.yml', __dir__)
  configs << '_config.local.yml' if File.exist?(local_config)
  configs.join(',')
end

desc 'Start local Jekyll server'
task :server do
  exec 'bundle', 'exec', 'jekyll', 'server', '--config', jekyll_config_arg
end

desc 'Build Jekyll site for production'
task :build do
  ENV['JEKYLL_ENV'] = 'production'
  exec 'bundle', 'exec', 'jekyll', 'build', '--config', jekyll_config_arg
end
