# frozen_string_literal: true

gem 'haml', '~> 7.0'
require 'haml'
require 'ripper'

module Deface
  class HamlConverter
    class AttributeCompiler < Haml::AttributeCompiler
      private

      def runtime_compile(node)
        _html, _attrs, attributes = super
        [:multi, [:static, ' '], attributes]
      end

      def compile_data!(temple, key, values)
        super
        temple.insert(-2, [:static, ' ']) if temple.last.first == :dynamic
      end

      def compile_boolean!(temple, key, values)
        return super unless dynamic?(values.last)

        arguments = [@escape_attrs, @quote, @format, nil].map(&:inspect).join(', ')
        temple << [:static, ' '] << [:dynamic, "::Haml::AttributeBuilder.build(#{arguments}, {#{key.inspect} => (#{values.last.last})})"]
      end

      def compile_common!(temple, key, values)
        temple << [:html, :attr, key, [:escape, true, attribute_value(values.last)]]
      end

      def attribute_value(value)
        type, code = value
        return [:static, code.to_s] if type == :static
        return [:dynamic, "\"\#{#{code}}\""] if dynamic?(value)

        [:static, eval(code).to_s] # rubocop:disable Security/Eval
      end

      def dynamic?(value)
        type, code = value
        type == :dynamic && !Temple::StaticAnalyzer.static?(code)
      end
    end

    class TagCompiler < Haml::Compiler::TagCompiler
      def initialize(identity, options)
        super
        @attribute_compiler = AttributeCompiler.new(identity, options)
      end

      private

      def compile_contents(node)
        return super if node.children.any? || !node.value[:parse] || node.value[:escape_interpolation]

        [:escape, node.value[:escape_html], [:dynamic, node.value[:value]]]
      end
    end

    class ScriptCompiler < Haml::Compiler::ScriptCompiler
      def compile(node)
        return compile_interpolated_plain(node) if node.children.empty? && node.value[:escape_interpolation]

        script = [:escape, node.value[:escape_html], [:dynamic, node.value[:text]]]
        return script if node.children.empty?

        [:multi, script, yield(node), [:code, 'end']]
      end
    end

    class SilentScriptCompiler < Haml::Compiler::SilentScriptCompiler
      def compile(node)
        script = [:code, node.value[:text]]
        return script if node.children.empty?

        [:multi, script, yield(node), [:code, 'end']]
      end
    end

    class Compiler < Haml::Compiler
      def initialize(options = {})
        super
        identity = Haml::Identity.new
        @script_compiler = ScriptCompiler.new(identity, options)
        @silent_script_compiler = SilentScriptCompiler.new
        @tag_compiler = TagCompiler.new(identity, options)
      end

      private

      def runtime_error(error)
        raise error
      end
    end

    class Generator < Temple::Generators::ERB
      def on_escape(flag, exp)
        return compile(exp) unless flag

        type, value = exp
        type == :static ? Haml::Util.escape_html(value) : "<%= #{strip_comment(value)} %>"
      end
      alias on_fescape on_escape

      def on_dynamic(code)
        "<%== #{strip_comment(code)} %>"
      end

      def on_code(code)
        super(strip_comment(code))
      end

      def on_newline
        ''
      end

      private

      def strip_comment(code)
        code = code.strip
        _position, type, token = Ripper.lex(code).last
        type == :on_comment ? strip_comment(code.delete_suffix(token)) : code
      end
    end

    class Engine < Temple::Engine
      define_options(
        format: :html,
        attr_quote: "'",
        escape_html: true,
        escape_attrs: true,
        autoclose: Haml::Engine.options[:autoclose],
        filename: '',
      )

      use Haml::Parser
      use Compiler
      use Haml::HTML
      use Haml::Whitespace
      use Generator
    end

    def initialize(template)
      @template = template
    end

    def result
      Engine.new.call(@template)
    end
  end
end
