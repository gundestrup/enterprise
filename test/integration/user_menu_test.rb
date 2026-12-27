# frozen_string_literal: true

require "test_helper"

class UserMenuTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "marks the user menu and the matching link on the pages it leads to" do
    { admin_root_path => admin_root_path, feeds_path => feeds_path, user_path(@admin) => user_path(@admin),
      users_path => nil, edit_user_registration_path => nil }.each do |page, link|
      get page

      assert_response :success
      assert_select "#user-menu-button.is-active", { count: 1 }, page
      assert_equal [ link ].compact, css_select(".navbar-dropdown a.is-active").pluck("href"), page
    end
  end

  test "shows the name of someone who has one, and no empty line for the others" do
    get recipes_path
    assert_select ".navbar-dropdown div.navbar-item", false

    @admin.update!(name: "Kim")
    get recipes_path
    assert_select ".navbar-dropdown div.navbar-item", "Kim"
  end

  test "leaves the user menu unmarked on other pages" do
    get recipes_path

    assert_select "#user-menu-button"
    assert_select "#user-menu-button.is-active", count: 0
    assert_select ".navbar-dropdown a.is-active", count: 0
  end
end
