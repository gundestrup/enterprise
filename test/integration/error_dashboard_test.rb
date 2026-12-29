# frozen_string_literal: true

require "test_helper"

class ErrorDashboardTest < ActionDispatch::IntegrationTest
  ErrorLog = RailsErrorDashboard::ErrorLog

  test "an error on a page is kept, without its secrets, and shown to administrators" do
    show_error_pages do
      failing_with(RuntimeError.new("the oven is off")) { get recipes_path(q: "soup", reset_password_token: "very-secret") }
    end

    assert_response :internal_server_error
    error = ErrorLog.sole
    assert_equal "RuntimeError", error.error_type
    assert_equal AppVersion.new.to_s, error.app_version
    assert_equal "0123abc", error.git_sha
    assert_includes error.request_url, "q=soup"
    assert_no_match "very-secret", error.attributes.to_json

    sign_in_admin
    get rails_error_dashboard.error_path(error)
    assert_response :success
    assert_includes response.body, "the oven is off"
  end

  test "an e-mail address inside a text is not kept" do
    failed = assert_raises(RuntimeError) do
      raise IOError, "550 <søren.b+x@mail.example.com> user unknown"
    rescue IOError
      raise "Could not write to someone@example.com, try again"
    end

    show_error_pages do
      failing_with(failed) { get recipes_path(q: "from visitor@example.com", note: "soup") }
    end

    error = ErrorLog.sole
    assert_equal "Could not write to [FILTERED], try again", error.message
    assert_equal "550 <[FILTERED]> user unknown", JSON.parse(error.exception_cause).sole["message"]
    assert_includes error.request_url, "note=soup"
    assert_equal "from [FILTERED]", JSON.parse(error.request_params)["q"]
    kept = [ error, *error.error_occurrences ].map { it.attributes.to_json }.join
    assert_no_match(/example|søren|visitor|someone/, kept.gsub("www.example.com", ""))
  end

  test "a missing page is not kept as an error" do
    show_error_pages do
      get "/no-such-page"
      assert_response :not_found
      get recipe_path("no-such-recipe")
      assert_response :not_found
    end

    assert_equal 0, ErrorLog.count
  end

  test "an error the app answers itself is kept too" do
    sign_in_admin
    failure = ActiveRecord::StatementInvalid.new("disk is full")
    original = Admin::Maintenance.method(:update_counters)
    Admin::Maintenance.define_singleton_method(:update_counters) { raise failure }

    post admin_update_counters_path

    assert_redirected_with admin_root_path, alert: "The task failed. Please check the logs."
    assert_equal "ActiveRecord::StatementInvalid", ErrorLog.sole.error_type
  ensure
    Admin::Maintenance.define_singleton_method(:update_counters, original)
  end

  test "visitors and ordinary users are sent away" do
    [ -> { }, -> { sign_in create_user(confirmed_at: Time.current) } ].each do |sign_in_first|
      sign_in_first.call
      get rails_error_dashboard.root_path
      assert_redirected_to "/"
      post rails_error_dashboard.batch_action_errors_path
      assert_redirected_to "/"
    end
  end

  test "the scripts and styles of the dashboard may load, on its pages only" do
    get root_path
    assert_not_includes response.headers["Content-Security-Policy"], "jsdelivr"

    sign_in_admin
    get rails_error_dashboard.errors_path
    assert_response :success

    policy = response.headers["Content-Security-Policy"].split("; ").to_h { |line| [ line.split.first, line.split.drop(1) ] }
    scripts = css_select("script[src^=http]").map { it["src"] }
    styles = css_select("link[rel=stylesheet][href^=http]").map { it["href"] }.grep_v(/fonts\.googleapis/)
    assert_predicate scripts, :any?
    assert_equal scripts.sort, policy["script-src"].grep(/^http/).sort
    assert_equal styles.sort, policy["style-src"].grep(/^http/).sort
    assert(css_select("script[src^=http]").all? { it["integrity"].present? })
  end

  test "the cleanup removes errors not seen for 90 days" do
    old, recent = [ 91, 89 ].map do |days|
      travel_to(days.days.ago) { RailsErrorDashboard::Commands::LogError.call(RuntimeError.new("#{days} days"), {}) }
    end

    assert_equal 1, Admin::Cleanup.call[:errors]
    assert_not ErrorLog.exists?(old.id)
    assert ErrorLog.exists?(recent.id)
  end

  private

  # As in production, where an error becomes an error page.
  def show_error_pages
    config = Rails.application.env_config
    before = config.slice("action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions")
    config.merge!("action_dispatch.show_exceptions" => :all, "action_dispatch.show_detailed_exceptions" => false)
    yield
  ensure
    config.merge!(before)
  end

  def failing_with(error)
    RecipesController.class_eval { before_action :fail_for_test }
    RecipesController.define_method(:fail_for_test) { raise error }
    yield
  ensure
    RecipesController.skip_before_action(:fail_for_test, raise: false)
    RecipesController.remove_method(:fail_for_test)
  end
end
