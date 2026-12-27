# frozen_string_literal: true

require "test_helper"

class MealsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user(confirmed_at: Time.current)
    @recipe = create_recipe(user: @member)
    @unit = Unit.create!(name: "gram")
    @ingredient = Ingredient.create!(name: "Leek")
    @meal = @recipe.meals.create!(ingredient: @ingredient, unit: @unit, quantity: 2)
    sign_in @member
  end

  test "edits a row in place and can cancel back to the recipe" do
    get edit_recipe_meal_path(@recipe, @meal)

    assert_select "turbo-frame#meal_#{@meal.id} form[action=?]", recipe_meal_path(@recipe, @meal)
    assert_select "turbo-frame a.button[href=?]", recipe_path(@recipe)
  end

  test "changes the amount and ignores a field that a row does not have" do
    patch recipe_meal_path(@recipe, @meal), params: { meal: { quantity: 3, note: "x" } }

    assert_redirected_with recipe_path(@recipe), notice: "Ingredient was successfully updated."
    assert_equal "3.0", @meal.reload.quantity
  end

  test "removes the only ingredient and adds it again" do
    delete recipe_meal_path(@recipe, @meal)
    assert_redirected_with recipe_path(@recipe), notice: "Ingredient was successfully removed from recipe."
    assert_select "#no-ingredients-message"

    post recipe_meals_path(@recipe), params: { meal: { ingredient_id: @ingredient.id, unit_id: @unit.id, quantity: 1 } }
    assert_redirected_with recipe_path(@recipe), notice: "Ingredient was successfully added to recipe."
    assert_select "#ingredients-list turbo-frame", 1
  end

  test "says why an ingredient cannot be added twice" do
    post recipe_meals_path(@recipe), params: { meal: { ingredient_id: @ingredient.id, unit_id: @unit.id, quantity: 1 } }

    assert_redirected_with recipe_path(@recipe), alert: "is already added to this recipe"
    assert_equal 1, @recipe.meals.count
  end

  test "never creates or moves a row on another recipe" do
    other = create_recipe
    onion = Ingredient.create!(name: "Onion")

    post recipe_meals_path(@recipe), params: { meal: { recipe_id: other.id, ingredient_id: onion.id, unit_id: @unit.id, quantity: 1 } }
    patch recipe_meal_path(@recipe, @meal), params: { meal: { recipe_id: other.id, quantity: 4 } }

    assert_empty Meal.where(recipe_id: other.id)
    assert_equal @recipe.id, @meal.reload.recipe_id
  end

  test "keeps the recipe findable by the ingredients added on its page" do
    ingredient = Ingredient.create!(name: "Fennikel")
    unit = Unit.create!(name: "bunch")

    post recipe_meals_path(@recipe), params: { meal: { ingredient_id: ingredient.id, unit_id: unit.id, quantity: 1 } }
    assert_equal [ @recipe ], Recipe.search("fennikel").to_a

    delete recipe_meal_path(@recipe, @recipe.meals.find_by!(ingredient:))
    assert_empty Recipe.search("fennikel")
  end
end
