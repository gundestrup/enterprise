# frozen_string_literal: true

require "test_helper"

class RecipeFinderTest < ActiveSupport::TestCase
  setup do
    @unit = Unit.create!(name: "cl.")
    @drinks = create_category(name: "Drinks")
    @food = create_category(name: "Food")
    @vodka, @juice, @gin, @rum = %w[Vodka Juice Gin Rum].map { Ingredient.create!(name: it) }
    @ice = Ingredient.create!(name: "Is", basic: true)

    recipe("Screwdriver", @vodka, @juice, @ice)
    recipe("Vodka juice royal", @vodka, @juice, @rum)
    recipe("Gin fizz", @gin, @juice)
    recipe("Juice cake", @juice, category: @food)
  end

  test "most chosen ingredients first, then the fewest others, without basics" do
    matches = RecipeFinder.new({ want: [ @vodka.slug, @juice.slug ] }).matches

    assert_equal [ "Screwdriver", "Vodka juice royal", "Juice cake", "Gin fizz" ], matches.map { it.recipe.name }
    assert_equal [ %w[Juice Vodka], [] ], [ matches.first.has, matches.first.needs ]
    assert_equal [ "Rum" ], matches.second.needs
  end

  test "must have, must not have and category" do
    assert_equal [ "Screwdriver", "Vodka juice royal" ], names(must: [ @vodka.slug ])
    assert_equal [ "Screwdriver" ], names(must: [ @vodka.slug ], avoid: [ @rum.slug ])
    assert_equal [ "Juice cake", "Screwdriver", "Gin fizz", "Vodka juice royal" ].sort,
      names(want: [ @juice.slug ]).sort
    assert_equal [ "Juice cake" ], RecipeFinder.new({ want: [ @juice.slug ] }, category: @food.slug).matches.map { it.recipe.name }
  end

  test "only ingredients to avoid lists everything without them" do
    assert_equal [ "Juice cake", "Screwdriver" ], names(avoid: [ @gin.slug, @rum.slug ])
  end

  test "shows nothing before a choice, and skips unknown or repeated ones" do
    assert_empty RecipeFinder.new({}).matches
    assert_empty RecipeFinder.new({ must: [ "no-such-thing", { evil: 1 } ] }).matches

    finder = RecipeFinder.new({ must: [ @gin.slug ], avoid: [ @gin.slug ] })
    assert_equal [ "Gin fizz" ], finder.matches.map { it.recipe.name }
    assert_equal({ must: [ "gin" ] }, finder.to_params)
  end

  test "leaves out deleted recipes and ingredient lines" do
    Recipe.find_by!(name: "Screwdriver").destroy
    Recipe.find_by!(name: "Gin fizz").meals.find_by!(ingredient: @juice).destroy

    assert_equal [ "Juice cake", "Vodka juice royal" ], names(want: [ @juice.slug ])
  end

  private

  def recipe(name, *ingredients, category: @drinks)
    recipe = create_recipe(name:, category:)
    ingredients.each { recipe.meals.create!(ingredient: it, unit: @unit, quantity: 1) }
  end

  def names(**chosen)
    RecipeFinder.new(chosen).matches.map { it.recipe.name }
  end
end
