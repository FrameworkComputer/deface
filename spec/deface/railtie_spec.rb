# frozen_string_literal: true

require 'spec_helper'
require 'open3'
require 'tmpdir'

describe 'Deface::Railtie' do
  around do |example|
    Dir.mktmpdir do |directory|
      @root = File.realpath(directory)
      example.run
    end
  end

  before do
    FileUtils.mkdir_p(File.join(@root, 'lib'))
    write_file 'app/overrides/app_override.rb', <<~RUBY
      Deface::Override.new(virtual_path: 'posts/index', name: 'from_app', remove: 'p')
    RUBY
    write_file 'engine/app/overrides/engine_override.rb', <<~RUBY
      Deface::Override.new(virtual_path: 'posts/index', name: 'from_engine', remove: 'p')
    RUBY
  end

  it 'boots an eager loading application when it and an engine define .rb overrides' do
    expect(override_names).to eq('from_app,from_engine')
  end

  it 'boots an eager loading application that adds the overrides of a pack to its paths' do
    write_file 'packs/blog/app/overrides/pack_override.rb', <<~RUBY
      Deface::Override.new(virtual_path: 'posts/index', name: 'from_pack', remove: 'p')
    RUBY
    write_file 'packs/unused/app/overrides/unused_override.rb', <<~RUBY
      Deface::Override.new(virtual_path: 'posts/index', name: 'from_unused_pack', remove: 'p')
    RUBY

    expect(override_names(application_config: <<~RUBY)).to eq('from_app,from_engine,from_pack')
      config.eager_load_paths.push("#{@root}/packs/blog/app/overrides", "#{@root}/packs/unused/app/overrides")
      config.paths.add('app/overrides', with: ['app/overrides', 'packs/blog/app/overrides'])
    RUBY
  end

  it 'keeps an option set in application.rb' do
    expect(override_names(application_config: 'config.deface.namespaced = true')).to eq('blog/application_from_app,blog/engine_from_engine')
  end

  it 'keeps an option set in an environment file' do
    write_file 'config/environments/production.rb', <<~RUBY
      Rails.application.configure { config.deface.namespaced = true }
    RUBY

    expect(override_names).to eq('blog/application_from_app,blog/engine_from_engine')
  end

  describe 'the rake tasks when Deface is disabled' do
    before do
      write_file 'app/views/posts/index.html.erb', '<h1>Title</h1><p>Text</p>'
      write_file 'app/views/posts/_haml.html.haml', '%h1 Haml'
      write_file 'app/views/posts/_slim.html.slim', 'h1 Slim'
      write_file 'app/overrides/partials.rb', <<~RUBY
        Deface::Override.new(virtual_path: 'posts/_haml', name: 'haml', insert_after: 'h1', haml: '%h2 More')
        Deface::Override.new(virtual_path: 'posts/_slim', name: 'slim', insert_after: 'h1', slim: 'h2 More')
      RUBY
    end

    it 'precompiles ERB, Haml and Slim views' do
      run_task 'deface:precompile'

      expect(compiled_view('index')).to eq('<h1>Title</h1>')
      expect(compiled_view('_haml')).to eq('<h1>Haml</h1><h2>More</h2>')
      expect(compiled_view('_slim')).to eq('<h1>Slim</h1><h2>More</h2>')
    end

    it 'keeps the strict locals of ERB, Haml and Slim views' do
      write_file 'app/views/posts/index.html.erb', '<%# locals: (q: 7) %><h1><%= q %></h1><p>Text</p>'
      write_file 'app/views/posts/_haml.html.haml', "-# locals: (q: 7)\n%h1= q"
      write_file 'app/views/posts/_slim.html.slim', "/# locals: ()\nh1 Slim"

      run_task 'deface:precompile'

      expect(compiled_view('index')).to eq('<%# locals: (q: 7) %><h1><%= q %></h1>')
      expect(compiled_view('_haml')).to eq('<%# locals: (q: 7) -%><h1><%= q %></h1><h2>More</h2>')
      expect(compiled_view('_slim')).to eq('<%# locals: (**nil) -%><h1>Slim</h1><h2>More</h2>')
    end

    it 'compiles the other views and then fails when views cannot be compiled' do
      write_file 'app/overrides/a_missing.rb', <<~RUBY
        Deface::Override.new(virtual_path: 'posts/first_missing', name: 'first', remove: 'p')
        Deface::Override.new(virtual_path: 'posts/second_missing', name: 'second', remove: 'p')
      RUBY

      expect { run_task 'deface:precompile' }.to raise_error(RuntimeError, %r{posts/first_missing.*posts/second_missing}m)
      expect(compiled_view('index')).to eq('<h1>Title</h1>')
    end

    it 'reports on the overrides of a view' do
      expect(run_task('deface:failures_by_virtual_path', 'posts/_slim')).to include("'slim' reported no failures")
    end
  end

  def run_task(name, *arguments)
    run_application(application_config: 'config.deface.enabled = false', script: <<~RUBY)
      Rails.application.load_tasks
      Rake::Task['#{name}'].invoke(*#{arguments.inspect})
    RUBY
  end

  def compiled_view(name)
    File.read(File.join(@root, "app/compiled_views/posts/#{name}.html.erb")).delete("\n")
  end

  def override_names(application_config: '')
    run_application(application_config:, script: <<~RUBY)
      print Deface::Override.all.values.flat_map(&:values).map(&:name).sort.join(',')
    RUBY
  end

  def run_application(application_config:, script:)
    write_file 'boot.rb', <<~RUBY
      require 'rails'
      require 'action_controller/railtie'
      require 'haml'
      require 'slim'
      require 'deface'

      module Blog
        class Engine < Rails::Engine
          config.root = "#{@root}/engine"
        end

        class Application < Rails::Application
          config.root = "#{@root}"
          config.load_defaults Rails::VERSION::STRING.to_f
          config.eager_load = true
          config.secret_key_base = 'secret'
          config.logger = Logger.new(nil)
          #{application_config}
        end
      end

      Rails.application.initialize!
      #{script}
    RUBY

    output, errors, status = Open3.capture3({'RAILS_ENV' => 'production'}, RbConfig.ruby, '-I', File.expand_path('../../lib', __dir__), File.join(@root, 'boot.rb'))
    raise errors unless status.success?

    output
  end

  def write_file(path, content)
    file = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, content)
  end
end
