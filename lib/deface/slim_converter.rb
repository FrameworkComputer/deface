# frozen_string_literal: true

require 'slim/erb_converter'

module Deface
  class SlimConverter
    class Generator < Temple::Generators::ERB
      def on_dynamic(code)
        "<%== #{code} %>"
      end
    end

    class Engine < ::Slim::ERBConverter
      replace Temple::Generators::ERB, Generator
    end

    def initialize(template)
      @template = template
    end

    def result
      conv = defined?(Slim::RailsTemplate) ? rails_converter : generic_converter
      conv.call(@template).gsub(/<%\s*%>/, '')
    end

    private

    def rails_converter
      Engine.new(
        Temple::OptionMap.new(Slim::RailsTemplate.options.to_h.except(:engine))
      )
    end

    def generic_converter
      Engine.new
    end
  end
end
