# frozen_string_literal: true

require "test_helper"

class Admin::SiteSettingsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "turns sign up off and on" do
    patch admin_site_setting_path, params: { site_setting: { allow_signups: "0" } }
    assert_redirected_with admin_root_path, notice: "User signup disabled."
    assert_not SiteSetting.allow_signups?

    patch admin_site_setting_path, params: { site_setting: { allow_signups: "1" } }
    assert_redirected_with admin_root_path, notice: "User signup enabled."
    assert SiteSetting.allow_signups?
  end

  test "refuses an empty setting" do
    patch admin_site_setting_path, params: { site_setting: { allow_signups: "" } }

    assert_redirected_to admin_root_path
    assert_predicate flash[:alert], :present?
    assert SiteSetting.allow_signups?
  end
end
