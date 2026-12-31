# frozen_string_literal: true

require "test_helper"

class RecipesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user(confirmed_at: Time.current)
    @category = create_category
    @recipe = create_recipe(user: @member, category: @category, name: "Leek soup")
  end

  test "lists and shows recipes to visitors" do
    get root_path
    assert_select "a[href=?]", recipe_path(@recipe)

    get recipe_path(@recipe)
    assert_select "h1", /Leek soup/
    assert_select "a[href=?]", edit_recipe_path(@recipe), 0
  end

  test "names the fat field the same on the form as on the recipe" do
    sign_in_admin

    get new_recipe_path
    assert_select "label[for=recipe_fe]", "Fat energy"

    get recipe_path(create_recipe)
    assert_select "th", /Fat energy/
  end

  test "lets a member write and change their own recipe" do
    sign_in @member

    get new_recipe_path
    assert_select "form[action=?]", recipes_path

    post recipes_path, params: { recipe: { name: "Pea soup", category_id: @category.id } }
    created = Recipe.find_by!(name: "Pea soup")
    assert_equal @member, created.user
    assert_redirected_with recipe_path(created), notice: "Recipe was successfully created."

    get edit_recipe_path(@recipe)
    assert_select "input[name='recipe[name]'][value=?]", "Leek soup"

    patch recipe_path(@recipe), params: { recipe: { name: "Better soup" } }
    assert_redirected_with recipe_path(@recipe.reload), notice: "Recipe was successfully updated."
    assert_equal "Better soup", @recipe.name
  end

  test "shows the form again when the recipe is invalid" do
    sign_in @member

    patch recipe_path(@recipe), params: { recipe: { name: "" } }

    assert_response :unprocessable_content
    assert_select "#error_explanation"
    assert_select "#flash .notification.is-danger", /Failed to update Recipe/
    assert_equal "Leek soup", @recipe.reload.name
  end

  test "refuses a name that is also a page" do
    sign_in @member

    assert_no_difference -> { Recipe.count } do
      post recipes_path, params: { recipe: { name: "Search", category_id: @category.id } }
    end

    assert_response :unprocessable_content
    assert_select "#error_explanation li", "Name is reserved"
  end

  test "lets a refused new name be corrected" do
    sign_in @member

    patch recipe_path(@recipe), params: { recipe: { name: "Deleted" } }
    assert_response :unprocessable_content
    assert_select "form[action=?]", "/recipes/leek-soup"

    patch "/recipes/leek-soup", params: { recipe: { name: "Rødgrød" } }
    assert_redirected_with "/recipes/roedgroed", notice: "Recipe was successfully updated."
  end

  test "refuses numbers that make no sense, and shows the form again" do
    sign_in @member

    wrong = { kj: "9" * 25, kcal: "-5", fe: "lots", time_prep: "-10", time_work: "1.5", servings: "0" }
    I18n.available_locales.product(wrong.to_a).each do |locale, (field, value)|
      patch recipe_path(@recipe), params: { recipe: { field => value } }, headers: { "Accept-Language" => locale.to_s }

      assert_response :unprocessable_content, "#{locale} #{field}"
      assert_select "#error_explanation li", { count: 1 }, "#{locale} #{field}"
      assert_nil @recipe.reload[field]
    end

    patch recipe_path(@recipe), params: { recipe: { kj: "1200", time_prep: "0", kcal: "", servings: "4" } }
    assert_equal [ 1200, 0, nil, 4 ], @recipe.reload.values_at(:kj, :time_prep, :kcal, :servings)

    get recipe_path(@recipe)
    assert_select "[data-controller=servings][data-servings-base-value='4'] input#servings-count[value='4']"
  end

  test "soft deletes from the recipe's page and goes to the list" do
    sign_in @member

    delete recipe_path(@recipe), headers: { "Referer" => recipe_url(@recipe) }

    assert_redirected_with recipes_path, notice: "Recipe was successfully deleted."
    assert Recipe.unscoped.find(@recipe.id).deleted?
  end

  test "stays on the profile page after deleting from there" do
    sign_in @member

    delete recipe_path(@recipe), headers: { "Referer" => user_url(@member) }

    assert_redirected_to user_url(@member)
  end

  test "lets an admin restore a deleted recipe" do
    @recipe.soft_delete
    sign_in_admin

    get deleted_recipes_path
    assert_select "form[action=?]", restore_recipe_path(@recipe)

    patch restore_recipe_path(@recipe)
    assert_redirected_with user_path(@member), notice: "Recipe was successfully restored."
    assert_not @recipe.reload.deleted?
  end

  test "removes a deleted recipe and its ingredient rows for good" do
    ingredient = Ingredient.create!(name: "Leek")
    @recipe.meals.create!(ingredient:, unit: Unit.create!(name: "gram"), quantity: 1)
    @recipe.soft_delete
    sign_in_admin

    delete recipe_path(@recipe, permanent: true)

    assert_redirected_with deleted_recipes_path, notice: "Recipe was permanently deleted."
    assert_not Recipe.unscoped.exists?(@recipe.id)
    assert_empty Meal.unscoped.where(recipe_id: @recipe.id)
    assert_equal 0, ingredient.reload.recipes_count
  end

  test "ignores the permanent flag on a page view" do
    get recipe_path(@recipe, permanent: true)

    assert_select "h1", /Leek soup/
  end

  test "searches names and pages every match" do
    13.times { |i| create_recipe(name: "Findme #{i}", category: @category) }

    get search_recipes_path(term: "findme", page: 2)

    assert_select "#recipes-panel a", text: /\AFindme/, count: 1
    assert_select "#recipes-panel a", text: "Leek soup", count: 0
  end

  test "finds Danish words in the name or description, in any case" do
    create_recipe(name: "Øllebrød", category: @category, description: "Med RUGBRØD")

    %w[øllebrød rugbrød].each do |term|
      get search_recipes_path(term:)

      assert_select "#recipes-panel a", text: "Øllebrød"
    end
  end

  test "offers a better spelling when a search finds nothing" do
    get search_recipes_path(term: "leak")
    assert_select "[role=status] a[href=?]", search_recipes_path(term: "leek"), "leek"

    get search_recipes_path(term: "leek")
    assert_select "[role=status]", false
  end

  test "keeps the search index up to date" do
    recipe = create_recipe(name: "Chokoladekage", category: @category, description: "<div>Med <strong>æbler</strong></div>")

    assert_equal [ recipe ], Recipe.search("kage ÆBLER").to_a
    assert_empty Recipe.search("strong")
    assert_empty Recipe.search("kage NOT")

    recipe.update!(description: "<div>Med pærer</div>")
    assert_empty Recipe.search("æbler")
    assert_equal [ recipe ], Recipe.search("pærer").to_a

    recipe.destroy
    assert_empty Recipe.search("pærer")
    recipe.restore
    assert_equal [ recipe ], Recipe.search("pærer").to_a

    recipe.permanent_delete
    rows = Recipe.connection.select_value("SELECT COUNT(*) FROM recipe_search_index WHERE rowid = #{recipe.id.to_i}")
    assert_equal 0, rows
  end

  test "finds recipes by their ingredients, also after those change" do
    unit = Unit.create!(name: "g.")
    leek = Ingredient.create!(name: "Porre")
    egg = Ingredient.create!(name: "Æg")

    meal = @recipe.meals.create!(ingredient: leek, unit:, quantity: 1)
    @recipe.meals.create!(ingredient: egg, unit:, quantity: 2)
    assert_equal [ @recipe ], Recipe.search("porre").to_a
    assert_equal [ @recipe ], Recipe.search("leek porre").to_a
    assert_equal [ @recipe ], Recipe.search("æg").to_a

    leek.update!(name: "Forårsløg")
    assert_empty Recipe.search("porre")
    assert_equal [ @recipe ], Recipe.search("løg").to_a

    egg.destroy
    assert_empty Recipe.search("æg")
    egg.restore
    assert_equal [ @recipe ], Recipe.search("æg").to_a

    meal.destroy
    assert_empty Recipe.search("løg")
  end

  test "sends an empty search to the recipe list" do
    get search_recipes_path(term: "")

    assert_redirected_to recipes_path
  end

  test "empties the results when the field is emptied while typing" do
    get search_recipes_path(term: ""), headers: { "Turbo-Frame" => "search_results" }

    assert_response :success
    assert_select "turbo-frame#search_results"
    assert_select "[role=tab]", count: 0
  end
end
