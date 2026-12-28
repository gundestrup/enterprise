# frozen_string_literal: true

require "test_helper"

class HealthControllerTest < ActionDispatch::IntegrationTest
  KEY = "monitor-key"

  test "tells a monitor with the key that everything works" do
    ask KEY

    assert_response :ok
    assert_equal({ "status" => "ok", "version" => AppVersion.new.to_s, "database" => "ok", "cache" => "ok", "storage" => "ok" },
      response.parsed_body)
    assert_equal "no-store", response.headers["cache-control"]
    assert_nil response.headers["set-cookie"]
  end

  test "refuses a missing or wrong key, also from an administrator" do
    sign_in_admin

    [ nil, "", "wrong", "#{KEY}x" ].each do |key|
      ask key
      assert_response :unauthorized
      assert_equal({ "status" => "unauthorized" }, response.parsed_body)
    end
  end

  test "lets nobody in when no key is set" do
    [ nil, "" ].each do |setting|
      ask "", setting: setting
      assert_response :unauthorized
    end
  end

  test "answers 503 and names the part that fails, but not why" do
    with_failing_database { ask KEY }

    assert_response :service_unavailable
    assert_equal %w[error error ok ok], response.parsed_body.values_at("status", "database", "cache", "storage")
    assert_no_match "secret path", response.body
  end

  test "notices a cache that forgets" do
    ask KEY, cache: ActiveSupport::Cache::NullStore.new

    assert_response :service_unavailable
    assert_equal "error", response.parsed_body["cache"]
  end

  private

  def ask(key, setting: KEY, cache: ActiveSupport::Cache::MemoryStore.new)
    before = ENV["HEALTH_CHECK_API_KEY"]
    cache_before = Rails.cache
    ENV["HEALTH_CHECK_API_KEY"] = setting
    Rails.cache = cache
    get "/health", headers: { "X-API-Key" => key }.compact
  ensure
    ENV["HEALTH_CHECK_API_KEY"] = before
    Rails.cache = cache_before
  end

  # Minitest 6 has no built-in stub.
  def with_failing_database
    SiteSetting.define_singleton_method(:count) { |*| raise ActiveRecord::StatementInvalid, "secret path" }
    yield
  ensure
    SiteSetting.singleton_class.remove_method(:count)
  end
end
