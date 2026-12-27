# frozen_string_literal: true

require "application_system_test_case"

class MenusTest < ApplicationSystemTestCase
  test "cycles the colour theme and remembers it" do
    visit root_path
    execute_script "localStorage.setItem('theme', 'light')"
    visit root_path

    click_button "Toggle dark mode"
    assert_selector "html[data-theme=dark]"
    click_button "Toggle LCARS mode"
    assert_selector "html[data-theme=lcars]"

    visit categories_path
    assert_selector "html[data-theme=lcars]"
    execute_script "localStorage.clear()"
  end

  test "opens the user menu and closes a message" do
    sign_in_through_form create_user(role: :admin, confirmed_at: Time.current)
    assert_text "Signed in successfully."
    find("#flash .delete").click
    assert_no_text "Signed in successfully."

    assert_no_link "My Profile"
    find("#user-menu-button").click
    click_link "My Profile"
    assert_selector "h1", text: "User Profile"
  end

  test "opens the menu on a phone" do
    page.current_window.resize_to(400, 800)
    visit root_path

    assert_no_link "Categories"
    click_button "Open main menu"
    click_link "Categories"
    assert_selector "h1", text: "Categories"
  ensure
    page.current_window.resize_to(1280, 900)
  end

  test "switches between the search result tabs" do
    recipe = create_recipe(name: "Leek soup")
    recipe.meals.create!(ingredient: Ingredient.create!(name: "Leek"), unit: Unit.create!(name: "g."), quantity: 1)

    visit search_recipes_path(term: "leek")
    assert_link "Leek soup"

    find("[role=tab]", text: "Ingredients").click
    assert_no_link "Leek soup"
    assert_link "Leek"
  end
end
