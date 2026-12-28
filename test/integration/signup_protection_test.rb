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

      assert_select "form[data-turbo=false] .cf-turnstile[data-sitekey=site-key][data-action=signup]"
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
      answering(Timeout::Error) { assert_not Turnstile.passed?("token", ip: "127.0.0.1", host: "www.example.com") }
    end
  end

  test "in production, only an answer from our own form and domain counts" do
    ours = { "success" => true, "action" => "signup", "hostname" => "www.example.com" }

    with_turnstile do
      in_production do
        assert turnstile_accepts?(ours)
        assert_not turnstile_accepts?(ours.merge("hostname" => "other.example.com"))
        assert_not turnstile_accepts?(ours.merge("action" => "login"))
        assert_not turnstile_accepts?(ours.except("action"))
      end
      assert_not turnstile_accepts?(ours, token: "x" * 2049)
    end
  end

  test "limits sign-ups from one address" do
    counting_requests do
      5.times do |number|
        post user_registration_path, params: { user: NEW_USER.merge(email: "cook#{number}@example.com") }
      end
      assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER } }
    end

    assert_redirected_with new_user_registration_path, alert: "Too many requests. Please try again later."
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

  def turnstile_accepts?(answer, token: "token")
    answering(answer) { Turnstile.passed?(token, ip: "127.0.0.1", host: "www.example.com") }
  end

  def in_production
    before = Rails.env
    Rails.env = "production"
    yield
  ensure
    Rails.env = before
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
end
