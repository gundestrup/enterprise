# frozen_string_literal: true

require "test_helper"

class UnitsControllerTest < ActionDispatch::IntegrationTest
  setup { @unit = Unit.create!(name: "gram", description: "Weight") }

  test "lists and shows units to visitors" do
    get units_path
    assert_select "#units-list td", text: "gram"

    get unit_path(@unit)
    assert_select "h1", /gram/
    assert_select ".box", /Weight/
  end

  test "creates and renames a unit" do
    sign_in_admin

    get new_unit_path
    assert_select "turbo-frame#new_unit form[action=?]", units_path

    post units_path, params: { unit: { name: "litre" } }
    assert_redirected_with units_path, notice: "Unit was successfully created."

    get edit_unit_path(@unit)
    assert_select "turbo-frame#edit_unit input[name='unit[name]'][value=gram]"

    patch unit_path(@unit), params: { unit: { name: "kilogram" } }
    assert_redirected_with units_path, notice: "Unit was successfully updated."
    assert_equal "kilogram", @unit.reload.name
  end

  test "moves an unused unit to the deleted list and back" do
    sign_in_admin

    delete unit_path(@unit)
    assert_redirected_with units_path, notice: "Unit was successfully deleted."

    get deleted_units_path
    assert_select "form[action=?]", restore_unit_path(@unit)

    patch restore_unit_path(@unit)
    assert_redirected_with deleted_units_path, notice: "Unit was successfully restored."
    assert_not @unit.reload.deleted?
  end

  test "keeps a unit that a recipe uses" do
    create_recipe.meals.create!(ingredient: Ingredient.create!(name: "Leek"), unit: @unit, quantity: 1)
    sign_in_admin

    delete unit_path(@unit)

    assert_redirected_with units_path, alert: "Cannot delete unit with associated records."
    assert_not @unit.reload.deleted?
  end

  test "shows the last page when asked for one past the end" do
    12.times { |i| Unit.create!(name: "unit #{(97 + i).chr}") }

    get units_path(page: 9)

    assert_select "tbody tr", 1
  end

  test "keeps a deleted unit that a recipe still uses" do
    create_recipe.meals.create!(ingredient: Ingredient.create!(name: "Flour"), unit: @unit, quantity: 1)
    @unit.soft_delete
    sign_in_admin

    delete unit_path(@unit, permanent: true)

    assert_response :redirect
    assert_match "Cannot delete record because dependent meals exist", flash[:alert]
    assert Unit.unscoped.exists?(@unit.id)
  end

  test "refuses the name of a deleted unit, in any case" do
    @unit.soft_delete
    other = Unit.create!(name: "litre")
    sign_in_admin

    assert_no_difference -> { Unit.unscoped.count } do
      post units_path, params: { unit: { name: "Gram" } }
    end
    assert_response :unprocessable_content
    assert_select "#error_explanation", /Name has already been taken/

    patch unit_path(other), params: { unit: { name: "gram" } }
    assert_response :unprocessable_content
    assert_equal "litre", other.reload.name
  end

  test "finds nothing for a malformed search" do
    get units_path(search: { a: 1 })

    assert_response :success
    assert_select "#units-list td", text: "gram", count: 0
  end
end
