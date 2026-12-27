# frozen_string_literal: true

require "test_helper"

class MealTest < ActiveSupport::TestCase
  setup do
    @meal = Meal.new(recipe: create_recipe, ingredient: Ingredient.create!(name: "Leek"),
      unit: Unit.create!(name: "gram"), quantity: "1.239")
  end

  test "keeps two decimals of the amount" do
    @meal.save!

    assert_equal "1.24", @meal.reload.quantity # a text column
  end

  test "needs a positive amount below a million" do
    [ 0, -1, 1_000_000, "a lot" ].each do |quantity|
      @meal.quantity = quantity

      assert_not @meal.valid?, quantity.inspect
    end
  end
end
