# frozen_string_literal: true

module Deface
  module Sources
    class Copy < Source
      def self.execute(override)
        elements = matched_elements(override)
        Deface::Parser.undo_erb_markup!(elements.map(&:to_s).join) if elements
      end
    end
  end
end
