# frozen_string_literal: true

require "test_helper"

class SoftDeleteTest < ActiveSupport::TestCase
  test "soft delete and restore keep active counters in step" do
    recipe = create_recipe
    category = recipe.category
    user = recipe.user

    recipe.destroy
    assert_equal 0, category.reload.recipes_active_count
    assert_equal 0, user.reload.recipes_active_count
    assert_equal 1, category.recipes_count

    recipe.restore
    assert_equal 1, category.reload.recipes_active_count
    assert_equal 1, user.reload.recipes_active_count
  end
end

class IngredientCountTest < ActiveSupport::TestCase
  test "an ingredient counts only the recipes that are not deleted" do
    leek = Ingredient.create!(name: "Leek")
    unit = Unit.create!(name: "gram")
    kept, deleted = create_recipe, create_recipe
    [ kept, deleted ].each { it.meals.create!(ingredient: leek, unit:, quantity: 1) }
    assert_equal 2, leek.reload.recipes_active_count

    deleted.destroy
    assert_equal 1, leek.reload.recipes_active_count

    deleted.restore
    assert_equal 2, leek.reload.recipes_active_count
  end
end

class CounterRepairTest < ActiveSupport::TestCase
  test "counter repair restores drifted active counters" do
    recipe = create_recipe
    recipe.category.update_columns(recipes_active_count: 9)

    Admin::Maintenance.update_counters

    assert_equal 1, recipe.category.reload.recipes_active_count
  end
end
