# frozen_string_literal: true

module Deface
  module Sources
    class Haml < Source
      def self.execute(override)
        if Rails.application.config.deface.haml_support
          Deface::HamlConverter.new(override.args[:haml]).result
        else
          raise Deface::NotSupportedError, "`#{override.name}` supplies :haml source, but haml_support is not detected."
        end
      end
    end
  end
end
