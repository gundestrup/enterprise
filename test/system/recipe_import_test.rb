# frozen_string_literal: true

require "application_system_test_case"

class RecipeImportTest < ApplicationSystemTestCase
  setup do
    sign_in_as create_user(confirmed_at: Time.current)
    create_category(name: "Soups")
    Unit.create!(name: "dl.")
    Unit.create!(name: "stk.")
    Ingredient.create!(name: "Water")
  end

  test "pastes a recipe, checks it and saves it" do
    visit recipes_path
    click_link "Add a recipe from pasted text"
    fill_in "Recipe text", with: "Leek soup\n\nIngredients\n2 leeks\n5 dl cold water\n\nMethod\nBoil."
    click_button "Read recipe"

    # Nothing is saved until the lines are right.
    select "Soups", from: "Category"
    fill_in "Quantity, line 2", with: ""
    click_button "Save recipe"
    assert_flash "Failed to create Recipe."
    assert_field "Ingredient, line 2", with: "cold water"

    fill_in "Quantity, line 2", with: "7"

    # "cold water" is not known, and "Water" is not offered as if it were the same.
    # Searching for it finds it.
    assert_no_button "Water", exact: true
    fill_in "Ingredient, line 2", with: "wat"
    assert_text "Did you mean one of these?"
    assert_no_text "Known ingredient"
    assert_no_selector ".tag", text: "New ingredient"
    click_button "Water", exact: true
    assert_field "Ingredient, line 2", with: "Water"
    assert_text "Known ingredient"
    assert_no_button "Add as new ingredient, line 2"

    # "leeks" is new: it is only added when asked for.
    assert_text "No ingredient found."
    click_button "Add as new ingredient, line 1"
    assert_selector ".tag", text: "New ingredient"
    assert_no_text "No ingredient found."
    click_button "Save recipe"
    assert_flash "Recipe was successfully created. New ingredients: leeks."
    assert_text "Boil."
    assert_text "Water: 5 dl cold water"
    assert_equal 2, Recipe.find_by!(name: "Leek soup").meals.count
  end

  test "fetches a recipe from a link" do
    visit import_recipes_path
    fill_in "Link to the recipe", with: "http://localhost/admin"
    click_button "Fetch recipe"
    assert_flash "That address cannot be used."
    assert_field "Link to the recipe", with: "http://localhost/admin"

    with_page recipe_page(name: "Cold water", recipeIngredient: [ "2 dl water" ]) do
      fill_in "Link to the recipe", with: "https://example.com/water"
      click_button "Fetch recipe"
      assert_field "Name", with: "Cold water"
      assert_field "Ingredient, line 1", with: "Water"
    end
  end

  test "suggests a close spelling without choosing it" do
    visit import_recipes_path
    fill_in "Recipe text", with: "Soup\n\nIngredients\n2 dl watr"
    click_button "Read recipe"

    assert_text "Did you mean one of these?"
    assert_field "Ingredient, line 1", with: "watr"
    click_button "Water", exact: true
    assert_field "Ingredient, line 1", with: "Water"
    assert_text "Known ingredient"
  end
end
