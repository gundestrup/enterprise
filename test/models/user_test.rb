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
end
