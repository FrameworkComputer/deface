# frozen_string_literal: true

module Deface
  class Railtie < Rails::Railtie
    # include rake tasks.
    #
    rake_tasks do
      %w{utils precompile}.each { |r| load File.join([File.dirname(__FILE__) , "../../tasks/#{r}.rake"]) }
    end

    def self.activate
      if Rails.application.config.deface.enabled
        #load all overrides
        Rails.application.config.deface.overrides.load_all Rails.application
      end

    end

    def self.override_directories(railtie)
      directories = [railtie.root.join('app/overrides')]
      return directories unless railtie.respond_to?(:paths)

      directories + railtie.paths['app/overrides'].to_a + railtie.config.eager_load_paths.select { |path| path.to_s.end_with?('app/overrides') }
    end

    config.to_prepare { Deface::Railtie.activate }

    # configures basic deface environment, which gets replaced
    # with real environment if deface is not disabled
    #
    config.deface = ActiveSupport::OrderedOptions.new
    config.deface.enabled = true
    config.deface.namespaced = false

    # injects path for compiled views
    #
    initializer "deface.precompile.inject_views", before: :add_view_paths do |app|
      app.paths["app/views"].unshift "app/compiled_views"
    end

    # keep app/overrides out of the autoloaders for app and all railties
    # as we require them manually depending on configuration values
    #
    initializer "deface.ignore_overrides", before: :setup_main_autoloader do |app|
      [*app.railties._all, app].each do |railtie|
        next unless railtie.respond_to?(:root)

        Rails.autoloaders.each { |autoloader| autoloader.ignore(*Deface::Railtie.override_directories(railtie)) }
      end
    end

    # sets up deface environment and requires / loads all
    # overrides if deface is enabled.
    #
    initializer "deface.environment", after: :load_environment_config do |app|
      if app.config.deface.enabled
        # only decorate ActionView if deface is enabled
        Deface::Environment.install(app)

        if Dir.glob(app.root.join("app/compiled_views", "**/*.erb")).present?
          puts "[WARNING] Precompiled views present and Deface is enabled, this can result in overrides being applied twice."
        end
      else
        # deface is disabled so clear any overrides
        # that might have been manually required
        # won't get loaded but just in case
        Deface::Override._early.clear
      end
    end
  end
end
