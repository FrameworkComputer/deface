# frozen_string_literal: true

require 'spec_helper'

module Deface
  describe HamlConverter do
    include_context "mock Rails.application"

    def haml_to_erb(src)
      haml_engine = Deface::HamlConverter.new(src)
      haml_engine.result.delete("\n")
    end

    def render(src, locals)
      ActionView::Base.with_empty_template_cache.empty.render(inline: Deface::HamlConverter.new(src).result, locals: locals).delete("\n")
    end

    describe "convert haml to erb" do
      it "should hanlde simple tags" do
        expect(haml_to_erb("%%strong.code#message Hello, World!")).to eq("<strong class='code' id='message'>Hello, World!</strong>")
      end

      it "should handle complex tags" do
        expect(haml_to_erb(%q{#content
  .left.column
    %h2 Welcome to our site!
    %p= print_information
  .right.column
    = render :partial => "sidebar"})).to eq("<div id='content'><div class='left column'><h2>Welcome to our site!</h2><p><%= print_information %></p></div><div class='right column'><%= render :partial => \"sidebar\" %></div></div>")
      end

      it "should handle simple haml attributes" do
        expect(haml_to_erb("%meta{:charset => 'utf-8'}")).to eq("<meta charset='utf-8'>")
        expect(haml_to_erb("%p(alt='hello world')Hello World!")).to eq("<p alt='hello world'>Hello World!</p>")
      end

      it "should handle recursive attributes" do
        expect(haml_to_erb("%div{:data => {:foo => 'bar'}}")).to eq("<div data-foo='bar'></div>")
        expect(haml_to_erb("%div{:data => {:foo => { :bar => 'baz' }, :qux => 'corge'}}")).to eq("<div data-foo-bar='baz' data-qux='corge'></div>")

        expect(haml_to_erb("%div{data: {foo: 'bar'}}")).to eq("<div data-foo='bar'></div>")
        expect(haml_to_erb("%div{data: {foo: { bar: 'baz' }, qux: 'corge'}}")).to eq("<div data-foo-bar='baz' data-qux='corge'></div>")
      end

      it "should handle haml attributes with commas" do
        expect(haml_to_erb("%meta{'http-equiv' => 'X-UA-Compatible', :content => 'IE=edge,chrome=1'}")).to eq("<meta content='IE=edge,chrome=1' http-equiv='X-UA-Compatible'>")
        expect(haml_to_erb("%meta(http-equiv='X-UA-Compatible' content='IE=edge,chrome=1')")).to eq("<meta content='IE=edge,chrome=1' http-equiv='X-UA-Compatible'>")
        expect(haml_to_erb('%meta{:name => "author", :content => "Example, Inc."}')).to eq("<meta content='Example, Inc.' name='author'>")
        expect(haml_to_erb('%meta(name="author" content="Example, Inc.")')).to eq("<meta content='Example, Inc.' name='author'>")

        expect(haml_to_erb('%meta{name: "author", content: "Example, Inc."}')).to eq("<meta content='Example, Inc.' name='author'>")
      end

      it "should handle haml attributes with evaluated values" do
        expect(haml_to_erb("%p{ :alt => hello_world}Hello World!")).to eq("<p alt='<%= \"\#{hello_world}\" %>'>Hello World!</p>")

        expect(haml_to_erb("%p{ alt: @hello_world}Hello World!")).to eq("<p alt='<%= \"\#{@hello_world}\" %>'>Hello World!</p>")

        expect(haml_to_erb("%p(alt=hello_world)Hello World!")).to eq("<p alt='<%= \"\#{hello_world}\" %>'>Hello World!</p>")
        expect(haml_to_erb("%p(alt=@hello_world)Hello World!")).to eq("<p alt='<%= \"\#{@hello_world}\" %>'>Hello World!</p>")
      end

      it "should keep attributes from splatted hashes and method calls" do
        expect(haml_to_erb("%p{**attrs}")).to eq("<p <%== ::Haml::AttributeBuilder.build(true, \"'\".freeze, :html, nil, **attrs) %>></p>")
      end

      it "should keep dynamic values nested in data attributes" do
        expect(haml_to_erb("%p{data: {foo: @bar}}")).to eq("<p <%== ::Haml::AttributeBuilder.build_data(true, \"'\".freeze, :html, {foo: @bar}) %>></p>")
      end

      it "should merge shorthand classes with evaluated classes" do
        expect(haml_to_erb(".a{class: foo}")).to eq("<div class='<%== ::Haml::AttributeBuilder.build_class(true, \"a\".freeze, foo) %>'></div>")
      end

      it "should match merged classes and ids with data-erb selectors" do
        product = Deface::Parser.convert(haml_to_erb(".product{class: foo}"))
        expect(product.css("[data-erb-class*='product']").size).to eq(1)
        expect(product.css(".product").size).to eq(0)

        main = Deface::Parser.convert(haml_to_erb("#main{id: foo}"))
        expect(main.css("[data-erb-id*='main']").size).to eq(1)
        expect(main.css("#main").size).to eq(0)
      end

      it "should join classes and ids given as an array" do
        expect(render("%p{class: classes}", classes: %w[a b])).to eq("<p class='a b'></p>")
        expect(render("%p{class: %w[a b]}", {})).to eq("<p class='a b'></p>")
        expect(render("%p{id: ids}", ids: %w[a b])).to eq("<p id='a_b'></p>")
      end

      it "should escape html safe attribute values" do
        expect(render("%p{alt: safe}", safe: "<b>o'k</b>".html_safe)).to eq("<p alt='&lt;b&gt;o&#39;k&lt;/b&gt;'></p>")
      end

      it "should ignore trailing ruby comments" do
        expect(render("= foo # note", foo: "bar")).to eq("bar")
        expect(render("%p= foo # note", foo: "bar")).to eq("<p>bar</p>")
        expect(render("- foo = 'bar' # note\n= foo", {})).to eq("bar")
        expect(render("= content_tag :div do # note\n  %p hello", {})).to eq("<div><p>hello</p></div>")
        expect(render('= "a # b"', {})).to eq("a # b")
      end

      it "should render the matching branch of an if with elsif and else" do
        source = <<~HAML
          - [1, 2, 3].each do |number|
            - if number == 1
              %p one
            - elsif number == 2
              %p two
            - else
              %p other
        HAML
        expect(render(source, {})).to eq("<p>one</p><p>two</p><p>other</p>")
      end

      it "should render the matching branch of a case with a nested if" do
        source = <<~HAML
          - [[1, true], [2, true], [2, false], [3, true]].each do |number, bold|
            - case number
            - when 1
              %p one
            - when 2
              - if bold
                %b two
              - else
                %i two
            - else
              %p other
        HAML
        expect(render(source, {})).to eq("<p>one</p><b>two</b><i>two</i><p>other</p>")
      end

      it "should raise an error for an unknown filter" do
        expect { haml_to_erb(":unknown\n  text") }.to raise_error(Haml::FilterNotFound)
      end

      it "should escape interpolated values but not the surrounding markup" do
        expect(haml_to_erb("%p <b>\#{name}</b>")).to eq("<p><b><%= name %></b></p>")
      end

      it "should handle unescaped erb loud" do
        expect(haml_to_erb("!= some_html")).to eq("<%== some_html %>")
      end

      it "should handle erb loud" do
        expect(haml_to_erb("%h3.title= entry.title")).to eq("<h3 class='title'><%= entry.title %></h3>")
      end

      it "should handle single erb silent" do
        expect(haml_to_erb("- some_method")).to eq("<% some_method %>")
      end

      it "should handle implicitly closed erb loud" do
        expect(haml_to_erb("= if @this == 'this'
  %p hello
")).to eq("<%= if @this == 'this' %><p>hello</p><% end %>")
      end

      it "should handle implicitly closed erb silent" do
        expect(haml_to_erb("- if foo?
  %p hello
")).to eq("<% if foo? %><p>hello</p><% end %>")
      end

      it "should handle blocks passed to erb loud" do
        expect(haml_to_erb("= form_for Post.new do |f|
  %p
    = f.text_field :name")).to eq("<%= form_for Post.new do |f| %><p><%= f.text_field :name %></p><% end %>")

      end


       it "should handle blocks passed to erb silent" do
        expect(haml_to_erb("- @posts.each do |post|
  %p
    = post.name")).to eq("<% @posts.each do |post| %><p><%= post.name %></p><% end %>")

      end
    end
  end
end
