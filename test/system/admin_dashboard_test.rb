# frozen_string_literal: true

require "application_system_test_case"

class AdminDashboardTest < ApplicationSystemTestCase
  setup do
    sign_in_admin
    visit admin_root_path
  end

  test "runs each maintenance task after asking" do
    old = create_recipe
    old.destroy
    old.update_columns(deleted_at: 40.days.ago)

    dismiss_confirm { click_button "Cleanup Old Softdeletions" }
    assert Recipe.unscoped.exists?(old.id)

    accept_confirm { click_button "Cleanup Old Softdeletions" }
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
