# frozen_string_literal: true

require "test_helper"

class ApiKeyTest < ActiveSupport::TestCase
  setup do
    @user = create_user(confirmed_at: Time.current)
    @key = ApiKey.create!(name: "Script", user: @user)
  end

  test "stores only a fingerprint of the key" do
    assert_match(/\Aenterprise_[[:alnum:]]{40}\z/, @key.token)
    assert_no_match @key.token, ApiKey.connection.select_rows("SELECT * FROM api_keys").to_s
    assert_nil ApiKey.find(@key.id).token
    assert @key.token.end_with?(@key.token_hint)
  end

  test "finds the key and its user" do
    assert_equal @key, ApiKey.authenticate(@key.token)
    [ nil, "", "wrong", @key.token_digest, @key.token.downcase ].each { assert_nil ApiKey.authenticate(it) }
  end

  test "works to the end of its last day" do
    assert_not ApiKey.new(name: "Late", user: @user, expires_on: Date.yesterday).valid?

    @key.update!(expires_on: Date.current)
    assert ApiKey.authenticate(@key.token)
    travel 1.day
    assert_nil ApiKey.authenticate(@key.token)
  end

  test "stops when its user is disabled, locked or deleted" do
    @user.update!(disabled_at: Time.current)
    assert_nil ApiKey.authenticate(@key.token)

    @user.update!(disabled_at: nil)
    @user.lock_access!(send_instructions: false)
    assert_nil ApiKey.authenticate(@key.token)

    @user.destroy!
    assert_empty ApiKey.all
  end

  test "remembers when it was last used, but does not write on every request" do
    freeze_time
    ApiKey.authenticate(@key.token)
    first = Time.current
    assert_equal first, @key.reload.last_used_at

    travel 1.minute
    ApiKey.authenticate(@key.token)
    assert_equal first, @key.reload.last_used_at

    travel 5.minutes
    ApiKey.authenticate(@key.token)
    assert_equal Time.current, @key.reload.last_used_at
  end
end
