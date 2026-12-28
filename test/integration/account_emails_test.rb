# frozen_string_literal: true

require "test_helper"

class AccountEmailsTest < ActionDispatch::IntegrationTest
  NEW_PASSWORD = "Another!Password1"
  LIMITED = "Too many requests. Please try again later."

  setup do
    @member = create_user(confirmed_at: Time.current)
    ActionMailer::Base.deliveries.clear
    @start = Time.current
  end

  test "tells the user that the password was changed" do
    sign_in @member

    update_account(password: NEW_PASSWORD, password_confirmation: NEW_PASSWORD)

    assert @member.reload.valid_password?(NEW_PASSWORD)
    mail = ActionMailer::Base.deliveries.sole
    assert_equal [ [ @member.email ], "Password Changed" ], [ mail.to, mail.subject ]
  end

  test "tells the old address that another one was asked for" do
    sign_in @member

    update_account(email: "new@example.com")

    assert_equal "new@example.com", @member.reload.unconfirmed_email
    assert_equal({ @member.email => "Email Changed", "new@example.com" => "Confirmation instructions" },
      ActionMailer::Base.deliveries.to_h { [ it.to.sole, it.subject ] })
  end

  test "sends nothing when only the name changes" do
    sign_in @member

    update_account(name: "Robin")

    assert_equal "Robin", @member.reload.name
    assert_empty ActionMailer::Base.deliveries
  end

  test "one address gets 10 account e-mails a day, whichever kind" do
    counting_requests do
      5.times { ask_for user_password_path }
      5.times { ask_for user_confirmation_path }
      assert_no_difference("ActionMailer::Base.deliveries.size") { ask_for user_password_path }
      assert_redirected_with new_user_password_path, alert: LIMITED

      assert_difference("ActionMailer::Base.deliveries.size", 1) { ask_for user_password_path, from: "192.0.2.1" }

      travel 25.hours
      assert_difference("ActionMailer::Base.deliveries.size", 1) { ask_for user_password_path }
    end
  end

  test "the whole site sends 100 account e-mails a day" do
    counting_requests do
      100.times { |number| ask_for user_password_path, from: "192.0.2.#{number / 10 + 1}", at: number.minutes }
      assert_no_difference("ActionMailer::Base.deliveries.size") { ask_for user_password_path, from: "198.51.100.1" }
      assert_redirected_with new_user_password_path, alert: LIMITED
    end
  end

  test "signing in does not count as an account e-mail" do
    counting_requests do
      10.times { ask_for user_password_path }
      travel 4.minutes
      post user_session_path, params: { user: { email: @member.email, password: TestFactory::PASSWORD } }
      assert_redirected_with root_path, notice: "Signed in successfully."
    end
  end

  private

  def update_account(changes)
    patch user_registration_path, params: { user: { current_password: TestFactory::PASSWORD, **changes } }
  end

  def ask_for(path, from: "127.0.0.1", at: nil)
    travel_to(@start + at) if at
    post path, params: { user: { email: @member.email } }, headers: { "REMOTE_ADDR" => from }
  end
end
