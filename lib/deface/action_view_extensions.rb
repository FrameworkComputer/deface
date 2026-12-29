# frozen_string_literal: true

module Deface::ActionViewExtensions
  def self.determine_syntax(handler)
    return unless Rails.application.config.deface.enabled

    if handler.class.to_s == "Haml::RailsTemplate"
      :haml
    elsif handler.class.to_s == "Slim::RailsTemplate"
      :slim
    elsif handler.to_s.demodulize == "ERB" || handler.class.to_s.demodulize == "ERB"
      :erb
    else
      nil
    end
  end

  module DefacedTemplate
    def encode!
      return super unless Rails.application.config.deface.enabled

      @handler = @original_handler ||= @handler
      source = super
      syntax = Deface::ActionViewExtensions.determine_syntax(@handler)
      overrides = Deface::Override.find(
        locals: @locals,
        format: @format,
        variant: @variant,
        virtual_path: @virtual_path,
      )

      if syntax && overrides.any?
        @handler = ActionView::Template::Handlers::ERB

        source = Deface::Override.apply_overrides(
          Deface::Override.convert_source(source, syntax: syntax),
          overrides: overrides
        )
      end

      source
    end

    private

    def compile!(view)
      return super unless Rails.application.config.deface.enabled

      @compile_mutex.synchronize do
        current_deface_hash = Deface::Override.find(virtual_path: @virtual_path).map(&:args).hash
        @deface_hash = current_deface_hash if @deface_hash.nil?

        if @deface_hash != current_deface_hash
          @compiled = nil
          @deface_hash = current_deface_hash
        end
      end

      super
    end

    ActionView::Template.prepend self
  end
end
