# frozen_string_literal: true

require "test_helper"

class RecipeSpellingTest < ActiveSupport::TestCase
  setup do
    recipe = create_recipe(name: "Brun sauce")
    recipe.meals.create!(ingredient: Ingredient.create!(name: "Fløde, piske"), unit: Unit.create!(name: "dl."), quantity: 2)
  end

  test "swaps the unknown words for near ones" do
    assert_equal "fløde", RecipeSpelling.correct("flode")
    assert_equal "brun sauce", RecipeSpelling.correct("brun sauec")
    assert_equal "sauce", RecipeSpelling.correct("SUACE")
  end

  test "offers nothing when there is nothing better" do
    [ "sauce", "fløde", "zzzzzz", "flode zzzzzz", "", "  ", nil ].each do |term|
      assert_nil RecipeSpelling.correct(term), term.inspect
    end
  end

  test "does not take words from deleted recipes" do
    Recipe.find_by!(name: "Brun sauce").destroy

    assert_nil RecipeSpelling.correct("flode")
  end
end
