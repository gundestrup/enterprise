# frozen_string_literal: true

require "test_helper"

class Admin::CleanupTest < ActiveSupport::TestCase
  test "counts what it removes and keeps recent deletions" do
    old = create_category(name: "Old")
    recent = create_category(name: "Recent")
    old.update_columns(deleted_at: 31.days.ago)
    recent.update_columns(deleted_at: 29.days.ago)

    assert_equal({ recipes: 0, ingredients: 0, categories: 1, units: 0, users: 0, errors: 0 }, Admin::Cleanup.call)
    assert_not Category.unscoped.exists?(old.id)
    assert Category.unscoped.exists?(recent.id)
  end

  test "gives SQLite statistics that make a list use the index it is sorted by" do
    category = create_category
    user = create_user
    5.times { |number| create_recipe(user:, category:, name: "Recipe #{number}") }
    list = Recipe.order(created_at: :desc).limit(3)
    assert_no_match "index_recipes_on_created_at", list.explain.inspect

    Admin::Cleanup.call

    assert_match "index_recipes_on_created_at", list.explain.inspect
  end
end
