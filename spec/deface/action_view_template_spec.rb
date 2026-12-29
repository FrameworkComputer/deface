# frozen_string_literal: true

require 'spec_helper'

describe Deface::ActionViewExtensions do
  include_context "mock Rails.application"

  let(:template) { ActionView::Template.new(
    source,
    path,
    handler,
    **options
  ) }

  let(:source) { "<p>test</p>" }
  let(:path) { "/some/path/to/file.erb" }
  let(:handler) { ActionView::Template::Handlers::ERB }
  let(:options) {{
    virtual_path: virtual_path,
    format: format,
    locals: {}
  }}
  let(:format) { :html }
  let(:virtual_path) { "posts/index" }

  describe "with no overrides defined" do
    it "should initialize new template object" do
      expect(template.is_a?(ActionView::Template)).to eq(true)
    end

    it "should return unmodified source" do
      expect(template.source).to eq("<p>test</p>")
    end
  end

  describe "unsupported template" do
    let(:source) { "xml.post => :blah" }
    let(:path) { "/some/path/to/file.erb" }
    let(:handler) { ActionView::Template::Handlers::Builder }
    let(:format) { :xml }

    before(:each) do
      Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", remove: "p")
    end

    it "should return unmodified source" do
      expect(template.source).to eq("xml.post => :blah")
      expect(template.source).not_to include("=&gt;")
    end
  end

  describe ".determine_syntax(handler)" do
    let(:source) { "xml.post => :blah" }
    let(:format) { :xml }

    # Not so BDD, but it keeps us from making mistakes in the future for instance,
    # we test ActionView::Template here with a handler == ....::Handlers::ERB,
    # while in rails it seems it's an instance of ...::Handlers::ERB.
    it "recognizes supported syntaxes" do
      expectations = { Haml::RailsTemplate.new => :haml,
                       ActionView::Template::Handlers::ERB => :erb,
                       ActionView::Template::Handlers::ERB.new => :erb,
                       ActionView::Template::Handlers::Builder => nil }
      expectations.each do |handler, expected|
        expect(template.is_a?(ActionView::Template)).to eq(true)
        expect(described_class.determine_syntax(handler)).to eq(expected), "unexpected result for handler #{handler}"
      end
    end
  end

  describe '#render' do
    let(:source) { "<p>test</p><%= raw(text) %>".inspect }
    let(:local_assigns) { {text: "some <br> text"} }
    let(:lookup_context) { ActionView::LookupContext.new(["#{__dir__}/views"]) }
    let(:view) { ActionView::Base.with_empty_template_cache.new(lookup_context, {}, nil) }
    let(:options) { {
      virtual_path: virtual_path,
      format: format,
      locals: local_assigns.keys
    } }

    it 'renders the template modified by deface using :replace' do
      Deface::Override.new(
        virtual_path: virtual_path,
        name: "Posts#index",
        replace: "p",
        text: "<h1>Argh!</h1>"
      )

      expect(template.render(view, local_assigns)).to eq(%{"<h1>Argh!</h1>some <br> text"})
    end

    it 'renders the template modified by deface using :remove' do
      Deface::Override.new(
        virtual_path: virtual_path,
        name: "Posts#index",
        remove: "p",
      )

      expect(template.render(view, local_assigns)).to eq(%{"some <br> text"})
    end

    it 'keeps both comments of an annotated view' do
      ActionView::Base.annotate_rendered_view_with_filenames = true

      expect(template.render(view, local_assigns)).to match(/BEGIN .*END /m)
    ensure
      ActionView::Base.annotate_rendered_view_with_filenames = false
    end

    context 'with a haml template' do
      let(:source) { "%p test\n= raw(text)\n" }
      let(:handler) { Haml::RailsTemplate.new }

      it 'renders the template modified by deface using :remove' do
        Deface::Override.new(
          virtual_path: virtual_path,
          name: "Posts#index",
          remove: "p",
        )

        expect(template.render(view, local_assigns)).to eq(%{\nsome <br> text\n})
      end
    end

    context 'with a haml template whose overrides change after it was rendered' do
      let(:source) { "%h1 Title\n%p Text\n" }
      let(:handler) { Haml::RailsTemplate.new }

      it 'applies the new overrides to the original source' do
        Deface::Override.new(virtual_path: virtual_path, name: "Posts#index", remove: "p")
        expect(template.render(view, local_assigns).strip).to eq("<h1>Title</h1>")

        Deface::Override.new(virtual_path: virtual_path, name: "Posts#index", remove: "h1")
        expect(template.render(view, local_assigns).strip).to eq("<p>Text</p>")

        Deface::Override.all.clear
        expect(template.render(view, local_assigns).strip).to eq("<h1>Title</h1>\n<p>Text</p>")
      end
    end

    context 'with a haml template containing a false boolean attribute' do
      let(:source) { "%p test\n%input{disabled: locked}\n" }
      let(:handler) { Haml::RailsTemplate.new }
      let(:local_assigns) { {locked: false} }

      it 'omits the attribute' do
        Deface::Override.new(
          virtual_path: virtual_path,
          name: "Posts#index",
          remove: "p",
        )

        expect(template.render(view, local_assigns).strip).to eq("<input >")
      end
    end

    context 'with a slim template containing escaped and unescaped output' do
      let(:source) { "p test\n= text\n== text\n" }
      let(:handler) { Slim::RailsTemplate.new }

      it 'escapes the escaped output once and leaves the rest raw' do
        Deface::Override.new(
          virtual_path: virtual_path,
          name: "Posts#index",
          remove: "p",
        )

        expect(template.render(view, local_assigns).split("\n").reject(&:empty?)).to eq(["some &lt;br&gt; text", "some <br> text"])
      end
    end

    context 'with a slim template' do
      let(:source) { "p test\n= raw(text)\n" }
      let(:handler) { Slim::RailsTemplate.new }

      it 'renders the template modified by deface using :remove' do
        Deface::Override.new(
          virtual_path: virtual_path,
          name: "Posts#index",
          remove: "p",
        )

        expect(template.render(view, local_assigns)).to eq(%{\nsome <br> text\n})
      end
    end
  end
end
