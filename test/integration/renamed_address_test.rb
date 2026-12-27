# frozen_string_literal: true

require "test_helper"

# A link from before a rename still leads to the record.
class RenamedAddressTest < ActionDispatch::IntegrationTest
  setup do
    @category = create_category(name: "Soups")
    @records = {
      create_recipe(name: "Leek soup", category: @category) => "Potato soup",
      @category => "Broths",
      Ingredient.create!(name: "Leek") => "Onion",
      Unit.create!(name: "gram") => "kilo"
    }
  end

  test "an old address leads to the current one, for every kind of page" do
    @records.each do |record, name|
      old = polymorphic_path(record)
      record.update!(name:)
      assert_not_equal old, polymorphic_path(record)

      get old

      assert_response :moved_permanently, old
      assert_redirected_to polymorphic_path(record)
      follow_redirect!
      assert_select "h1", /#{name}/
    end
  end

  test "works for a record that was stored without a history, as imported ones are" do
    FriendlyId::Slug.delete_all
    recipe = @records.keys.first

    recipe.update!(name: "Potato soup")
    recipe.update!(name: "Onion soup")

    %w[leek-soup potato-soup].each do |slug|
      get recipe_path(slug)
      assert_redirected_to recipe_path("onion-soup")
    end
  end

  test "a browser may not keep the redirect, since the old name can come back" do
    recipe = @records.keys.first
    old = recipe_path(recipe)
    recipe.update!(name: "Potato soup")

    get old
    assert_match(/max-age=0|no-cache/, response.headers["Cache-Control"])

    recipe.update!(name: "Leek soup")
    get old
    assert_response :success
    get recipe_path("potato-soup")
    assert_redirected_to old
  end

  test "a new record never takes over an address, old or current" do
    FriendlyId::Slug.delete_all
    recipe = @records.keys.first
    same_slug = create_recipe(name: "Leek soup!", category: @category)
    assert_match(/\Aleek-soup-.+/, same_slug.slug)

    recipe.update!(name: "Potato soup")
    create_recipe(name: "Leek soup", category: @category)

    get recipe_path("leek-soup")
    assert_redirected_to recipe_path(recipe)
  end

  test "the old address of a deleted record is not found, and goes with the record" do
    recipe = @records.keys.first
    old = recipe_path(recipe)
    recipe.update!(name: "Potato soup")
    recipe.destroy

    get old
    assert_response :not_found

    recipe.permanent_delete
    assert_empty FriendlyId::Slug.where(sluggable_type: "Recipe", sluggable_id: recipe.id)
  end
end
