# frozen_string_literal: true

require "test_helper"

class CategoriesControllerTest < ActionDispatch::IntegrationTest
  setup { @category = create_category(name: "Soups") }

  test "lists and shows categories to visitors" do
    create_recipe(category: @category, name: "Leek soup")

    get categories_path
    assert_select "#categories-list a", text: "Soups"

    get category_path(@category)
    assert_select "h1", /Soups/
    assert_select "body", /Leek soup/
  end

  test "offers the new and edit forms inside their frames" do
    sign_in_admin

    get new_category_path
    assert_select "turbo-frame#new_category form[action=?]", categories_path

    get edit_category_path(@category)
    assert_select "turbo-frame#edit_category input[name='category[name]'][value=Soups]"
  end

  test "creates and renames a category" do
    sign_in_admin

    post categories_path, params: { category: { name: "pies" } }
    assert_redirected_with categories_path, notice: "Category was successfully created."
    assert Category.exists?(name: "Pies")

    patch category_path(@category), params: { category: { name: "Stews" } }
    assert_redirected_with category_path(@category.reload), notice: "Category was successfully updated."
    assert_equal "Stews", @category.name
  end

  test "moves an empty category to the deleted list and back" do
    sign_in_admin

    delete category_path(@category)
    assert_redirected_with categories_path, notice: "Category was successfully deleted."
    assert Category.unscoped.find(@category.id).deleted?

    get deleted_categories_path
    assert_select "tr##{ActionView::RecordIdentifier.dom_id(@category)} form[action=?]", restore_category_path(@category)

    patch restore_category_path(@category), headers: { "Referer" => deleted_categories_url }
    assert_redirected_with deleted_categories_url, notice: "Category was successfully restored."
    assert_not @category.reload.deleted?
  end

  test "keeps a category that has recipes" do
    create_recipe(category: @category)
    sign_in_admin

    delete category_path(@category)

    assert_redirected_with categories_path, alert: "Cannot delete category with associated recipes."
    assert_not @category.reload.deleted?
  end

  test "returns to the same page of the list after deleting" do
    sign_in_admin
    list = categories_url(page: 2)

    delete category_path(@category), headers: { "Referer" => list }

    assert_redirected_to list
  end

  test "removes a deleted category for good" do
    @category.soft_delete
    sign_in_admin

    delete category_path(@category, permanent: true)

    assert_redirected_with deleted_categories_path, notice: "Category was permanently deleted."
    assert_not Category.unscoped.exists?(@category.id)
  end

  test "finds nothing for a malformed search" do
    create_category(name: "Stews")

    get categories_path(search: { a: 1 })

    assert_response :success
    assert_select "body", text: /Stews/, count: 0
  end
end
