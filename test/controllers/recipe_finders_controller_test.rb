# frozen_string_literal: true

require "test_helper"

class RecipeFindersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @vodka = Ingredient.create!(name: "Vodka")
    @juice = Ingredient.create!(name: "Appelsin juice")
    recipe = create_recipe(name: "Screwdriver")
    recipe.meals.create!(ingredient: @vodka, unit: Unit.create!(name: "cl."), quantity: 4)
  end

  test "a visitor adds an ingredient and gets the address of the search" do
    get find_recipes_path(ingredient: " vodka ", role: "must")
    assert_redirected_to find_recipes_path(must: [ "vodka" ])

    follow_redirect!
    assert_select "#found-recipes li a", "Screwdriver"
    assert_select "input[type=hidden][name='must[]'][value=vodka]"
  end

  test "choosing an ingredient again moves it to the other role" do
    get find_recipes_path(must: [ "vodka" ], ingredient: "Vodka", role: "avoid")

    assert_redirected_to find_recipes_path(avoid: [ "vodka" ])
  end

  test "suggests names for a part of one, and says when there is none" do
    get find_recipes_path(ingredient: "juice", role: "want")
    assert_select "[role=status] strong", "Appelsin juice"
    assert_select "[role=status] a[aria-label='Nice to have: Appelsin juice']"

    get find_recipes_path(ingredient: "vodak", role: "want")
    assert_select "[role=status] strong", "Vodka"

    get find_recipes_path(ingredient: "zzz", role: "want")
    assert_select "[role=status]", text: /No ingredient is called "zzz"/
  end

  test "pages the result and copes with strange parameters" do
    cl = Unit.find_by!(name: "cl.")
    12.times { create_recipe.meals.create!(ingredient: @vodka, unit: cl, quantity: 1) }

    get find_recipes_path(must: [ "vodka" ], page: 2)
    assert_select "#found-recipes li", 1
    assert_select "#found-recipes[start='13']"

    get find_recipes_path(must: "vodka", avoid: { a: "b" }, category: [ "x" ], role: "nonsense", ingredient: "Vodka")
    assert_response :success
  end
end
