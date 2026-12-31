# frozen_string_literal: true

require "test_helper"

class IngredientsControllerTest < ActionDispatch::IntegrationTest
  setup { @ingredient = Ingredient.create!(name: "Leek") }

  test "lists and shows ingredients to visitors" do
    get ingredients_path
    assert_select "body", /Leek/

    get ingredient_path(@ingredient)
    assert_select "body", /Leek/
    assert_select "a[href=?]", edit_ingredient_path(@ingredient), 0
  end

  test "creates and renames an ingredient" do
    sign_in_admin

    get new_ingredient_path
    assert_select "form[action=?]", ingredients_path

    post ingredients_path, params: { ingredient: { name: "Onion" } }
    assert_redirected_with ingredient_path(Ingredient.find_by!(name: "Onion")),
      notice: "Ingredient was successfully created."

    get edit_ingredient_path(@ingredient)
    assert_select "input[name='ingredient[name]'][value=Leek]"

    patch ingredient_path(@ingredient), params: { ingredient: { name: "Spring leek" } }
    assert_redirected_with ingredient_path(@ingredient.reload), notice: "Ingredient was successfully updated."
    assert_equal "Spring leek", @ingredient.name
  end

  # They are not columns, and an unknown one ends in an error page.
  test "ignores fields that an ingredient does not have" do
    sign_in_admin

    post ingredients_path, params: { ingredient: { name: "Onion", category: "x", allergens: "x" } }

    assert_redirected_to ingredient_path(Ingredient.find_by!(name: "Onion"))
  end

  test "goes to the list after deleting from the ingredient's own page" do
    sign_in_admin

    delete ingredient_path(@ingredient), headers: { "Referer" => ingredient_url(@ingredient) }

    assert_redirected_with ingredients_path, notice: "Ingredient was successfully deleted."
    assert Ingredient.unscoped.find(@ingredient.id).deleted?
  end

  test "restores a deleted ingredient" do
    @ingredient.soft_delete
    sign_in_admin

    get deleted_ingredients_path
    assert_select "form[action=?]", restore_ingredient_path(@ingredient)

    patch restore_ingredient_path(@ingredient)
    assert_redirected_with deleted_ingredients_path, notice: "Ingredient was successfully restored."
    assert_not @ingredient.reload.deleted?
  end

  test "keeps an ingredient that a recipe uses" do
    create_recipe.meals.create!(ingredient: @ingredient, unit: Unit.create!(name: "gram"), quantity: 1)
    sign_in_admin

    delete ingredient_path(@ingredient)

    assert_redirected_with ingredient_path(@ingredient), alert: "Cannot delete ingredient that is used in recipes."
    assert_not @ingredient.reload.deleted?
  end

  test "an administrator sees what waits for approval and approves it" do
    sign_in_admin
    ingredient = Ingredient.create!(name: "Sumac", approved: false)

    get ingredients_path
    assert_select "a[href='#{pending_ingredients_path}']", text: /Waiting for approval \(1\)/

    get pending_ingredients_path
    assert_select "tr", text: /Sumac/

    patch approve_ingredient_path(ingredient)
    assert_redirected_with pending_ingredients_path, notice: "Ingredient was approved."
    assert ingredient.reload.approved?

    get ingredients_path
    assert_select "a[href='#{pending_ingredients_path}']", count: 0
  end

  test "an administrator marks a basic ingredient" do
    sign_in_admin
    ingredient = Ingredient.create!(name: "Pepper")

    patch ingredient_path(ingredient), params: { ingredient: { basic: "1" } }

    assert ingredient.reload.basic?
  end

  test "anyone gets suggestions of names, without the deleted ones" do
    Ingredient.create!(name: "Hvedemel")
    Ingredient.create!(name: "Hvedemel, gammel").destroy

    get similar_ingredients_path(name: "hvedmel")

    assert_equal [ "Hvedemel" ], response.parsed_body
  end
end
