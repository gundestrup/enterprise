# frozen_string_literal: true

require "application_system_test_case"

class DeleteAndRestoreTest < ApplicationSystemTestCase
  test "asks before deleting a recipe, and brings it back" do
    sign_in_admin
    recipe = create_recipe(name: "Leek soup")
    visit recipe_path(recipe)

    dismiss_confirm { click_button "Delete this item" }
    assert_selector "h1", text: "Leek soup"

    accept_confirm { click_button "Delete this item" }
    assert_flash "Recipe was successfully deleted."
    assert_current_path recipes_path
    assert_no_link "Leek soup"

    visit deleted_recipes_path
    accept_confirm { click_button "Restore" }
    assert_flash "Recipe was successfully restored."
    assert_text "No deleted recipes found."

    visit recipes_path
    assert_link "Leek soup"
  end
end
