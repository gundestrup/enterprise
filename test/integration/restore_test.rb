# frozen_string_literal: true

require "test_helper"

# A restored recipe must not point at a category or ingredient that is gone.
class RestoreTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_admin
    @category = create_category(name: "Soups")
    @ingredient = Ingredient.create!(name: "Leek")
    @recipe = create_recipe(category: @category, name: "Leek soup")
    @recipe.meals.create!(ingredient: @ingredient, unit: Unit.create!(name: "g."), quantity: 1)
    delete recipe_path(@recipe)
  end

  test "brings back the category and ingredients deleted after the recipe" do
    delete category_path(@category)
    delete ingredient_path(@ingredient)
    assert @category.reload.deleted?
    assert @ingredient.reload.deleted?

    patch restore_recipe_path(@recipe)

    assert_not @category.reload.deleted?
    assert_not @ingredient.reload.deleted?
    get root_path
    assert_select "a", "Soups"
    get recipe_path(@recipe)
    assert_select "#ingredients-list a", "Leek"
  end

  test "keeps an ingredient that a deleted recipe still needs from being removed for good" do
    delete ingredient_path(@ingredient)

    delete ingredient_path(@ingredient, permanent: true)

    assert_match "Cannot delete ingredient with associated recipes", flash[:alert]
    assert Ingredient.unscoped.exists?(@ingredient.id)
  end

  test "keeps a category that a deleted recipe still needs from being removed for good" do
    delete category_path(@category)

    delete category_path(@category, permanent: true)

    assert_match "deleted recipes still use it", flash[:alert]
    assert Category.unscoped.exists?(@category.id)
  end
end
