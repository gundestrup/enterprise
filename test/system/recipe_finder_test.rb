# frozen_string_literal: true

require "application_system_test_case"

class RecipeFinderTest < ApplicationSystemTestCase
  # Visitors can search, so nobody signs in.
  test "chooses ingredients and sees the best recipes first" do
    unit = Unit.create!(name: "cl.")
    vodka, juice, rum = %w[Vodka Juice Rum].map { Ingredient.create!(name: it) }
    { "Screwdriver" => [ vodka, juice ], "Royal" => [ vodka, juice, rum ], "Shot" => [ vodka ] }.each do |name, parts|
      recipe = create_recipe(name:)
      parts.each { recipe.meals.create!(ingredient: it, unit:, quantity: 1) }
    end

    visit recipes_path
    click_link "Find by ingredients"
    assert_text "Add an ingredient to begin."
    fill_in "Ingredient", with: "Vodka"
    click_button "Must have"
    assert_link "Remove Vodka"
    fill_in "Ingredient", with: "jui"
    click_button "Nice to have"
    click_link "Nice to have: Juice"
    assert_selector "#found-recipes li:first-child", text: "Screwdriver"
    assert_selector "#found-recipes li:nth-child(2)", text: "You also need: Rum"

    fill_in "Ingredient", with: "Rum"
    click_button "Must not contain"
    assert_no_text "Royal"

    click_link "Remove Vodka"
    click_link "Remove Juice"
    assert_link "Remove Rum"
    assert_selector "#found-recipes li", count: 2
  end
end
