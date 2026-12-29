# frozen_string_literal: true

module Deface
  class Precompiler

    extend Deface::TemplateHelper

    def self.precompile
      base_path = Rails.root.join("app/compiled_views")
      failures = []
      Deface::Environment.install_when_disabled(Rails.application)

      Rails.application.config.deface.overrides.all.each_key do |virtual_path|
        template_path = base_path.join( "#{virtual_path}.html.erb")

        FileUtils.mkdir_p template_path.dirname
        begin
          source = load_template_source(virtual_path.to_s, false, true)
          if source.blank?
            raise "Compiled source was blank for '#{virtual_path}'"
          end
          File.open(template_path, 'w') {|f| f.write "#{strict_locals_comment(virtual_path.to_s)}#{source}" }
        rescue StandardError => e
          failures << "Unable to precompile '#{virtual_path}' due to: #{e.message}"
        end
      end

      raise PrecompileError, failures.join("\n") if failures.any?
    end

    def self.strict_locals_comment(virtual_path)
      lookup_context = Deface::TemplateHelper.lookup_context
      template = lookup_context.disable_cache { lookup_context.find(virtual_path) }
      return if Deface::ActionViewExtensions.determine_syntax(template.handler) == :erb
      return unless (locals = template.strict_locals!)

      "<%# locals: (#{locals}) -%>\n"
    end
    private_class_method :strict_locals_comment
  end
end
