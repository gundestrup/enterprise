# frozen_string_literal: true

require "application_system_test_case"

class InlineFormsBrowserTest < ApplicationSystemTestCase
  test "adds and edits a unit inside the list page" do
    sign_in_admin
    visit units_path
    execute_script "window.stayed = true"

    click_link "Create a new unit"
    within "#new_unit" do
      fill_in "Name", with: "cup"
      click_button "Save"
    end
    assert_flash "Unit was successfully created."
    assert_selector "#units-list", text: "cup"

    click_link "Edit cup unit"
    within "#edit_unit" do
      fill_in "Name", with: "mug"
      click_button "Save"
    end
    assert_flash "Unit was successfully updated."
    assert_selector "#units-list", text: "mug"
    assert evaluate_script("window.stayed"), "the page was reloaded"
  end

  test "reorders feeds" do
    sign_in_admin
    %w[First Second].each { Feed.create!(name: it, description: it, link: "https://example.com/#{it}") }
    visit feeds_path

    find("h2", text: "Second").ancestor(".box").click_button("Move up")
    assert_flash "Feed position updated successfully."

    assert_text(/Second.*First/m)
  end
end
