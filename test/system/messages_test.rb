# frozen_string_literal: true

require "application_system_test_case"

# The messages shown when something is refused or goes wrong.
class MessagesTest < ApplicationSystemTestCase
  setup do
    @member = create_user(email: "member@example.com", confirmed_at: Time.current)
    @category = create_category(name: "Soups")
    @unit = Unit.create!(name: "g.")
    @ingredient = Ingredient.create!(name: "Leek")
    @recipe = create_recipe(user: @member, category: @category, name: "Leek soup")
    @meal = @recipe.meals.create!(ingredient: @ingredient, unit: @unit, quantity: 1)
  end

  test "explains a refused sign in" do
    sign_in_with @member.email, "wrong"
    assert_flash "Invalid email or password."

    sign_in_with create_user(email: "new@example.com").email
    assert_flash "You have to confirm your email address before continuing."

    @member.lock_access!(send_instructions: false)
    sign_in_with @member.email
    assert_flash "Invalid email or password." # not that it is locked: that would show it exists
  end

  test "explains why a page is closed" do
    visit new_category_path
    assert_flash "You need to sign in or sign up before continuing."

    # Signing in goes back to the page asked for, which a member may not see.
    sign_in_through_form @member
    assert_flash "You are not authorized to perform this action."
    visit admin_root_path
    assert_flash "You are not authorized to perform this action."
    visit user_path(create_user)
    assert_flash "You can only view your own profile."
    visit new_user_session_path
    assert_flash "You are already signed in."

    travel 31.minutes
    visit edit_user_registration_path
    assert_flash "Your session expired. Please sign in again to continue."
  end

  test "says signing up is closed" do
    SiteSetting.instance.update!(allow_signups: false)

    visit new_user_registration_path

    assert_flash "User signup is currently disabled. Please contact an administrator."
  end

  test "refuses to delete what a recipe uses" do
    sign_in_admin
    visit categories_path
    accept_confirm { click_button "Delete Soups category" }
    assert_flash "Cannot delete category with associated recipes."

    visit units_path
    accept_confirm { click_button "Delete g. unit" }
    assert_flash "Cannot delete unit with associated records."

    visit ingredients_path
    find("summary", text: "Leek").click
    accept_confirm { click_button "Delete this item" }
    assert_flash "Cannot delete ingredient that is used in recipes."

    assert_equal 3, [ @category, @unit, @ingredient ].count { !it.reload.deleted? }
  end

  test "says a form could not be saved" do
    sign_in_admin
    Feed.create!(name: "News", description: "n", link: "https://example.com/n")

    { new_category_path => [ "Save", "Failed to create Category." ],
      edit_category_path(@category) => [ "Save", "Failed to update Category." ],
      new_ingredient_path => [ "Create Ingredient", "Failed to create Ingredient." ],
      edit_ingredient_path(@ingredient) => [ "Update Ingredient", "Failed to update Ingredient." ],
      new_recipe_path => [ "Create Recipe", "Failed to create Recipe." ],
      edit_recipe_path(@recipe) => [ "Update Recipe", "Failed to update Recipe." ] }.each do |path, (button, message)|
      visit path
      submit_blank button
      assert_flash message
      assert_selector "#error_explanation"
    end

    visit units_path
    click_link "Create a new unit"
    within("#new_unit") { submit_blank "Save" }
    assert_text "Name can't be blank"
    visit units_path
    click_link "Edit g. unit"
    within("#edit_unit") { submit_blank "Save" }
    assert_text "Name can't be blank"

    visit feeds_path
    click_link "Edit News feed"
    submit_blank "Save"
    assert_text "Name can't be blank"
  end

  test "says what is wrong with an ingredient line" do
    sign_in_admin
    visit recipe_path(@recipe)

    within "#ingredients-list" do
      click_link "Edit this item"
      submit_blank "Update", field: "Quantity"
      assert_text "Quantity can't be blank"
    end

    visit recipe_path(@recipe)
    find("summary", text: "Add ingredient").click
    within("#new-ingredient") { submit_blank "Add", field: "Quantity" }
    assert_flash "Quantity can't be blank"
  end

  test "removes a deleted unit for good" do
    Unit.create!(name: "cup").destroy
    sign_in_admin
    visit deleted_units_path

    accept_confirm { click_button "Delete Now" }

    assert_flash "Unit was permanently deleted."
    assert_not Unit.unscoped.exists?(name: "cup")
  end

  test "deletes a user with their recipes, or one without any" do
    other = create_user(email: "idle@example.com", confirmed_at: Time.current)
    sign_in_admin

    visit manage_user_path(other)
    accept_confirm { click_button "Confirm Delete" }
    assert_flash "User idle@example.com deleted successfully."

    visit manage_user_path(@member)
    choose "strategy_delete"
    accept_confirm { click_button "Confirm Delete" }
    assert_flash "User member@example.com and 1 recipe permanently deleted."
    assert_not Recipe.unscoped.exists?(@recipe.id)
  end

  test "keeps one administrator" do
    sign_in_admin
    visit users_path
    within("#user_#{@admin.id}") { accept_confirm { click_button "Remove admin privileges" } }
    assert_flash "Cannot remove the last admin."

    visit manage_user_path(@admin)
    accept_confirm { click_button "Confirm Delete" }
    assert_flash "Cannot delete your own account"

    visit edit_user_registration_path
    accept_confirm { click_button "Cancel my account" }
    assert_flash "Cannot remove the last admin."
    assert_predicate @admin.reload, :admin?
  end

  test "keeps the account of someone who still has recipes" do
    @recipe.destroy
    sign_in_as @member
    visit edit_user_registration_path

    accept_confirm { click_button "Cancel my account" }

    assert_flash "Your account still has recipes. Ask an administrator to delete it."
    assert User.exists?(@member.id)
  end

  private

  def sign_in_with(email, password = TestFactory::PASSWORD)
    visit new_user_session_path
    fill_in "Email", with: email
    fill_in "Password", with: password
    click_button "Log in"
  end

  # Past the browser's own "required" check, so that the server answers.
  def submit_blank(button, field: "Name")
    find_field field, match: :first # wait for the form, which may load after a click
    execute_script "document.querySelectorAll('[required]').forEach(e => e.removeAttribute('required'))"
    fill_in field, with: "", match: :first
    click_button button
  end
end
