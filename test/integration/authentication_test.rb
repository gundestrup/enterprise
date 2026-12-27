# frozen_string_literal: true

require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  setup { @member = create_user(confirmed_at: Time.current) }

  test "signs in with the right password" do
    post user_session_path, params: { user: { email: @member.email, password: TestFactory::PASSWORD } }

    assert_redirected_with root_path, notice: "Signed in successfully."
  end

  test "shows a message for a wrong password" do
    post user_session_path, params: { user: { email: @member.email, password: "wrong" } }, headers: TURBO_STREAM

    assert_response :unprocessable_content
    assert_select "#flash .notification.is-danger", /Invalid/
    assert_select "meta[name=turbo-visit-control]", 0
  end

  test "reloads the sign-in page with its message for a signed-out frame request" do
    frame = { "Turbo-Frame" => "new_category" }

    get new_category_path, headers: frame
    follow_redirect! headers: frame # as fetch does
    assert_select "meta[name=turbo-visit-control][content=reload]"

    get new_user_session_path
    assert_select "#flash .notification", /sign in/
  end

  test "registers a new user while sign up is on" do
    assert_difference -> { User.count }, 1 do
      post user_registration_path, params: { user: signup }
    end
  end

  test "refuses registration while sign up is off" do
    SiteSetting.instance.update!(allow_signups: false)

    get new_user_registration_path
    assert_redirected_with new_user_session_path, alert: "User signup is currently disabled."

    assert_no_difference -> { User.count } do
      post user_registration_path, params: { user: signup }
    end
  end

  test "saves the name given on the sign-up and account pages" do
    get new_user_registration_path
    assert_select "input[name='user[name]']"
    post user_registration_path, params: { user: signup.merge(name: "Kim") }
    assert_equal "Kim", User.find_by!(email: "new@example.com").name

    sign_in @member
    get edit_user_registration_path
    assert_select "input[name='user[name]']"
    patch user_registration_path, params: { user: { name: "Robin", current_password: TestFactory::PASSWORD } }
    assert_equal "Robin", @member.reload.name
  end

  test "answers the same whether or not an address has an account" do
    locked = create_user(confirmed_at: Time.current)
    locked.lock_access!(send_instructions: false)
    waiting = create_user

    { user_password_path => @member, user_confirmation_path => waiting, user_unlock_path => locked }.each do |path, user|
      answers = [ user.email, "nobody@example.com" ].map do |email|
        post path, params: { user: { email: } }
        [ response.status, response.location, flash.to_h ]
      end
      assert_equal answers.first, answers.last, path
      assert_match(/If your/, answers.first.last["notice"], path)
    end

    answers = [ @member.email, locked.email, "nobody@example.com" ].map do |email|
      post user_session_path, params: { user: { email:, password: "wrong" } }
      [ response.status, css_select("#flash .notification.is-danger").text.squish ]
    end
    assert_equal 1, answers.uniq.size, answers.inspect
  end

  test "stops repeated attempts for a while, also with the right password" do
    counting_requests do
      10.times { post user_session_path, params: { user: { email: @member.email, password: "wrong" } } }
      assert_response :unprocessable_content

      post user_session_path, params: { user: { email: @member.email, password: TestFactory::PASSWORD } }
      assert_redirected_with new_user_session_path, alert: "Too many attempts. Please try again in a few minutes."

      post user_password_path, params: { user: { email: @member.email } }
      assert_redirected_with new_user_session_path, notice: "If your email address exists"

      travel 4.minutes
      post user_session_path, params: { user: { email: @member.email, password: TestFactory::PASSWORD } }
      assert_redirected_with root_path, notice: "Signed in successfully."
    end
  end

  test "lets a user delete their own account through a real form" do
    sign_in @member
    get edit_user_registration_path
    assert_select "form[action=?] input[name=_method][value=delete]", user_registration_path

    delete user_registration_path

    assert_not User.exists?(@member.id)
  end

  private

  # The test environment has no cache to count in. Minitest 6 has no built-in stub.
  def counting_requests
    counts = ActiveSupport::Cache::MemoryStore.new
    store = ApplicationController.cache_store
    store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
    yield
  ensure
    store.singleton_class.remove_method(:increment)
  end

  def signup
    { email: "new@example.com", password: TestFactory::PASSWORD, password_confirmation: TestFactory::PASSWORD }
  end
end
