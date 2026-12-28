# frozen_string_literal: true

require "application_system_test_case"

class AdminDashboardTest < ApplicationSystemTestCase
  setup do
    sign_in_admin
    visit admin_root_path
  end

  test "makes an API key, shows it once and revokes it" do
    click_link "View API Keys"
    assert_text "There are no keys."
    click_link "New Key"
    fill_in "Name", with: "Phone"
    click_button "Create key"
    assert_flash "The key was created."
    assert ApiKey.authenticate(find_field("Copy the key now. It is not shown again.", readonly: true).value)

    visit admin_api_keys_path
    assert_text "Phone"
    assert_no_field "Copy the key now. It is not shown again.", readonly: true

    dismiss_confirm { click_button "Revoke Phone" }
    assert_equal 1, ApiKey.count
    accept_confirm { click_button "Revoke Phone" }
    assert_flash "The key was revoked."
    assert_text "There are no keys."
  end

  test "opens the errors and resolves one" do
    RailsErrorDashboard::Commands::LogError.call(RuntimeError.new("the oven is off"), {})
    click_link "View Errors"
    assert_text "the oven is off"
    click_link "the oven is off"
    click_button "Resolve", match: :first
    within(".modal.show") do
      fill_in "resolved_by_name", with: "Ada"
      click_button "Mark as Resolved"
    end
    assert_no_selector ".modal.show"
    assert RailsErrorDashboard::ErrorLog.sole.resolved?

    # Google's fonts are blocked on purpose; anything else still fails the test.
    blocked = page.driver.browser.logs.get(:browser).select { it.level == "SEVERE" }.map(&:message)
    assert_empty blocked.grep_v(/fonts\.googleapis\.com/)
  end

  test "runs each maintenance task after asking" do
    old = create_recipe
    old.destroy
    old.update_columns(deleted_at: 40.days.ago)

    dismiss_confirm { click_button "Clean Up Old Records" }
    assert Recipe.unscoped.exists?(old.id)

    accept_confirm { click_button "Clean Up Old Records" }
    assert_text "have been removed."
    assert_not Recipe.unscoped.exists?(old.id)

    accept_confirm { click_button "Update Counter Caches" }
    assert_text "Counter caches have been updated successfully."
    accept_confirm { click_button "Regenerate Slugs" }
    assert_text "Slugs have been regenerated successfully"
    accept_confirm { click_button "Run All Tasks" }
    assert_text "Cleanup, counter caches, and slugs have been updated successfully."
  end

  test "truncates the log files" do
    log = Rails.configuration.x.log_dir.join("system-test.log")
    log.dirname.mkpath
    log.write("noise")
    visit admin_root_path # the card is there only when there are log files

    accept_confirm { click_button "Truncate All Logs" }

    assert_text "Log files have been truncated successfully."
    assert_equal 0, log.size
  ensure
    log&.delete if log&.exist?
  end

  test "turns signing up off and on" do
    find("#user_signup_card input[type=checkbox]").click
    assert_text "User signup disabled."
    assert_not SiteSetting.allow_signups?

    find("#user_signup_card input[type=checkbox]").click
    assert_text "User signup enabled."
    assert SiteSetting.allow_signups?
  end
end
