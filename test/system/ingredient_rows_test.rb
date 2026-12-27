# frozen_string_literal: true

require "application_system_test_case"

class IngredientRowsTest < ApplicationSystemTestCase
  test "adds, changes and removes an ingredient on a recipe" do
    Unit.create!(name: "g.")
    Ingredient.create!(name: "Flour")
    sign_in_admin
    visit recipe_path(create_recipe)

    find("summary", text: "Add ingredient").click
    within "#new-ingredient" do
      fill_in "Quantity", with: "200"
      select "g.", from: "Unit"
      select "Flour", from: "Ingredient"
      click_button "Add"
    end
    assert_flash "Ingredient was successfully added to recipe."
    assert_selector "#ingredients-list", text: "200 g. Flour"

    # Editing happens in the row's frame, without leaving the page.
    within "#ingredients-list" do
      click_link "Edit this item"
      fill_in "Quantity", with: "250"
      click_button "Update"
    end
    assert_flash "Ingredient was successfully updated."
    assert_selector "#ingredients-list", text: "250 g. Flour"

    dismiss_confirm { within("#ingredients-list") { click_button "Delete this item" } }
    assert_selector "#ingredients-list", text: "Flour"

    accept_confirm { within("#ingredients-list") { click_button "Delete this item" } }
    assert_flash "Ingredient was successfully removed from recipe."
    assert_selector "#no-ingredients-message"
  end
end
