# frozen_string_literal: true

require 'spec_helper'

module Deface
  describe Applicator do
    include_context "mock Rails.application"
    before { Dummy.all.clear }

    describe "with a single disabled override defined" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", remove: "p", text: "<h1>Argh!</h1>", disabled: true) }
      let(:source) { "<p>test</p><%= raw(text) %>" }


      it "should return unmodified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq("<p>test</p><%= raw(text) %>")
      end
    end

    describe "with a single :copy override defined" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", insert_after: "p", copy: "h1") }
      let(:source) { "<h1>World</h1><p>Hello</p>" }


      it "should return modified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq("<h1>World</h1><p>Hello</p><h1>World</h1>")
      end
    end

    describe "with a single :copy using :start and :end" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", insert_before: "h1",
                                    copy: {start: "erb:contains('if true')", end: "erb:contains('end')"}) }
      let(:source) { "<h1>World</h1><% if true %><p>True that!</p><% end %><p>Hello</p>" }


      it "should return modified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq("<% if true %><p>True that!</p><% end %><h1>World</h1><% if true %><p>True that!</p><% end %><p>Hello</p>")
      end
    end

    describe "with a single :cut override defined" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", insert_after: "p", cut: "h1") }
      let(:source) { "<h1>World</h1><p>Hello</p>" }


      it "should return modified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq("<p>Hello</p><h1>World</h1>")
      end
    end

    describe "with a single :cut using :start and :end" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", replace: "h1",
                                    cut: {start: "erb:contains('if true')", end: "erb:contains('end')"}) }
      let(:source) { "<h1>World</h1><% if true %><p>True that!</p><% end %><p>Hello</p>" }


      it "should return modified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq("<% if true %><p>True that!</p><% end %><p>Hello</p>")
      end
    end

    describe "with a :cut source and :closing_selector" do
      before { Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", replace: "h1", closing_selector: "h2", cut: "p") }

      it "should insert the cut element" do
        expect(Dummy.apply("<p>Hello</p><h1>World</h1><h2>End</h2>", {virtual_path: "posts/index"})).to eq("<p>Hello</p>")
      end
    end

    describe "with a source that matches nothing" do
      let(:source) { "<h1>World</h1>" }

      def expect_failure(source_options)
        override = Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", insert_after: "h1", **source_options)
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq(source)
        expect(override.failure).to be_present
        expect(Rails.logger).to have_received(:error).with(/failed to match :#{source_options.keys.first} selector/)
      end

      it "should report a failed :copy" do
        expect_failure(copy: "p")
      end

      it "should report a failed :copy using :start and :end" do
        expect_failure(copy: {start: "p", end: "div"})
      end

      it "should report a failed :cut using :start and :end" do
        expect_failure(cut: {start: "p", end: "div"})
      end

      it "should keep the element that a failed :cut would replace" do
        override = Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", replace: "h1", cut: "p")
        expect(Dummy.apply(source, {virtual_path: "posts/index"})).to eq(source)
        expect(override.failure).to be_present
      end
    end

    describe "with a :closing_selector" do
      def remove_range(source, selector)
        Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", remove: selector, closing_selector: "h2")
        Dummy.apply(source, {virtual_path: "posts/index"}).delete("\n")
      end

      it "should match when the selector names the parent of the element" do
        expect(remove_range("<div class='post'><h1>World</h1><h2>End</h2><p>Hello</p></div>", ".post h1")).to eq('<div class="post"><p>Hello</p></div>')
      end

      it "should end at a sibling, not at an earlier nested element" do
        expect(remove_range("<div><h1>World</h1><ul><li><h1>Inner</h1><h2>Inner</h2></li></ul><h2>End</h2><p>Hello</p></div>", "h1")).to eq("<div><p>Hello</p></div>")
      end
    end

    describe "with a source registered by the application" do
      let(:shout) do
        Class.new(Deface::Sources::Source) do
          def self.to_sym = :shout
          def self.execute(override) = override.args[:shout].upcase
        end
      end

      before { Rails.application.config.deface.register_source(shout) }

      it "should use it" do
        Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", replace: "h1", shout: "hello")
        expect(Dummy.apply("<h1>World</h1>", {virtual_path: "posts/index"})).to eq("HELLO")
      end

      it "should replace the source of a redefined override" do
        Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", replace: "h1", text: "old")
        Deface::Override.new(virtual_path: "posts/index", name: "Posts#index", shout: "new")
        expect(Dummy.apply("<h1>World</h1>", {virtual_path: "posts/index"})).to eq("NEW")
      end
    end

    describe "with mulitple sequenced overrides defined" do
      before do
        Deface::Override.new(virtual_path: "posts/index", name: "third", insert_after: "li:contains('second')", text: "<li>third</li>", sequence: {after: "second"})
        Deface::Override.new(virtual_path: "posts/index", name: "second", insert_after: "li", text: "<li>second</li>", sequence: {after: "first"})
        Deface::Override.new(virtual_path: "posts/index", name: "first", replace: "li", text: "<li>first</li>")
      end

      let(:source) { "<ul><li>replaced</li></ul>" }

      it "should return modified source" do
        expect(Dummy.apply(source, {virtual_path: "posts/index"}).delete("\n")).to eq("<ul><li>first</li><li>second</li><li>third</li></ul>")
      end
    end

    describe "with incompatible actions and :closing_selector" do
      let(:source) { "<ul><li>first</li><li>second</li><li>third</li></ul>" }

      it "should return modified source" do
        [:insert_before, :insert_after, :insert_top, :insert_bottom, :set_attributes, :remove_from_attributes, :add_to_attributes].each do |action|
          Deface::Override.all.clear
          Deface::Override.new(:virtual_path => "posts/index", :name => "first", action => "li", :closing_selector => "p", :text => "<li>first</li>")

          expect { Dummy.apply(source, {virtual_path: "posts/index"}) }.to raise_error(Deface::NotSupportedError)
        end
      end
    end

  end
end
