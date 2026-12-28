# frozen_string_literal: true

require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "removes only old accounts that were never confirmed" do
    old = 32.days.ago
    stale = create_user(confirmed_at: nil, created_at: old)
    kept = [
      create_user(confirmed_at: nil, created_at: 30.days.ago),
      create_user(confirmed_at: old, created_at: old),
      create_user(confirmed_at: nil, created_at: old, role: :admin),
      create_user(confirmed_at: nil, created_at: old, disabled_at: old)
    ]
    cook = create_user(confirmed_at: nil, created_at: old)
    create_recipe(user: cook).destroy

    assert_equal 1, User.delete_unconfirmed
    assert_not User.exists?(stale.id)
    assert_equal (kept + [ cook ]).map(&:id).sort, User.where(id: (kept + [ cook ]).map(&:id)).pluck(:id).sort
  end

  test "a disabled account cannot sign in, even when confirmed" do
    user = create_user(confirmed_at: Time.current, disabled_at: Time.current)

    assert_not user.active_for_authentication?
    assert_equal :disabled, user.inactive_message
  end

  test "a new password has 12 characters to 72 bytes" do
    assert password_errors("a" * 11).any?
    assert_empty password_errors("a" * 12)
    assert_empty password_errors("a" * 72)
    assert_equal 1, password_errors("a" * 73).size
    assert_empty password_errors("å" * 36)
    assert_equal [ "is too long (maximum is 72 bytes, and letters such as å count as two)" ], password_errors("å" * 37)
  end

  test "an account with an older, shorter password still works" do
    user = create_user(confirmed_at: Time.current)
    user.password = "short1"
    user.save!(validate: false)
    user = User.find(user.id)

    assert user.valid_password?("short1")
    assert user.update(name: "Robin")
  end

  private

  def password_errors(password)
    user = User.new(email: "cook@example.com", password:, password_confirmation: password)
    user.validate
    user.errors[:password]
  end
end
