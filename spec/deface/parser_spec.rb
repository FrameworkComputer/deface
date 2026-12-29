# encoding: UTF-8
# frozen_string_literal: true

require 'spec_helper'

module Deface
  describe Parser do
    describe "#apply_encoding!" do
      it "respects a valid encoding tag" do
        source = +%q{<%# encoding: ISO-8859-1 %>Can you say ümlaut?}
        source = Deface::Parser.apply_encoding!(source)
        expect(source.encoding.name).to eq('ISO-8859-1')
      end

      it "forces the default encoding if the encoding tag is missing" do
        source = +%q{Can you say ümlaut?}
        source.force_encoding('ISO-8859-1')

        source = Deface::Parser.apply_encoding!(source)

        expect(Encoding.default_external.name).to eq('UTF-8')
        expect(source.encoding).to eq(Encoding.default_external)
      end

      it "raises an error if the source is not valid in the specified encoding" do
        source = +%q{<%# encoding: US-ASCII %>Can you say ümlaut?}
        expect { Deface::Parser.apply_encoding!(source) }.to raise_error(ActionView::WrongEncodingError)
      end
    end

    describe "#convert" do
      it "should parse html fragment" do
        expect(Deface::Parser.convert("<h1>Hello</h1>")).to be_an_instance_of(Nokogiri::HTML::DocumentFragment)
        expect(Deface::Parser.convert("<h1>Hello</h1>").to_s).to eq("<h1>Hello</h1>")
        expect(Deface::Parser.convert("<title>Hello</title>")).to be_an_instance_of(Nokogiri::HTML::DocumentFragment)
        expect(Deface::Parser.convert("<title>Hello</title>").to_s).to eq("<title>Hello</title>")
        expect(Deface::Parser.convert("<title>Hello Frozen</title>".freeze).to_s).to eq("<title>Hello Frozen</title>")
      end

      it "should parse html document" do
        parsed = Deface::Parser.convert("<html><head><title>Hello</title></head><body>test</body>")
        expect(parsed).to be_an_instance_of(Nokogiri::HTML::Document)
        parsed = parsed.to_s.split("\n")

        unless RUBY_PLATFORM == 'java'
          parsed = parsed[1..-1] #ignore doctype added by nokogiri
        end

        #accounting for qwerks in Nokogir between ruby versions / platforms
        if RUBY_PLATFORM == 'java'
          expect(parsed).to eq(["<html><head><title>Hello</title></head><body>test</body></html>"])
        else
          expect(parsed).to eq("<html>\n<head>\n<meta http-equiv=\"Content-Type\" content=\"text/html; charset=UTF-8\">\n<title>Hello</title>\n</head>\n<body>test</body>\n</html>".split("\n"))
        end

        parsed = Deface::Parser.convert("<html><title>test</title></html>")
        expect(parsed).to be_an_instance_of(Nokogiri::HTML::Document)
        parsed = parsed.to_s.split("\n")

        unless RUBY_PLATFORM == 'java'
          parsed = parsed[1..-1] #ignore doctype added by nokogiri
        end

        #accounting for qwerks in Nokogir between ruby versions / platforms
        if RUBY_PLATFORM == 'java'
          expect(parsed).to eq(["<html><head><title>test</title></head></html>"])
        else
          expect(parsed).to eq("<html><head>\n<meta http-equiv=\"Content-Type\" content=\"text/html; charset=UTF-8\">\n<title>test</title>\n</head></html>".split("\n"))
        end

        parsed = Deface::Parser.convert("<html><p>test</p></html>")
        expect(parsed).to be_an_instance_of(Nokogiri::HTML::Document)
        parsed = parsed.to_s.split("\n")

        if RUBY_PLATFORM == 'java'
          expect(parsed).to eq ["<html><head></head><body><p>test</p></body></html>"]
        else
          parsed = parsed[1..-1]
          expect(parsed).to eq ["<html><body><p>test</p></body></html>"]
        end
      end

      # Regression test for #84, #100
      it "should parse html document with erb in the head" do
        parsed = Deface::Parser.convert("<html><head><%= method_name %></head><body></body></html>")
        expect(parsed).to be_an_instance_of(Nokogiri::HTML::Document)
        parsed = parsed.to_s.split("\n")

        if RUBY_PLATFORM == 'java'
          expect(parsed).to eq(["<html><head><erb loud=\"\"> method_name </erb></head><body></body></html>"])
        else
          parsed = parsed[1..-1]
          expect(parsed).to eq("<html>\n<head>\n<meta http-equiv=\"Content-Type\" content=\"text/html; charset=UTF-8\">\n<erb loud> method_name </erb>\n</head>\n<body></body>\n</html>".split("\n"))
        end
      end

      it "should parse body tag" do
        tag = Deface::Parser.convert("<body id=\"body\" <%= something %>>test</body>")
        expect(tag).to be_an_instance_of(Nokogiri::XML::Element)
        expect(tag.text).to eq 'test'
        expect(tag.attributes['id'].value).to eq 'body'
        expect(tag.attributes['data-erb-0'].value).to eq '<%= something %>'
      end

      it "should convert <% ... %>" do
        tag = Deface::Parser.convert("<% method_name %>")
        tag = tag.css('erb').first
        expect(tag.attributes['silent'].value).to eq ''
      end

      it "should convert <%= ... %>" do
        tag = Deface::Parser.convert("<%= method_name %>")
        tag = tag.css('erb').first
        expect(tag.attributes['loud'].value).to eq ''
      end

      it "should convert first <% ... %> inside html tag" do
        expect(Deface::Parser.convert("<p <% method_name %>></p>").to_s).to eq("<p data-erb-0=\"&lt;% method_name %&gt;\"></p>")
      end

      it "should convert <% ... %> right after a one-letter tag name" do
        expect(Deface::Parser.convert("<p<% method_name %>></p>").to_s).to eq("<p data-erb-0=\"&lt;% method_name %&gt;\"></p>")
      end

      it "should convert second <% ... %> inside html tag" do
        expect(Deface::Parser.convert("<p <% method_name %> <% x = y %>></p>").to_s).to eq("<p data-erb-0=\"&lt;% method_name %&gt;\" data-erb-1=\"&lt;% x = y %&gt;\"></p>")
      end

      it "should convert <% ... %> inside double quoted attr value" do
        expect(Deface::Parser.convert("<p id=\"<% method_name %>\"></p>").to_s).to eq("<p data-erb-id=\"&lt;% method_name %&gt;\"></p>")
      end

      if RUBY_PLATFORM == 'java'
        it "should convert <% ... %> contains double quoted  value" do
          expect(Deface::Parser.convert("<p <% method_name \"test\" %>></p>").to_s).to eq("<p data-erb-0=\"&lt;% method_name %22test%22 %&gt;\"></p>")
        end
      end

      it "should convert <% ... %> inside single quoted attr value" do
        expect(Deface::Parser.convert("<p id='<% method_name %>'></p>").to_s).to eq("<p data-erb-id=\"&lt;% method_name %&gt;\"></p>")
      end

      it "should convert <% ... %> inside non-quoted attr value" do
        tag = Deface::Parser.convert("<p id=<% method_name %>></p>")
        tag = tag.css('p').first
        expect(tag.attributes['data-erb-id'].value).to eq '<% method_name %>'

        tag = Deface::Parser.convert("<p id=<% method_name %> alt=\"test\"></p>")
        tag = tag.css('p').first
        expect(tag.attributes['data-erb-id'].value).to eq '<% method_name %>'
        expect(tag.attributes['alt'].value).to eq 'test'
      end

      it "should convert multiple <% ... %> inside html tag" do
        tag = Deface::Parser.convert(
          %{<p <%= method_name %> alt="<% x = 'y' + \n} +
          %q{                               \"2\" %>" } +
          %{title='<% method_name %>' <%= other_method %></p>}
        )

        tag = tag.css('p').first
        expect(tag.attributes['data-erb-0'].value).to eq("<%= method_name %>")
        expect(tag.attributes['data-erb-1'].value).to eq("<%= other_method %>")
        expect(tag.attributes['data-erb-alt'].value).to eq("<% x = 'y' + \n                               \\\"2\\\" %>")
        expect(tag.attributes['data-erb-title'].value).to eq("<% method_name %>")
      end

      it "should convert <%= ... %> including href attribute" do
        tag = Deface::Parser.convert(%(<a href="<%= x 'y' + "z" %>">A Link</a>))
        tag = tag.css('a').first
        expect(tag.attributes['data-erb-href'].value).to eq "<%= x 'y' + \"z\" %>"
        expect(tag.text).to eq 'A Link'
      end

      it "should convert <%= ... %> after an attribute that contains >" do
        tag = Deface::Parser.convert('<div data-action="click->menu#open" data-id="<%= id %>"></div>').css('div').first
        expect(tag['data-action']).to eq 'click->menu#open'
        expect(tag['data-erb-data-id']).to eq '<%= id %>'
      end

      it "should convert several <%= ... %> with double quotes inside one attribute" do
        tag = Deface::Parser.convert('<div class="<%= a("b") %> <%= c("d") %>">text</div>').css('div').first
        expect(tag['data-erb-class']).to eq '<%= a("b") %> <%= c("d") %>'
        expect(tag.text).to eq 'text'
      end

      it "should convert <%= ... %> inside attributes with punctuation in their name" do
        tag = Deface::Parser.convert('<a xlink:href="<%= a %>" x-on:click.prevent="<%= b %>"></a>').css('a').first
        expect(tag.attributes.transform_values(&:value)).to eq(
          'data-erb-xlink:href' => '<%= a %>', 'data-erb-x-on:click.prevent' => '<%= b %>'
        )
      end

      it "should keep attributes whose name Nokogiri can't parse" do
        source = '<a @click="open = true" @focus="<%= a %>">text</a>'
        expect(Deface::Parser.convert(source).css('a').first['data-erb-0']).to eq '@click="open = true"'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should keep attributes without a value whose name Nokogiri can't parse" do
        source = '<a @click.prevent @focus="a" disabled>text</a>'
        expect(Deface::Parser.convert(source).css('a').first['data-erb-0']).to eq '@click.prevent'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should keep an attribute with a colon and no value inside its condition" do
        source = '<a <% if a %> x-on:click.prevent <% end %> id="b">text</a>'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should keep the name of a tag with a colon and a condition" do
        source = '<svg:rect <% if a %> b <% end %>>text</svg:rect>'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should leave html inside ruby code alone" do
        source = %q(<%= raw "<a @click='b'>" %>)
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should convert a non-quoted attr value that is only partly <%= ... %>" do
        tag = Deface::Parser.convert('<p id=item-<%= id %>-row></p>').css('p').first
        expect(tag['data-erb-id']).to eq 'item-<%= id %>-row'
      end

      it "should convert a non-quoted attr value that has = after <%= ... %>" do
        source = '<a href=<%= url %>?a=b id=link></a>'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq '<a href="<%= url %>?a=b" id="link"></a>'
      end

      it "should leave the contents of scripts, styles and comments alone" do
        source = <<~HTML.chomp
          <script id="<%= id %>">if (window.innerWidth<768) { fetch("/search?q=1&page=<%= page("a") %>"); }</script>
          <style>a<b @x="1" {}</style>
          <!----><!-- a<b @x="1" <%= "-->" %> @y="2" --><p class="<%= name %>">text</p>
        HTML
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should leave a script alone after a closing tag whose name starts with script" do
        source = %q(<script>var a = "</scripture><a title='<%= label %>'>";</script>)
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to include "<a title='<%= label %>'>"
      end

      it "should convert <%= ... %> after a script that contains < and a quote" do
        source = "<script>if (a<b) { f(); } // don't</script><h1><%= title %></h1><p>it's</p>"
        expect(Deface::Parser.convert(source).css('h1 erb[loud]').text).to eq ' title '
      end

      it "should convert <%= ... %> after a tag with a stray quote" do
        source = '<div class="a""><h1><%= title %></h1></div><p title="b"></p>'
        expect(Deface::Parser.convert(source).css('h1 erb[loud]').text).to eq ' title '
      end

      it "should keep attributes with a colon in their name inside their condition" do
        source = '<a <% if a %> x-on:click="<%= b %>" <% else %> :class="c" <% end %> id="d">text</a>'
        expect(Deface::Parser.undo_erb_markup!(Deface::Parser.convert(source).to_s)).to eq source
      end

      it "should keep the name of static attributes with a colon in tags without a condition" do
        tag = Deface::Parser.convert('<use <%= options %> xlink:href="#icon"></use>').css('use').first
        expect(tag['xlink:href']).to eq '#icon'
      end

      it "should convert a tag with a very long name in it" do
        timeout, Regexp.timeout = Regexp.timeout, 1
        tag = Deface::Parser.convert("<p #{'x' * 50_000} id=\"<%= id %>\"></p>").css('p').first
        expect(tag['data-erb-id']).to eq '<%= id %>'
      ensure
        Regexp.timeout = timeout
      end

      it "should convert a source with many unclosed erb tags" do
        timeout, Regexp.timeout = Regexp.timeout, 1
        expect(Deface::Parser.erb_markup!("<% " * 50_000)).to eq("<erb silent> " * 50_000)
      ensure
        Regexp.timeout = timeout
      end

      it "should escape contents erb tags" do
        tag = Deface::Parser.convert("<% method_name :key => 'value' %>")
        tag = tag.css('erb').first
        expect(tag.attributes.key?('silent')).to be_truthy
        expect(tag.text).to eq " method_name :key => 'value' "
      end

      it "should handle round brackets in erb tags" do
        # commented out line below will fail as : adjacent to ( causes Nokogiri parser issue on jruby
        tag = Deface::Parser.convert("<% method_name(:key => 'value') %>")
        tag = tag.css('erb').first
        expect(tag.attributes.key?('silent')).to be_truthy
        expect(tag.text).to eq " method_name(:key => 'value') "

        tag = Deface::Parser.convert("<% method_name( :key => 'value' ) %>")
        tag = tag.css('erb').first
        expect(tag.attributes.key?('silent')).to be_truthy
        expect(tag.text).to eq " method_name( :key => 'value' ) "
      end
    end

    describe "#undo_erb_markup" do
      it "should revert <erb silent>" do
        expect(Deface::Parser.undo_erb_markup!(+"<erb silent> method_name </erb>")).to eq("<% method_name %>")
      end

      it "should revert <erb loud>" do
        expect(Deface::Parser.undo_erb_markup!(+"<erb loud> method_name </erb>")).to eq("<%= method_name %>")
      end

      it "should revert data-erb-x attrs inside html tag" do
        expect(Deface::Parser.undo_erb_markup!(+"<p data-erb-0=\"&lt;% method_name %&gt;\" data-erb-1=\"&lt;% x = y %&gt;\"></p>")).to eq("<p <% method_name %> <% x = y %>></p>")
      end

      it "should revert data-erb-id attr inside html tag" do
        expect(Deface::Parser.undo_erb_markup!(+"<p data-erb-id=\"&lt;% method_name &gt; 1 %&gt;\"></p>")).to eq("<p id=\"<% method_name > 1 %>\"></p>")
      end

      it "should revert data-erb-href attr inside html tag" do
        expect(Deface::Parser.undo_erb_markup!(+"<a data-erb-href=\"&lt;%= x 'y' + &quot;z&quot; %&gt;\">A Link</a>")).to eq(%(<a href="<%= x 'y' + \"z\" %>">A Link</a>))
      end

      if RUBY_PLATFORM == 'java'
        it "should revert data-erb-x containing double quoted value" do
          expect(Deface::Parser.undo_erb_markup!(+"<p data-erb-0=\"&lt;% method_name %22test%22 %&gt;\"></p>")).to eq(%(<p <% method_name \"test\" %>></p>))
        end
      end

      it "should revert data-erb attrs with punctuation in their name" do
        expect(Deface::Parser.undo_erb_markup!(+'<a data-erb-x-on:click="&lt;%= a %&gt;" data-erb-xlink:href="b"></a>')).to eq('<a x-on:click="<%= a %>" xlink:href="b"></a>')
      end

      it "should keep entities that are part of the ruby code in an attr" do
        expect(Deface::Parser.undo_erb_markup!(+'<p data-erb-title="&lt;%= &quot;&amp;amp;&quot; %&gt;"></p>')).to eq('<p title="<%= "&amp;" %>"></p>')
      end

      it "should keep quotes around the ruby code in an attr escaped" do
        expect(Deface::Parser.undo_erb_markup!(+%q(<p data-erb-data-x="{&quot;a&quot;: &quot;&lt;%= t('x') %&gt;&quot;}"></p>))).to eq(%q(<p data-x="{&quot;a&quot;: &quot;<%= t('x') %>&quot;}"></p>))
      end

      it "should unescape contents of erb tags" do
        expect(Deface::Parser.undo_erb_markup!(+"<% method(:key =&gt; 'value' %>")).to eq("<% method(:key => 'value' %>")
        expect(Deface::Parser.undo_erb_markup!(+"<% method(:key =&gt; 'value'\n %>")).to eq("<% method(:key => 'value'\n %>")
      end

    end

  end

end
