# frozen_string_literal: true

require "test_helper"

class Admin::ApiKeysControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "shows a new key once" do
    post admin_api_keys_path, params: { api_key: { name: "Phone", user_id: @admin.id, expires_on: "" } }

    assert_redirected_with admin_api_keys_path, notice: "The key was created."
    token = css_select("#new_api_key").sole["value"]
    assert_equal "Phone", ApiKey.authenticate(token).name
    assert_equal "no-store", response.headers["cache-control"]
    assert_equal 1, response.body.scan(token).size

    get admin_api_keys_path
    assert_select "#new_api_key", count: 0
    assert_no_match token, response.body
    assert_select "td", text: "…#{token.last(4)}"
  end

  test "a key can belong to another user" do
    member = create_user(confirmed_at: Time.current)

    post admin_api_keys_path, params: { api_key: { name: "Script", user_id: member.id, expires_on: 1.month.from_now.to_date } }

    assert_equal [ member, 1.month.from_now.to_date ], ApiKey.sole.then { [ it.user, it.expires_on ] }
  end

  test "refuses a key without a name or user, or with a day in the past" do
    [ { name: "", user_id: @admin.id }, { name: "Script", user_id: 0 },
      { name: "Script", user_id: @admin.id, expires_on: 1.day.ago.to_date } ].each do |api_key|
      assert_no_difference("ApiKey.count") { post admin_api_keys_path, params: { api_key: } }
      assert_response :unprocessable_content
      assert_select "#error_explanation li"
    end
  end

  test "a revoked key stops working" do
    key = ApiKey.create!(name: "Script", user: @admin)

    delete admin_api_key_path(key)

    assert_redirected_with admin_api_keys_path, notice: "The key was revoked."
    assert_nil ApiKey.authenticate(key.token)
  end
end
