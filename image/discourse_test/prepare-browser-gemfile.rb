# frozen_string_literal: true

require "bundler"

lockfile_path, gemfile_path = ARGV
lockfile = Bundler::LockfileParser.new(File.read(lockfile_path))
driver = lockfile.specs.find { |spec| spec.name == "mini_capybara_driver" }
exit unless driver

registry = "https://rubygems.org"
git_options =
  case source = driver.source
  when Bundler::Source::Git
    abort "mini_capybara_driver needs a Git revision in #{lockfile_path}" unless source.revision
    ", git: #{source.uri.dump}, ref: #{source.revision.dump}"
  when Bundler::Source::Rubygems
    abort "mini_capybara_driver needs one gem registry in #{lockfile_path}" unless source.remotes.one?
    registry = source.remotes.first.to_s
    ""
  else
    abort "mini_capybara_driver needs a Git or RubyGems source in #{lockfile_path}"
  end

File.write(gemfile_path, <<~GEMFILE)
  source #{registry.dump}

  gem "mini_capybara_driver", #{"= #{driver.version}".dump}#{git_options}
GEMFILE
