# frozen_string_literal: true

require "application_system_test_case"

class RichTextEditorTest < ApplicationSystemTestCase
  setup do
    create_category(name: "Soups")
    sign_in_admin
  end

  # The editor is loaded on demand, so arrive by clicking, as a person does.
  test "writes, formats and changes a recipe description" do
    click_link "Recipes"
    click_link "New Recipe"
    fill_in "Name", with: "Leek soup"
    select "Soups", from: "Category"
    assert_selector "trix-toolbar"
    find("[data-trix-attribute=bold]").click
    find("trix-editor").send_keys "Chop the leeks"
    click_button "Create Recipe"

    assert_selector ".trix-content strong", text: "Chop the leeks"

    click_link "Edit this item", match: :first
    assert_selector "trix-editor", text: "Chop the leeks"
    find("trix-editor").send_keys :end, " finely"
    click_button "Update Recipe"

    assert_selector ".trix-content", text: "Chop the leeks finely"
  end
end
