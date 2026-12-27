# frozen_string_literal: true

require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user(confirmed_at: Time.current)
    sign_in_admin
  end

  test "lists users and shows a member's recipes" do
    create_recipe(user: @member, name: "Leek soup")

    get users_path
    assert_select "body", /#{Regexp.escape(@member.email)}/

    get user_path(@member)
    assert_select "body", /Leek soup/
  end

  test "grants and removes admin rights" do
    post make_admin_user_path(@member)
    assert_redirected_with users_path, notice: "Admin rights granted to #{@member.email}."
    assert @member.reload.admin?

    delete remove_admin_user_path(@member)
    assert_redirected_with users_path, notice: "Admin rights removed from #{@member.email}."
    assert_not @member.reload.admin?
  end

  test "deletes a user without recipes" do
    get manage_user_path(@member)
    assert_select "input[type=hidden][name=strategy][value=delete_only]"

    delete user_path(@member), params: { strategy: "delete_only" }
    assert_redirected_with users_path, notice: "User #{@member.email} deleted successfully."
    assert_not User.exists?(@member.id)
  end

  test "asks what to do with recipes, then hands them over" do
    recipe = create_recipe(user: @member)

    get manage_user_path(@member)
    assert_select "select[name=reassign_to_user_id] option[value=?]", @admin.id.to_s
    assert_select "input[type=radio][name=strategy]", 2

    delete user_path(@member), params: { strategy: "delete_only" }
    assert_redirected_with users_path, alert: "User has recipes."
    assert User.exists?(@member.id)

    delete user_path(@member), params: { strategy: "reassign", reassign_to_user_id: @admin.id }
    assert_redirected_with users_path, notice: "1 recipe reassigned to #{@admin.email}."
    assert_equal @admin, recipe.reload.user
  end

  test "creates a user and e-mails a link to choose the password, but refuses a taken address" do
    assert_emails 1 do
      post users_path, params: { user: { email: "friend@example.com", name: "Friend", role: "admin" } }
    end
    assert_redirected_with users_path, notice: "friend@example.com was created and sent a link to choose a password."
    assert_predicate User.find_by!(email: "friend@example.com"), :standard?

    assert_no_emails { post users_path, params: { user: { email: "friend@example.com" } } }
    assert_response :unprocessable_content
    assert_select "#error_explanation", /Email has already been taken/
  end

  test "refuses to reassign to nobody and keeps the user" do
    delete user_path(@member), params: { strategy: "reassign" }

    assert_redirected_with users_path, alert: "Reassignment target user is required"
    assert User.exists?(@member.id)
  end

  test "keeps the admin rights of the last admin" do
    delete remove_admin_user_path(@admin)

    assert_redirected_to users_path
    assert_predicate flash[:alert], :present?
    assert_predicate @admin.reload, :admin?
  end
end
