# frozen_string_literal: true

require "test_helper"

class SignupProtectionTest < ActionDispatch::IntegrationTest
  NEW_USER = { email: "new@example.com", password: TestFactory::PASSWORD, password_confirmation: TestFactory::PASSWORD }.freeze

  test "without keys nothing comes from Cloudflare" do
    get new_user_registration_path

    assert_select ".leave-empty input[name=website]"
    assert_select ".cf-turnstile", count: 0
    assert_no_match Turnstile::ORIGIN, response.headers["content-security-policy"]
  end

  test "refuses a filled hidden field" do
    assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER, website: "spam" } }

    assert_redirected_with new_user_registration_path,
      alert: "Sign-up could not be completed. Leave the hidden field empty and try again."
  end

  test "with keys, shows the widget and lets it load" do
    with_turnstile do
      get new_user_registration_path

      assert_select "form[data-turbo=false] .cf-turnstile[data-sitekey=site-key]"
      assert_select "head script[src='#{Turnstile::SCRIPT_URL}']"
      assert_select "head meta[name=turbo-visit-control][content=reload]"
      assert_match(/script-src [^;]*#{Turnstile::ORIGIN}/, response.headers["content-security-policy"])
      assert_match(/frame-src [^;]*#{Turnstile::ORIGIN}/, response.headers["content-security-policy"])
    end
  end

  test "with keys, creates the account only when Cloudflare accepts the token" do
    with_turnstile do
      answering({ "success" => false }) do
        assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER, "cf-turnstile-response": "bad" } }
        assert_redirected_with new_user_registration_path,
          alert: "We could not check that you are not a program. Please try again."
      end
      assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER } }
      answering({ "success" => true }) do
        assert_difference("User.count", 1) { post user_registration_path, params: { user: NEW_USER, "cf-turnstile-response": "good" } }
      end
    end
  end

  test "no answer from Cloudflare counts as no" do
    with_turnstile do
      answering(Timeout::Error) { assert_not Turnstile.passed?("token", "127.0.0.1") }
    end
  end

  test "limits sign-ups from one address" do
    counting_requests do
      5.times do |number|
        post user_registration_path, params: { user: NEW_USER.merge(email: "cook#{number}@example.com") }
      end
      assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER } }
    end

    assert_redirected_with new_user_registration_path, alert: "Too many attempts. Please try again in a few minutes."
  end

  private

  def with_turnstile
    before = ENV.to_h.slice("TURNSTILE_SITE_KEY", "TURNSTILE_SECRET_KEY")
    ENV["TURNSTILE_SITE_KEY"] = "site-key"
    ENV["TURNSTILE_SECRET_KEY"] = "secret-key"
    yield
  ensure
    %w[TURNSTILE_SITE_KEY TURNSTILE_SECRET_KEY].each { ENV[it] = before[it] }
  end

  # Minitest 6 has no built-in stub. +answer+ is what Cloudflare says, or the error it raises.
  def answering(answer)
    original = Turnstile.method(:verify)
    Turnstile.define_singleton_method(:verify) { |_| answer.is_a?(Class) ? raise(answer) : answer }
    yield
  ensure
    Turnstile.define_singleton_method(:verify, original)
    Turnstile.singleton_class.send(:private, :verify)
  end

  # The test environment has no cache to count in.
  def counting_requests
    counts = ActiveSupport::Cache::MemoryStore.new
    store = ApplicationController.cache_store
    store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
    yield
  ensure
    store.singleton_class.remove_method(:increment)
  end
end
