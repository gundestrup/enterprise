# frozen_string_literal: true

require "test_helper"

class FooterTest < ActionDispatch::IntegrationTest
  test "the validator links name the page to check, without its query string" do
    get edit_user_password_path(reset_password_token: "secret")

    assert_response :success
    page = CGI.escape("http://www.example.com#{edit_user_password_path}")
    assert_select "footer a[href=?] svg", "https://jigsaw.w3.org/css-validator/validator?uri=#{page}"
    assert_select "footer a[href=?] svg", "https://validator.w3.org/nu/?doc=#{page}"
    assert_select "footer a[href*=secret]", count: 0
  end
end
