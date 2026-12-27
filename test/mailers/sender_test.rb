# frozen_string_literal: true

require "test_helper"

class SenderTest < ActionMailer::TestCase
  test "account and admin mail come from the configured sender" do
    sender = ENV.fetch("DEFAULT_FROM_EMAIL", "noreply@example.com")
    user = create_user(role: :admin)

    assert_equal [ sender ], Devise::Mailer.reset_password_instructions(user, "token").from
    assert_equal [ sender ], AdminMailer.cleanup_complete(user, 0).from
  end
end
