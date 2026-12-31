# frozen_string_literal: true

require "application_system_test_case"

class IngredientsTest < ApplicationSystemTestCase
  test "adds, edits, deletes, restores and removes an ingredient" do
    sign_in_admin
    visit ingredients_path

    click_link "Create a new ingredient"
    fill_in "Name", with: "Leek"
    fill_in "Weight", with: "90"
    fill_in_rich_textarea "ingredient_description", with: "A mild onion"
    click_button "Create Ingredient"
    assert_flash "Ingredient was successfully created."
    assert_text "A mild onion"

    visit ingredients_path
    find("summary", text: "Leek").click
    click_link "Edit this item"
    assert_selector "trix-editor", text: "A mild onion"
    fill_in "Name", with: "Spring leek"
    click_button "Update Ingredient"
    assert_flash "Ingredient was successfully updated."
    assert_selector "h1", text: "Spring leek"

    visit ingredients_path
    find("summary", text: "Spring leek").click
    accept_confirm { click_button "Delete this item" }
    assert_flash "Ingredient was successfully deleted."
    assert_no_selector "#ingredients-list", text: "Spring leek"

    click_link "View deleted ingredients"
    accept_confirm { click_button "Restore" }
    assert_flash "Ingredient was successfully restored."
    assert_text "No deleted ingredients found."

    visit ingredients_path
    find("summary", text: "Spring leek").click
    accept_confirm { click_button "Delete this item" }
    assert_flash "Ingredient was successfully deleted."
    assert_no_selector "#ingredients-list", text: "Spring leek"
    click_link "View deleted ingredients"
    accept_confirm { click_button "Delete Now" }
    assert_flash "Ingredient was permanently deleted."
    assert_text "No deleted ingredients found."
    assert_not Ingredient.unscoped.exists?(name: "Spring leek")
  end

  test "approves an ingredient that a user added" do
    sign_in_admin
    Ingredient.create!(name: "Sumac", approved: false)

    visit ingredients_path
    click_link "Ingredients added by users"
    click_button "Approve Sumac"

    assert_flash "Ingredient was approved."
    assert_text "Nothing is waiting for approval."
  end
end
