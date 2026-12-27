# frozen_string_literal: true

require "application_system_test_case"

class AccountsTest < ApplicationSystemTestCase
  NEW_PASSWORD = "Another!Password1"

  test "signs up, confirms, resets the password and signs out" do
    visit new_user_registration_path
    fill_in "Email", with: "cook@example.com"
    fill_in "Name", with: "Kim Cook"
    fill_in "Password", with: TestFactory::PASSWORD
    fill_in "Password confirmation", with: TestFactory::PASSWORD
    click_button "Sign up"
    assert_flash "A message with a confirmation link has been sent to your email address."

    visit mailed_path
    assert_flash "Your email address has been successfully confirmed."

    visit new_user_password_path
    fill_in "Email", with: "cook@example.com"
    click_button "Send me password reset instructions"
    assert_flash "If your email address exists in our database, you will receive a password recovery link"

    visit mailed_path
    fill_in "New password", with: NEW_PASSWORD
    fill_in "Confirm new password", with: NEW_PASSWORD
    click_button "Change my password"
    assert_flash "Your password has been changed successfully. You are now signed in."
    assert_selector "#user-menu-button"

    find("#user-menu-button").click
    assert_text "Kim Cook"
    accept_confirm { click_button "Logout" }
    assert_flash "Signed out successfully."
    assert_link "Login"
  end

  test "edits and then closes the own account" do
    member = create_user(confirmed_at: Time.current)
    sign_in_as member
    visit user_path(member)
    click_link "Edit this item"

    fill_in "Name", with: "Robin"
    fill_in "Password", with: NEW_PASSWORD
    fill_in "Password confirmation", with: NEW_PASSWORD
    fill_in "Current password", with: TestFactory::PASSWORD
    click_button "Update"
    assert_flash "Your account has been updated successfully."
    find("#user-menu-button").click
    assert_text "Robin"

    visit edit_user_registration_path
    accept_confirm { click_button "Cancel my account" }
    assert_flash "Bye! Your account has been successfully cancelled."
    assert_link "Login"
    assert_not User.exists?(member.id)
  end

  test "an admin grants and removes admin rights, then deletes the user" do
    member = create_user(email: "member@example.com", confirmed_at: Time.current)
    create_recipe(user: member, name: "Leek soup")
    sign_in_admin
    visit users_path

    within "#user_#{member.id}" do
      accept_confirm { click_button "Grant admin privileges" }
    end
    assert_flash "Admin rights granted to member@example.com."
    assert_selector "#user_#{member.id} [title='Admin role']"

    within "#user_#{member.id}" do
      accept_confirm { click_button "Remove admin privileges" }
    end
    assert_flash "Admin rights removed from member@example.com."
    assert_selector "#user_#{member.id} [title='Standard role']"

    within("#user_#{member.id}") { click_link "Delete user" }
    choose "strategy_reassign"
    select @admin.email, from: "User to reassign recipes to"
    accept_confirm { click_button "Confirm Delete" }

    assert_current_path users_path
    assert_flash "User member@example.com deleted. 1 recipe reassigned to"
    assert_no_selector "#users_list", text: "member@example.com"
    assert_equal @admin, Recipe.find_by!(name: "Leek soup").user
  end

  test "an admin creates a user, who chooses a password from the e-mail" do
    sign_in_admin
    visit users_path
    click_link "Create a new user"
    fill_in "Email", with: "friend@example.com"
    fill_in "Name", with: "Friend"
    click_button "Create User"
    assert_flash "friend@example.com was created and sent a link to choose a password."

    Capybara.reset_sessions!
    visit mailed_path
    fill_in "New password", with: NEW_PASSWORD
    fill_in "Confirm new password", with: NEW_PASSWORD
    click_button "Change my password"

    assert_flash "Your password has been changed successfully. You are now signed in."
    assert_predicate User.find_by!(email: "friend@example.com"), :standard?
  end

  test "asks for the confirmation and unlock e-mails again, and stays signed in if asked" do
    waiting = create_user(email: "waiting@example.com")
    locked = create_user(email: "locked@example.com", confirmed_at: Time.current)
    locked.lock_access!(send_instructions: false)

    visit new_user_session_path
    click_link "Didn't receive confirmation instructions?"
    fill_in "Email", with: waiting.email
    click_button "Resend confirmation instructions"
    assert_flash "If your email address exists in our database, you will receive an email with instructions"
    visit mailed_path
    assert_predicate waiting.reload, :confirmed?

    visit new_user_session_path
    click_link "Didn't receive unlock instructions?"
    fill_in "Email", with: locked.email
    click_button "Resend unlock instructions"
    assert_flash "If your account exists, you will receive an email with instructions for how to unlock it"
    visit mailed_path
    assert_flash "Your account has been unlocked successfully."
    assert_not locked.reload.access_locked?

    fill_in "Email", with: locked.email
    fill_in "Password", with: TestFactory::PASSWORD
    check "Remember me"
    click_button "Log in"
    assert_selector "#user-menu-button"
    assert page.driver.browser.manage.all_cookies.any? { it[:name] == "remember_user_token" }
  end

  private

  # The link in the newest e-mail, without the mailer's host name.
  def mailed_path
    mail = ActionMailer::Base.deliveries.last
    url = URI(Nokogiri::HTML(mail.body.decoded).at_css("a")["href"])
    "#{url.path}?#{url.query}"
  end
end
