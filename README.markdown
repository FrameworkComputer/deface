# Deface

[![CI](https://github.com/FrameworkComputer/deface/actions/workflows/main.yml/badge.svg)](https://github.com/FrameworkComputer/deface/actions/workflows/main.yml)

Deface customizes the ERB, Haml and Slim views of a Rails application without editing the view files. It is for applications that render views they don't own, such as the ones an engine like Spree ships.

You write an override: a CSS selector that finds an element or an ERB tag in a view, and an action to take on it, such as inserting markup after it or removing it. Deface applies the override when Rails compiles the view.

- [Installation](#installation)
- [Quick start](#quick-start)
- [Usage](#usage): [`.deface` files](#using-the-deface-dsl-deface-files) or [`Deface::Override`](#using-defaceoverride)
- [Rake tasks](#rake-tasks)
- [Production & precompiling](#production--precompiling)
- [Implementation](#implementation): what selectors match against
- [Caveats](#caveats)
- [Upgrading](#upgrading)

## Requirements

- Ruby 3.3 or newer
- Rails 8.0 or newer
- Haml 7, only for applications that use Haml
- Slim, only for applications that use Slim. The specs run against Slim 5.

## Installation

Version 2.0.0, which this README describes, is not on RubyGems yet. Install it from this repository:

```ruby
# Gemfile
gem "deface", github: "FrameworkComputer/deface"
```

Deface keeps `app/overrides` out of Rails' autoloaders, in the application and in every engine, because override files don't define the constants an autoloader expects.

## Quick start

Say `app/views/posts/_post.html.erb` contains:

```erb
<h1>Hello</h1>
<p>Body</p>
```

Generate an override for it:

```console
$ bin/rails generate deface:override posts/_post add_headline
      create  app/overrides/posts/_post/add_headline.html.erb.deface
```

The generated file is a working example. The comment holds the action and its selector, and the rest is the markup to insert:

```erb
<!-- insert_after 'h1' -->
<h2>These robots are awesome.</h2>
```

Check the result without opening a browser:

```console
$ bin/rails 'deface:get_result[posts/_post]'
---------------- Before ----------------
<h1>Hello</h1>
<p>Body</p>

---------------- Overrides (1)--------
- 'add_headline' will be applied.

---------------- After ----------------
<h1>Hello</h1>
<h2>These robots are awesome.</h2>

<p>Body</p>

---------------- Diff -----------------
Add 'diffy' to your Gemfile to see the diff.
```

For a Haml or Slim override, pass `--template-engine=haml` or `--template-engine=slim` to the generator.

## Usage

There are two ways to write an override:

- [`.deface` files](#using-the-deface-dsl-deface-files), the DSL. It is shorter, and the path of the file says which view it changes.
- [`Deface::Override`](#using-defaceoverride) instances in Ruby files.

Both take the same actions, sources and options. You can mix them, and redefine an override written one way with the other.

Overrides live in `app/overrides`, in the application or in an engine. Deface loads them itself. Don't require them manually, because that can cause problems for precompiling.

## Using the Deface DSL (.deface files)

The path of a `.deface` file matches the path of the view it changes. To override this view:

    app/views/posts/_post.html.erb

add a file in this directory, under any name:

    app/overrides/posts/_post/my_override.html.erb.deface

The file name without its extensions, here `my_override`, becomes the name of the override.

The file starts with a comment that holds the [action](#action) and any [options](#optional), followed by the markup:

```erb
<!-- insert_after 'h1' -->
<h2>These robots are awesome.</h2>
```

In Haml, name the file `my_override.html.haml.deface`:

```haml
/
  insert_after 'h1'
%h2 These robots are awesome.
```

In Slim, name it `my_override.html.slim.deface`:

```slim
/
  insert_after 'h1'
h2 These robots are awesome.
```

The markup can use a different template language from the view.

### Additional options

The comment takes the same options as `Deface::Override`:

```erb
<!-- replace_contents 'h1' closing_selector 'div#intro'
  sequence :before => 'my_other_override'
  disabled -->
<p>This is a complicated example</p>
```

- In an ERB comment, write hashes as `:before => 'name'`, with a single pair. `before: 'name'` and hashes with several pairs raise a `SyntaxError`.
- In a Haml or Slim comment, put each action or option on its own line.

### Disabled / enabled

The DSL has no `:disabled => true`. Write `disabled` or `enabled` instead:

```erb
<!-- disabled -->
```

### DSL usage for overrides that do not include markup

Actions such as `remove`, `set_attributes`, `add_to_attributes` and `remove_from_attributes` need no markup. Leave the template language out of the file name:

    app/overrides/posts/_post/my_override.deface

The file is then plain Ruby, without a comment around it:

```ruby
add_to_attributes 'a#search'
attributes :alt => 'Click here to search'
```

Use this form for the `partial`, `template`, `cut` and `copy` [sources](#source) too:

```ruby
insert_after 'h1'
partial 'shared/comment'
```

## Using Deface::Override

Create one `Deface::Override` for each customization, with one target, one action, at most one source, and any options:

```ruby
# app/overrides/new_post_title.rb
Deface::Override.new(:virtual_path => "posts/_form",
                     :name => "new_post_title",
                     :replace => "h1",
                     :text => "<h1>New Post</h1>")
```

By convention there is one override per file, and the file is named after the override.

### Target

* `:virtual_path` - The template, partial or layout to change, for example `"shared/_person"` or `"admin/posts/new"`. The override applies to every controller action that renders it.

### Action

The value of an action is a CSS selector. The action applies to every element that matches it.

* `:remove` - Removes the matching elements.

* `:replace` - Replaces the matching elements.

* `:replace_contents` - Replaces the contents of the matching elements.

* `:surround` - Surrounds the matching elements. The markup must contain a `<%= render_original %>` placeholder.

* `:surround_contents` - Surrounds the contents of the matching elements. The markup must contain a `<%= render_original %>` placeholder.

* `:insert_after` - Inserts after the matching elements.

* `:insert_before` - Inserts before the matching elements.

* `:insert_top` - Inserts inside the matching elements, as the first child.

* `:insert_bottom` - Inserts inside the matching elements, as the last child.

* `:set_attributes` - Sets attributes on the matching elements, replacing the value of an attribute that is already there. Takes the `:attributes` option.

* `:add_to_attributes` - Appends to the value of attributes on the matching elements, adding an attribute that is not there. Takes the `:attributes` option.

* `:remove_from_attributes` - Removes a value from attributes on the matching elements. Takes the `:attributes` option.

### Source

`:remove` and the three `attributes` actions take no source. Every other action needs one:

* `:text` or `:erb` - String containing HTML or ERB markup. A block passed to `Deface::Override.new` sets `:text`.

* `:haml` - String containing Haml markup.

* `:slim` - String containing Slim markup.

* `:partial` - Path of a partial, written without the underscore: `"shared/comment"` for `shared/_comment.html.erb`.

* `:template` - Path of a template.

* `:cut` - Moves an element, or a range of elements, from elsewhere in the same view. Takes one of:
  * `'selector'` - A CSS selector. The first match is used.
  * `{:start => 'selector_a', :end => 'selector_b'}` - The range from the first selector to the second. The end element must be a sibling of the start element.

* `:copy` - Like `:cut`, but leaves the original in place. When a `:cut` or `:copy` source matches nothing, Deface logs an error and skips the override.

### Optional

* `:name` - Name of the override, unique within its `:virtual_path`. You need it to redefine the override or to refer to it from `:sequence`. The default is the file name and line number of the definition, for example `improved_posts_12`.

* `:disabled` - When `true`, the override is not applied.

* `:original` - The markup you expect the selector to match, either as a string or as its SHA1 digest. Deface logs an error when the view no longer matches it, so you know which overrides to review after upgrading the engine that owns the view. Whitespace is ignored. When you leave `:original` out, Deface logs the digest to use each time it applies the override.

  To compute the digest yourself, for markup without ERB tags: `Digest::SHA1.hexdigest(original_markup_string.gsub(/\s/, ''))`. Markup with ERB tags has a different digest, because Deface computes it on the [converted markup](#implementation). Use the string or the digest from the log.

* `:closing_selector` - A CSS selector for an end element, to act on a range of elements instead of one. The range ends at the first element that matches it among the siblings after the element the action selects. Works with `:remove`, `:replace`, `:replace_contents`, `:surround` and `:surround_contents`. The two `contents` actions keep the start and end elements and act on what is between them.

* `:sequence` - Order in which the overrides of a view are applied, for an override that depends on another. Takes one of:
  * `n` - A positive or negative integer. Lower numbers are applied first. The default is 100.
  * `{:before => "override_name"}` - Applies this override before the named one, which must have the same `:virtual_path`.
  * `{:after => "override_name"}` - Applies this override after the named one.

  Deface stores names in lowercase, with a hyphen in place of any character other than a letter, a digit, `-` or `_`. Refer to an override named `My One` as `my-one`.

* `:attributes` - Hash of attributes for the three `attributes` actions, for example `{:class => "green", :title => "some string"}`.

* `:namespaced` - When `true`, prefixes the name with the engine that defines the override. See [Namespacing](#namespacing).

### Examples

Replace every `h1` in `posts/_form.html.erb`, with the markup in a block:

```ruby
Deface::Override.new(:virtual_path => "posts/_form",
                     :name => "example-1",
                     :replace => "h1") do
  "<h1>New Post</h1>"
end
```

Insert a link before every `p` with the class `comment` in `posts/index.html.erb`:

```ruby
Deface::Override.new(:virtual_path => "posts/index",
                     :name => "example-2",
                     :insert_before => "p.comment",
                     :text => "<%= link_to 'List Comments', comments_url(post) %>")
```

Insert the contents of `shared/_comment.html.erb` after the `div` with the id `comment_21` in `posts/show.html.erb`:

```ruby
Deface::Override.new(:virtual_path => "posts/show",
                     :name => "example-3",
                     :insert_after => "div#comment_21",
                     :partial => "shared/comment")
```

Remove every `<%= %>` tag that contains `helper_method` from `posts/new.html.erb`, and log an error if the removed markup is not exactly `<%= helper_method %>`:

```ruby
Deface::Override.new(:virtual_path => "posts/new",
                     :name => "example-4",
                     :remove => "erb[loud]:contains('helper_method')",
                     :original => "<%= helper_method %>")
```

Wrap the `div` with the id `products` in a Ruby `if`. The original `div` goes where `<%= render_original %>` is:

```ruby
Deface::Override.new(:virtual_path => "posts/new",
                     :name => "example-5",
                     :surround => "div#products",
                     :text => "<% if @product.present? %><%= render_original %><% end %>")
```

Set the `class` and `title` attributes of the `a` with the id `link` in `posts/index.html.erb`:

```ruby
Deface::Override.new(:virtual_path => 'posts/index',
                     :name => 'add_attrs_to_a_link',
                     :set_attributes => 'a#link',
                     :attributes => {:class => 'pretty', :title => 'This is a link'})
```

Remove an entire ERB `if` statement, with everything in it, from `admin/products/index.html.erb`:

```ruby
Deface::Override.new(:virtual_path => 'admin/products/index',
                     :name => "remove_if_statement",
                     :remove => "erb[silent]:contains('if @product.sold?')",
                     :closing_selector => "erb[silent]:contains('end')")
```

### Scope

Names are scoped by `:virtual_path`, so an override name only has to be unique within one view.

### Redefining overrides

To change an existing override, declare a new one with the same `:virtual_path` and `:name`, and only the values you want to change. This disables an override that an engine defines:

```ruby
Deface::Override.new(:virtual_path => 'posts/index',
                     :name => 'add_attrs_to_a_link',
                     :disabled => true)
```

A new action or source replaces the old one.

### Namespacing

<a id="namespacing-1"></a>

Two engines that use the same name for an override of the same view redefine each other's. This is easy to do by accident with `.deface` files, which take their name from the file name. The `namespaced` option avoids it by prefixing the name with the class of the engine that defines the override:

```ruby
Deface::Override.new(:virtual_path => 'posts/index',
                     :name => 'add_link',
                     :insert_bottom => 'h1',
                     :text => '<a href="/posts/new">New post</a>',
                     :namespaced => true)
```

In a `.deface` file:

```erb
<!-- insert_bottom 'head' namespaced -->
```

Defined in `MyEngine::Engine`, the first override is named `my_engine/engine_add_link`. Use that name to redefine it, and `my_engine-engine_add_link` to refer to it from `:sequence`.

To namespace every override, set the option in the application's configuration:

```ruby
# config/application.rb, inside the Application class
config.deface.namespaced = true # default is false
```

## Rake tasks

These tasks help when you write or debug overrides. Quote a task that takes arguments, because zsh treats the square brackets as a pattern. The first argument is the virtual path of the view.

`deface:get_result` prints the original markup of a view, the overrides defined for it, and the resulting markup. With the `diffy` gem in your Gemfile it also prints a diff:

    bin/rails 'deface:get_result[shared/_head]'

`deface:test_selector` prints the markup that a CSS selector matches in a view:

    bin/rails 'deface:test_selector[admin/products/index,div.toolbar]'

`deface:test_all` applies every override and reports the ones whose selector matches nothing. It exits with status 1 if any fails, so it can run in CI after you upgrade an engine:

```console
$ bin/rails deface:test_all
0 of 1 override(s) failed for :virtual_path => 'posts/_post'
 'add_headline' reported no failures

Everything's looking good!
```

`deface:failures_by_virtual_path` prints the same report for one view:

    bin/rails 'deface:failures_by_virtual_path[posts/_post]'

`deface:precompile` and `deface:clean` write and delete compiled views. See the next section.

## Production & precompiling

Deface can apply the overrides ahead of time and save the resulting views to `app/compiled_views`, which Rails searches before `app/views`. The compiled views are ERB, whatever the original was written in.

Once the views are compiled, disable Deface, or it applies the overrides twice:

```ruby
# config/environments/production.rb
config.deface.enabled = false
```

Then run the task that compiles them. It applies the overrides even though Deface is disabled:

    bin/rails deface:precompile

The task deletes `app/compiled_views` before it compiles. To go back to applying overrides at runtime, delete the directory with `bin/rails deface:clean` and enable Deface.

When a view can't be compiled, the task still compiles the others, then lists the failures and exits with an error, which stops a deploy that runs it. An override of a view that no longer exists is one cause: delete the override.

You can precompile in development too.

### Adding to Capistrano

Add this to your `deploy.rb` to compile the views during a deploy:

```ruby
namespace :deface do
  desc "Pre-compile Deface overrides into templates"
  task :precompile do
    on roles(:app) do
      within release_path do
        with rails_env: fetch(:rails_env) do
          execute :rake, 'deface:precompile'
        end
      end
    end
  end
end

after 'deploy:updated', 'deface:precompile'
```

# Implementation

To query a view with CSS selectors, Deface converts its ERB tags into elements and attributes that Nokogiri can parse. Your selectors match against the converted markup.

| In the view | What a selector sees |
| --- | --- |
| `<%= some ruby code %>` | `<erb loud> some ruby code </erb>` |
| `<%== some ruby code %>` | `<erb loud>= some ruby code </erb>` |
| `<% other ruby code %>` | `<erb silent> other ruby code </erb>` |

So `erb[loud]:contains('link_to')` matches a tag that prints a link.

ERB inside an HTML tag becomes an attribute, to keep the HTML valid:

```erb
<p id="<%= dom_id @product %>" <%= "style='display:block';" %>>
```

becomes:

```html
<p data-erb-id="&lt;%= dom_id @product %&gt;" data-erb-0="&lt;%= &quot;style='display:block';&quot; %&gt;">
```

An attribute whose name Nokogiri can't parse, such as `@click="open = true"` or `@click.prevent`, becomes a numbered attribute too. Select it with `[data-erb-0*='@click']`. So does an attribute with a colon in its name, such as `x-on:click="open = true"`, when the same tag also contains a `<% %>` tag outside the attribute values, as in `<a <% if menu %>x-on:click="open = true"<% end %>>`.

Deface converts Haml and Slim views to ERB first. Slim output, Haml output written with `!=`, and Haml classes and ids with Ruby values become `<%== %>`. Run `deface:test_selector` to try a selector against the converted view.

The markup of an override can use every variable that the view can.

# Caveats

Deface parses views with Nokogiri, which uses libxml. A view that is not valid HTML can come out changed or broken.

1. Keep the doctype, `html`, `head` and `body` tags of a layout in a single file. Nokogiri creates these elements itself if it finds any of them incorrectly nested.

2. Don't let an ERB tag close an HTML tag that was opened normally, as in `<div <%= ">" %>`. Deface can't parse it and the output is invalid.

3. Overrides from gems load in the order the gems appear in your Gemfile. The application's own overrides load last.

4. Nokogiri corrects invalid markup when Deface applies an override, and the correction can change how the page renders. A browser may have rendered the original view without trouble, so the override looks like the cause. To check, run `deface:get_result` and look for differences between "Before" and "After" that your override doesn't explain. [Spree issue #1789](https://github.com/spree/spree/pull/1789) shows an example of invalid markup in a view.

# Upgrading

<a id="upgrading-from-09-to-10"></a>

**From 1.x to 2.0.** The [changelog](CHANGELOG.markdown) lists the breaking changes. Haml and Slim users should check their selectors with `bin/rails deface:test_all`.

**From 0.9 to 1.0.** Deface used to convert `<%= some_method %>` to `<code erb-loud> some_method </code>`, and converts it to `<erb loud> some_method </erb>` since 1.0. Change selectors on `code`, `code[erb-loud]` or `code[erb-silent]` to `erb`, `erb[loud]` or `erb[silent]`. This applies to Haml and Slim views too.

# Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) to set up the project and run its checks, and [SECURITY.md](SECURITY.md) to report a vulnerability. Deface is released under the [MIT licence](MIT-LICENSE).
