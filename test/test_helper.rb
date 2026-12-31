# frozen_string_literal: true

ENV["RAILS_ENV"] ||= "test"
# As in a container that Kamal started. Read when the app boots.
ENV["KAMAL_VERSION"] = "0123abc"
require "simplecov"
require "simplecov-cobertura"
SimpleCov.start "rails" do
  # To read, and for SonarQube (coverage.json); the second is for Codecov (coverage.xml).
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter, SimpleCov::Formatter::CoberturaFormatter
  ])
end

require_relative "../config/environment"
require "rails/test_help"
require "securerandom"

# rate_limit keeps the cache store there is when this class loads. Load it before a
# test swaps the store, or sign-in attempts are counted across tests.
ApplicationController

module TestFactory
  PASSWORD = "Password!123"

  def create_user(attrs = {})
    defaults = {
      email: "user-#{SecureRandom.hex(4)}@example.com",
      password: PASSWORD,
      password_confirmation: PASSWORD,
      role: :standard
    }
    User.create!(defaults.merge(attrs))
  end

  def create_category(attrs = {})
    defaults = {
      name: "Category #{SecureRandom.hex(4)}"
    }
    Category.unscoped.create!(defaults.merge(attrs))
  end

  def create_recipe(attrs = {})
    user = attrs.delete(:user) || create_user
    category = attrs.delete(:category) || create_category
    defaults = {
      name: "Recipe #{SecureRandom.hex(4)}",
      user:,
      category:
    }
    Recipe.create!(defaults.merge(attrs))
  end
end

module PageStub
  # Answers RecipePage.fetch with a page, or raises +source+ when it is an error class.
  def with_page(source = nil)
    original = RecipePage.method(:fetch)
    RecipePage.define_singleton_method(:fetch) { |_| source.is_a?(Class) ? raise(source) : source }
    yield
  ensure
    RecipePage.define_singleton_method(:fetch, original)
  end

  def recipe_page(**recipe)
    %(<html><script type="application/ld+json">#{{ "@type": "Recipe", **recipe }.to_json}</script></html>)
  end
end

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)
    include TestFactory
    include PageStub

    setup { Rails.cache.clear }
  end
end

module ActionDispatch
  class IntegrationTest
    include Devise::Test::IntegrationHelpers

    TURBO_STREAM = { "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

    def sign_in_admin
      @admin = create_user(role: :admin, confirmed_at: Time.current)
      sign_in @admin
    end

    # Follows the redirect and checks the message the user actually sees.
    def assert_redirected_with(path, notice: nil, alert: nil)
      assert_redirected_to path
      follow_redirect!
      kind, text = notice ? [ "is-success", notice ] : [ "is-danger", alert ]
      assert_select "#flash .notification.#{kind}", text: /#{Regexp.escape(text)}/
    end

    # For testing +rate_limit+: the test environment has no cache to count in. Minitest 6
    # has no built-in stub.
    def counting_requests
      counts = ActiveSupport::Cache::MemoryStore.new
      store = ApplicationController.cache_store
      store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
      yield
    ensure
      store.singleton_class.remove_method(:increment)
    end
  end
end
