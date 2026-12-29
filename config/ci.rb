# frozen_string_literal: true

CI.run do
  step 'Style: Ruby', 'bundle exec rubocop'
  step 'Security: Gem audit', 'bundle exec bundle-audit check --update'
  step 'Tests: RSpec', 'env COVERAGE=true bundle exec rspec'
  step 'Package: Gem build', 'gem build deface.gemspec --strict --output coverage/deface.gem'
end
