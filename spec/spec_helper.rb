# frozen_string_literal: true

require 'simplecov'
SimpleCov.start 'rails' do
  minimum_coverage 93 if ENV['COVERAGE']
end
require 'rspec'
require 'active_support'
require 'deface'
require 'rails/generators'
# have to manually require following for testing purposes
require 'deface/action_view_extensions'
require 'rails/version'
require 'pry'

require 'haml'
require 'deface/haml_converter'

require 'rails/railtie'
require 'slim'
Slim::Railtie.initializers.each { |initializer| initializer.bind(Slim::Railtie.instance).run }
require 'action_view/base'
require 'deface/slim_converter'
require 'generators/deface/override_generator'
require 'time'

RSpec.configure do |config|
  config.mock_framework = :rspec
end

shared_context "mock Rails" do
  before(:each) do
    allow(Rails).to receive(:application).and_return double('application')
    allow(Rails.application).to receive(:config).and_return double('config')
    allow(Rails.application.config).to receive(:cache_classes).and_return true
    allow(Rails.application.config).to receive(:deface).and_return ActiveSupport::OrderedOptions.new
    Rails.application.config.deface.enabled = true

    allow(Rails.application.config).to receive(:watchable_dirs).and_return({})

    allow(Rails).to receive(:root).and_return Pathname.new('spec/dummy')

    allow(Rails).to receive(:logger).and_return double('logger')
    allow(Rails.logger).to receive :error
    allow(Rails.logger).to receive :warning
    allow(Rails.logger).to receive :info
    allow(Rails.logger).to receive :debug

    allow(Time).to receive(:zone).and_return double('zone')
    allow(Time.zone).to receive(:now).and_return Time.parse('1979-05-25')

    require "haml/rails_template"
    require 'slim/erb_converter'
  end
end

shared_context "mock Rails.application" do
  include_context "mock Rails"

  before(:each) do
    allow(Rails.application.config).to receive(:deface).and_return Deface::Environment.new
    Rails.application.config.deface.haml_support = true
    Rails.application.config.deface.slim_support = true
  end
end

def attributes_to_sorted_array(src)
   Nokogiri::HTML::DocumentFragment.parse(src).children.first.attributes
end

# Dummy Deface instance for testing actions / applicator
class Dummy
  extend Deface::Applicator::ClassMethods
  extend Deface::Search::ClassMethods

  attr_reader :parsed_document

  def self.all
    Rails.application.config.deface.overrides.all
  end
end
