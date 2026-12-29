# Contributing

## Set up your development environment

<a id="setup-you-development-environment"></a>

You need Ruby 3.3 or newer.

1. Clone the repo.
2. Run `bin/setup` to install dependencies.
3. Run `bundle exec rspec` to run the specs.

To try a change in a real application, run `bin/sandbox`. It generates a Rails application in `sandbox/` with ERB, Haml and Slim views and a few overrides, and replaces the one from the previous run. `bin/rails` runs its commands in that application, so `bin/rails server` starts it.

## Before opening a pull request

Run `bin/ci`. It runs RuboCop, the gem vulnerability audit, the specs with their coverage floor, and a gem build. CI runs the same command, and also the specs on each supported Ruby and Rails version.

## To run specs locally on the matrix of supported versions

This runs the specs against each Rails version in `Appraisals`, with the Ruby you have active:

1. Run `bundle exec appraisal install`.
2. Run `bundle exec appraisal rspec`.
