# Changelog

Releases up to 1.9.0 are described on the [upstream releases page](https://github.com/spree/deface/releases).

## 2.0.0 (unreleased)

### Breaking changes

- Ruby 3.3 and Rails 8.0 are the oldest supported versions. They were Ruby 2.5 and Rails 5.2.
- Haml 7 is required when the application uses Haml. With an older version and Deface enabled, the application raises a `Gem::LoadError` when it boots.
- `Deface.before_rails_6?` is removed.
- `Deface::HamlConverter#render` is removed. Use `#result`, which returns ERB.
- `Deface::HamlConverter.new` and `Deface::SlimConverter.new` take only the template. The `options` argument is removed.
- In Haml, `!=` is converted to `<%== %>` and renders unescaped, as it does without Deface. It used to be escaped.
- In Haml, a boolean attribute such as `disabled`, or a `data-` or `aria-` attribute given as its own key, is left out when its value is `false` or `nil`. When the value is Ruby code, the attribute no longer exists while overrides are applied, so a selector such as `[data-erb-disabled]` doesn't match it.
- In Haml, a class or id that combines shorthand with a Ruby value, such as `.product{class: name}` or `#main{id: name}`, becomes one attribute that contains ERB. The selectors `.product` and `#main` no longer match it. Use `[data-erb-class*='product']` and `[data-erb-id*='main']`.
- In Haml, the ERB of an attribute with a Ruby value is different: `alt: name` is converted to `alt='<%= "#{name}" %>'`, and `class: name` to a `<%== %>` that calls `Haml::AttributeBuilder`. A selector that matches the whole value, such as `[data-erb-alt='<%= name %>']`, needs `*=` and only the Ruby code: `[data-erb-alt*='name']`.
- In Slim, output is converted to `<%== %>`. A selector that matches the text of an `erb` element from the start needs a leading `=`.
- The converted name of an attribute with punctuation and an ERB value is its full name. `xlink:href` becomes `data-erb-xlink:href`, where it used to become `data-erb-href`. An attribute that Nokogiri can't parse, such as `@click`, becomes a numbered attribute, with or without a value, so `data-erb-0` in the same tag can become `data-erb-1`. The same applies to an attribute with a colon in its name when the tag also contains a `<% %>` tag outside the attribute values, so `set_attributes` and the other `attributes` actions don't find it there.
- The ERB that Haml and Slim views are converted to is different, so an `:original` digest, or an `:original` string that contains ERB, can stop matching. Deface then logs that the original source has changed. Check the override, then update `:original`.
- `deface:precompile` exits with an error when a view can't be compiled, after compiling the others. It used to print a message and succeed. `Deface::Precompiler.precompile` raises a `Deface::PrecompileError`. Delete overrides of views that no longer exist before you deploy.
- An override whose `:cut` or `:copy` source matches nothing is skipped, and the view keeps its content. With `:cut`, `:replace` and `:replace_contents` used to remove the target anyway. This also applies to each further element the override matches after `:cut` has moved the only source.

### Fixed

- Haml attributes given as a splat, a method call, an array of classes or ids, an object reference or a nested `data` hash with Ruby values are kept. They used to be dropped, or to raise a `NameError`.
- An application or engine with a `.rb` override boots with eager loading, as in production. It used to raise a `Zeitwerk::NameError`. The `Rails.autoloaders.main.ignore` line that worked around it is no longer needed.
- `config.deface` can be set in `config/application.rb`, and `config.deface.namespaced` is kept when it is set there or in `config/environments/*.rb`. `deface:precompile` keeps it too.
- Haml classes and ids that combine shorthand and Ruby values are merged into one attribute.
- Haml attribute values are always escaped, including `html_safe` strings, as they are without Deface.
- A Ruby comment at the end of a Haml script line no longer breaks the converted view.
- Slim attributes with Ruby values work on elements with a one-letter name, such as `a` and `p`.
- Haml text with interpolation escapes only the interpolated values.
- Escaped Slim output is escaped once, and `==` renders unescaped.
- `deface:precompile` and the other rake tasks no longer convert Haml and Slim templates twice.
- `.deface` files with an ERB comment, and the digest of a view's overrides, work when Ruby runs with `--enable-frozen-string-literal`. They used to raise a `FrozenError`.
- `deface:precompile` compiles Haml and Slim views when Deface is disabled. It used to skip them. The other rake tasks work too, instead of raising a `NoMethodError` or finding nothing.
- `deface:precompile` keeps the strict locals of Haml and Slim views.
- An ERB tag in an attribute is kept when an earlier attribute contains `>`, as in `data-action="click->menu#open" data-id="<%= id %>"`. The page used to contain `<erb loud>`.
- Attributes with several ERB tags that contain double quotes, attributes such as `xlink:href`, `x-on:click` and `:class` with ERB values, and unquoted values that are only partly ERB, such as `href=<%= url %>?a=b`, are no longer broken. An attribute with a colon in its name and a value stays inside the `<% if %>` around it.
- Attributes such as `@click` are kept, including those without a value, such as `@click.prevent`. Nokogiri used to drop them.
- Entities in the Ruby code of an attribute, and quotes around ERB in an attribute, stay escaped.
- `:closing_selector` works when the selector names a parent of the element, as in `.post h1`, and with a `:cut` source, which used to insert nothing. It ends the range at a sibling only.
- `:surround_contents` with nothing between the element and the `:closing_selector` no longer duplicates the closing element.
- `:copy` and `:cut` report a failed override and log an error when they match nothing. `:copy`, and `:cut` with a range, used to raise an error.
- Sources added with `register_source` can be used in overrides.
- `.deface` files in Haml and Slim keep slashes in selectors and at the end of a markup line. They can start with an empty line, which used to hang the application, indent the comment with tabs, and end without a newline.
- A Haml or Slim view that is already compiled renders correctly after its overrides change.
- An override of a view whose path resembles a view helper, such as `form/with`, no longer raises a `NameError`.
- The rake tasks, and the `:partial` and `:template` sources, find views that are directly in `app/views`.
- `annotate_rendered_view_with_filenames` adds the `BEGIN` comment to ERB views. Deface used to remove it.
- Deface no longer requires `cgi`, which prints a warning on Ruby 4.

### Changed

- The gem's homepage and source code links point to the FrameworkComputer fork.
- Slim 5 is the version Deface is tested against.
