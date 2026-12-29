# frozen_string_literal: true

module Deface
  module Sources
    class Source
      class << self
        def to_sym
          self.to_s.demodulize.underscore.to_sym
        end

        private

        def matched_elements(override)
          selector = override.args[to_sym]
          elements = if selector.is_a? Hash
            Deface::Matchers::Range.new(to_s.demodulize, selector[:start], selector[:end]).matches(override.parsed_document).first
          else
            override.parsed_document.css(selector).first(1).presence
          end

          return elements if elements

          override.failure = "failed to match :#{to_sym} selector '#{selector}'"
          Rails.logger.error("\e[1;32mDeface:\e[0m '#{override.name}' #{override.failure}")
          nil
        end
      end
    end
  end
end
