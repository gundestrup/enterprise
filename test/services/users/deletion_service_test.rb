# frozen_string_literal: true

require "test_helper"

class Users::DeletionServiceTest < ActiveSupport::TestCase
  setup do
    @admin = create_user(role: :admin, confirmed_at: Time.current)
    @user = create_user
  end

  test "rejects an invalid strategy" do
    assert_rejected service(strategy: "bogus"), "Invalid deletion strategy: bogus"
  end

  test "deletes a user without recipes" do
    deletion = service

    assert deletion.call
    assert_not User.exists?(@user.id)
    assert_equal "User #{@user.email} deleted successfully.", deletion.success_message
  end

  test "only an admin can delete users" do
    assert_rejected service(current_user: create_user), "Only admins can delete users"
    assert_rejected service(current_user: nil), "Only admins can delete users"
  end

  test "an admin cannot delete their own account" do
    assert_rejected service(user: @admin), "Cannot delete your own account"
  end

  test "the last admin cannot be deleted" do
    other = create_user(role: :admin)
    @admin.update_column(:role, User.roles[:standard]) # demoted since they loaded the page
    @admin.role = :admin

    assert_rejected service(user: other), "Cannot delete the last admin user"
  end

  test "recipes block a plain delete, also soft-deleted ones" do
    create_recipe(user: @user).soft_delete

    assert_rejected service, "User has recipes. Choose reassign or delete_recipes strategy."
  end

  test "a recipe added after the check still blocks the delete" do
    deletion = service
    create_recipe(user: @user)

    assert_not deletion.call
    assert_match "Cannot delete", deletion.errors.to_sentence
    assert User.exists?(@user.id)
  end

  test "reassigning needs another existing user" do
    create_recipe(user: @user)

    assert_rejected service(strategy: "reassign"), "Reassignment target user is required"
    assert_rejected service(strategy: "reassign", reassign_to_user_id: 0), "Reassignment target user not found"
    assert_rejected service(strategy: "reassign", reassign_to_user_id: @user.id),
      "Cannot reassign recipes to the same user being deleted"
  end

  test "reassigning needs a target also when there are no recipes" do
    assert_rejected service(strategy: "reassign"), "Reassignment target user is required"
  end

  test "reassigning moves all recipes and their counts" do
    active = create_recipe(user: @user)
    removed = create_recipe(user: @user)
    removed.soft_delete
    target = create_user
    deletion = service(strategy: "reassign", reassign_to_user_id: target.id)

    assert deletion.call, deletion.errors.to_sentence
    assert_not User.exists?(@user.id)
    assert_equal [ target.id ], Recipe.unscoped.where(id: [ active.id, removed.id ]).distinct.pluck(:user_id)
    assert_equal [ 2, 1 ], target.reload.values_at(:recipes_count, :recipes_active_count)
    assert_equal "User #{@user.email} deleted. 2 recipes reassigned to #{target.email}.", deletion.success_message
  end

  test "deleting recipes removes them and their ingredient rows for good" do
    category = create_category
    recipe = create_recipe(user: @user, category: category)
    recipe.meals.create!(ingredient: Ingredient.create!(name: "Leek"), unit: Unit.create!(name: "gram"), quantity: 1)
    create_recipe(user: @user, category: category).soft_delete
    deletion = service(strategy: "delete_recipes")

    assert deletion.call, deletion.errors.to_sentence
    assert_not User.exists?(@user.id)
    assert_empty Recipe.unscoped.where(user_id: @user.id)
    assert_empty Meal.unscoped.where(recipe_id: recipe.id)
    assert_equal [ 0, 0 ], category.reload.values_at(:recipes_count, :recipes_active_count)
    assert_equal "User #{@user.email} and 2 recipes permanently deleted.", deletion.success_message
  end

  private

  def service(user: @user, current_user: @admin, **options)
    Users::DeletionService.new(user:, current_user:, **options)
  end

  def assert_rejected(deletion, message)
    assert_not deletion.call
    assert_includes deletion.errors, message
    assert User.exists?(deletion.user.id)
  end
end
