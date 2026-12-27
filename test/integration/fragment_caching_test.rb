# frozen_string_literal: true

require "test_helper"

# The list pages cache the part everybody sees (docs/CACHING.md). A cached part
# must follow every change it shows, and must never hold the buttons or tokens
# that depend on who is signed in.
class FragmentCachingTest < ActionDispatch::IntegrationTest
  setup do
    @store = ActiveSupport::Cache::MemoryStore.new
    @old_store = ActionController::Base.cache_store
    @old_caching = ActionController::Base.perform_caching
    ActionController::Base.cache_store = @store
    ActionController::Base.perform_caching = true

    @category = create_category(name: "Soups")
    @unit = Unit.create!(name: "gram")
    @ingredient = Ingredient.create!(name: "Leek")
    @owner = create_user(confirmed_at: Time.current)
    @recipe = create_recipe(user: @owner, category: @category, name: "Leek soup")
    @recipe.meals.create!(ingredient: @ingredient, unit: @unit, quantity: 1)
  end

  teardown do
    ActionController::Base.cache_store = @old_store
    ActionController::Base.perform_caching = @old_caching
  end

  test "the fragments are really cached" do
    get recipes_path
    get categories_path
    get ingredients_path

    assert_operator @store.instance_variable_get(:@data).size, :>=, 3
  end

  test "a renamed recipe shows its new name" do
    get recipes_path
    @recipe.update!(name: "Potato soup")
    get recipes_path

    assert_select ".card-header-title", text: /Potato soup/
    assert_select ".card-header-title", text: /Leek soup/, count: 0
  end

  test "a renamed category shows on the recipe cards and the category list" do
    get recipes_path
    get categories_path
    @category.update!(name: "Broths")
    get recipes_path
    assert_select ".card-content a", text: "Broths"
    get categories_path

    assert_select "td a", text: "Broths"
    assert_select "td a", text: "Soups", count: 0
  end

  test "a renamed ingredient shows on the ingredient list and the recipe card" do
    get ingredients_path
    get recipes_path
    @ingredient.update!(name: "Onion")
    get ingredients_path
    assert_select "summary strong", text: "Onion"
    get recipes_path

    assert_select ".card-content p[title=Onion]"
  end

  test "an added ingredient changes the count on the recipe card and the usage on the ingredient" do
    other = Ingredient.create!(name: "Carrot")
    get recipes_path
    get ingredients_path
    @recipe.meals.create!(ingredient: other, unit: @unit, quantity: 2)
    get recipes_path
    assert_select ".card-content .icon-text span", text: "2"
    get ingredients_path

    assert_select "summary", text: /Carrot\s+1/
  end

  test "a renamed recipe shows in the ingredient's list of recipes" do
    get ingredients_path
    @recipe.update!(name: "Potato soup")
    get ingredients_path

    assert_select "details", text: /Potato soup/
    assert_select "details", text: /Leek soup/, count: 0
  end

  test "a cached list loads neither the descriptions nor the recipes it does not show" do
    [ recipes_path, ingredients_path ].each do |path|
      get path
      loaded = queries { get path }.grep(/^SELECT "(action_text_rich_texts|users|meals)"/)
      assert_empty loaded, path
    end
  end

  test "an ingredient list that is not cached loads the recipes once for the whole page" do
    %w[Carrot Onion].each { |name| @recipe.meals.create!(ingredient: Ingredient.create!(name:), unit: @unit, quantity: 1) }

    loaded = queries { get ingredients_path }

    assert_select "details", { text: /Leek soup/, count: 3 }
    assert_equal 1, loaded.grep(/^SELECT "recipes"\.\*/).size
  end

  test "the buttons come from who is signed in, not from the cache" do
    sign_in @owner
    get recipes_path
    assert_select ".card-footer .button, .card-footer a", minimum: 1
    sign_out @owner

    get recipes_path
    assert_select ".card-footer", false
    assert_select "form[action='#{recipe_path(@recipe)}']", false
  end

  test "the admin buttons and their tokens are never in the cache" do
    ActionController::Base.allow_forgery_protection = true
    sign_in_admin
    get ingredients_path
    get categories_path
    @store.instance_variable_get(:@data).each_value do |entry|
      assert_no_match(/authenticity_token|csrf/, entry.value.to_s)
      assert_no_match(%r{/ingredients/\d+/edit|edit_category}, entry.value.to_s)
    end
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  private

  def queries
    list = []
    collect = ->(*, payload) { list << payload[:sql] }
    ActiveSupport::Notifications.subscribed(collect, "sql.active_record") { yield }
    list
  end
end
