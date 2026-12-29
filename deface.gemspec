# frozen_string_literal: true

require_relative 'lib/deface/version'

Gem::Specification.new do |spec|
  spec.name = "deface"
  spec.version = Deface::VERSION
  spec.authors = ["Brian D Quinn"]
  spec.email = "brian@spreecommerce.com"

  spec.summary = "Deface is a library that allows you to customize ERB, Haml and Slim views in Rails"
  spec.description = "Deface is a library that allows you to customize ERB, Haml and Slim views in a Rails application without editing the underlying view."
  spec.homepage = "https://github.com/FrameworkComputer/deface#readme"
  spec.license = "MIT"

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = 'https://github.com/FrameworkComputer/deface'
  spec.metadata['changelog_uri'] = 'https://github.com/FrameworkComputer/deface/blob/main/CHANGELOG.markdown'
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.required_ruby_version = Gem::Requirement.new('>= 3.3')

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  files = Dir.chdir(__dir__) { `git ls-files -z`.split("\x0") }

  spec.files = files.grep_v(%r{^(test|spec|features)/})
  spec.bindir = "exe"
  spec.executables = files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]
  spec.rdoc_options = ["--charset=UTF-8"]
  spec.extra_rdoc_files = ["README.markdown"]

  %w[
    actionview
    railties
  ].each do |rails_gem|
    spec.add_dependency(rails_gem, '>= 8.0')
  end

  spec.add_dependency('nokogiri', '>= 1.6')
  spec.add_dependency('polyglot')
  spec.add_dependency('rainbow', '>= 2.1.0')

  spec.add_development_dependency('appraisal')
  spec.add_development_dependency('bundler-audit')
  spec.add_development_dependency('gem-release')
  spec.add_development_dependency('generator_spec', '~> 0.8')
  spec.add_development_dependency('haml', '~> 7.0')
  spec.add_development_dependency('pry')
  spec.add_development_dependency('pry-byebug')
  spec.add_development_dependency('rspec', '>= 3.1.0')
  spec.add_development_dependency('rubocop')
  spec.add_development_dependency('rubocop-performance')
  spec.add_development_dependency('rubocop-rake')
  spec.add_development_dependency('rubocop-rspec')
  spec.add_development_dependency('simplecov', '>= 0.6.4')
  spec.add_development_dependency('slim', '~> 5.2')
end
