# frozen_string_literal: true

require "application_system_test_case"

class CategoriesTest < ApplicationSystemTestCase
  test "adds, edits, deletes, restores and removes a category" do
    sign_in_admin
    visit categories_path

    click_link "Create a new category"
    within "#new_category" do
      click_link "Cancel action"
    end
    assert_no_field "Category Name"

    click_link "Create a new category"
    fill_in "Category Name", with: "Soups"
    click_button "Save"
    assert_flash "Category was successfully created."
    assert_selector "#categories-list", text: "Soups"

    click_link "Edit Soups category"
    within "#edit_category" do
      fill_in "Category Name", with: "Stews"
      click_button "Save"
    end
    # Unlike a unit, a saved category opens its own page.
    assert_selector "h1", text: "Stews"
    assert_flash "Category was successfully updated."

    visit categories_path
    accept_confirm { click_button "Delete Stews category" }
    assert_flash "Category was successfully deleted."
    assert_no_selector "#categories-list", text: "Stews"

    click_link "View deleted categories"
    accept_confirm { click_button "Restore" }
    assert_flash "Category was successfully restored."
    assert_text "No deleted categories found."

    visit categories_path
    accept_confirm { click_button "Delete Stews category" }
    assert_flash "Category was successfully deleted."
    assert_no_selector "#categories-list", text: "Stews"
    click_link "View deleted categories"
    accept_confirm { click_button "Delete Now" }
    assert_flash "Category was permanently deleted."
    assert_text "No deleted categories found."
    assert_not Category.unscoped.exists?(name: "Stews")
  end
end
