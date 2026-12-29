# frozen_string_literal: true

module Deface
  module Sources
    class Cut < Source
      def self.execute(override)
        elements = matched_elements(override)
        Deface::Parser.undo_erb_markup!(elements.map { |element| element.remove.to_s }.join) if elements
      end
    end
  end
end
