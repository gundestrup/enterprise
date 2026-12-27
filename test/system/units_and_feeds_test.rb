# frozen_string_literal: true

require "application_system_test_case"

class UnitsAndFeedsTest < ApplicationSystemTestCase
  setup { sign_in_admin }

  test "deletes and restores a unit" do
    Unit.create!(name: "cup")
    visit units_path

    accept_confirm { click_button "Delete cup unit" }
    assert_flash "Unit was successfully deleted."
    assert_no_selector "#units-list", text: "cup"

    click_link "View deleted units"
    accept_confirm { click_button "Restore" }
    assert_flash "Unit was successfully restored."
    assert_text "No deleted units found."

    visit units_path
    assert_selector "#units-list", text: "cup"
  end

  test "adds, edits and deletes a feed" do
    visit feeds_path

    click_link "Create a new feed"
    fill_in "Name", with: "News"
    fill_in "Feed URL", with: "https://example.com/news"
    fill_in "Description", with: "All the news"
    click_button "Save"
    assert_flash "Feed was successfully created."
    assert_selector "h2", text: "News"

    click_link "Edit News feed"
    fill_in "Name", with: "Old news"
    click_button "Save"
    assert_flash "Feed was successfully updated."
    assert_selector "h2", text: "Old news"

    accept_confirm { click_button "Delete Old news feed" }
    assert_flash "Feed was successfully deleted."
    assert_no_selector "h2", text: "Old news"
  end
end
