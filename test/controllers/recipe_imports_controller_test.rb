# frozen_string_literal: true

require "test_helper"

class RecipeImportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @member = create_user(confirmed_at: Time.current)
    sign_in @member
    @category = create_category
    @gram = Unit.create!(name: "g.")
    @dl = Unit.create!(name: "dl.")
    @milk = Ingredient.create!(name: "Mælk")
  end

  test "the review suggests known ingredients and marks new ones" do
    assert_no_difference [ "Recipe.count", "Ingredient.count" ] do
      post preview_import_recipes_path, params: { text: "Soup\nIngredients\n2 dl MÆLK\n100 g leek, chopped\nsalt" }
    end

    assert_response :success
    assert_select "input[name='recipe_import[name]'][value=Soup]"
    assert_select "input[name='recipe_import[rows][1][ingredient]'][value=Mælk]"
    assert_select "input[name='recipe_import[rows][2][ingredient]'][value=leek]"
    assert_select "input[type=checkbox][name='recipe_import[rows][1][use]'][checked]"
    assert_select "input[type=checkbox][name='recipe_import[rows][3][use]'][checked]", count: 0
    assert_select "[data-controller=ingredient-picker]", count: 2
    assert_select ".notification", text: /Not recognised: leek\./
  end

  test "reads the source of a page, and says when it has no recipe" do
    data = { "@type": "Recipe", name: "Cocoa", recipeIngredient: [ "2 dl mælk" ] }
    post preview_import_recipes_path, params: { text: %(<html><script type="application/ld+json">#{data.to_json}</script>) }
    assert_select "input[name='recipe_import[name]'][value=Cocoa]"
    assert_select "input[name='recipe_import[rows][1][ingredient]'][value=Mælk]"

    post preview_import_recipes_path, params: { text: "<html><body>Hello</body></html>" }
    assert_redirected_with import_recipes_path, alert: "No recipe was found in that page source."
  end

  test "reads the recipe behind a link" do
    with_page recipe_page(name: "Cocoa", recipeIngredient: [ "2 dl mælk" ], recipeYield: "4 personer") do
      post preview_import_recipes_path, params: { url: "https://example.com/cocoa" }
    end

    assert_response :success
    assert_select "input[name='recipe_import[name]'][value=Cocoa]"
    assert_select "input[name='recipe_import[servings]'][value='4']"
  end

  test "explains why a link did not work, and keeps it" do
    {
      RecipePage::AddressRefused => "That address cannot be used.",
      RecipePage::Error => "The page could not be fetched.",
      "<html>Hello</html>" => "No recipe was found on that page."
    }.each do |answer, message|
      with_page(answer) { post preview_import_recipes_path, params: { url: "https://example.com/x" } }

      assert_response :unprocessable_content
      assert_select "#flash .is-danger", text: /#{message}/
      assert_select "input[name=url][value='https://example.com/x']"
    end
  end

  test "limits how many links one user can have fetched, but not pasted text" do
    counting_requests do
      with_page recipe_page(name: "Cocoa", recipeIngredient: [ "milk" ]) do
        10.times { post preview_import_recipes_path, params: { url: "https://example.com/" } }
        assert_response :success
        post preview_import_recipes_path, params: { url: "https://example.com/" }
        assert_select "#flash .is-danger", text: /Too many links/

        post preview_import_recipes_path, params: { text: "Soup" }
        assert_response :success
      end
    end
  end

  test "asks for text again when there is none" do
    post preview_import_recipes_path, params: { text: " \n " }
    assert_redirected_to import_recipes_path

    get preview_import_recipes_path
    assert_redirected_to import_recipes_path
  end

  test "saves the recipe, its lines and the new ingredients" do
    assert_difference -> { Ingredient.count } => 1, -> { Meal.count } => 2 do
      import rows: [
        row("2", @dl, "mælk"),
        row("1,5", @gram, "Leek", line: "1,5 g leek, chopped", detail: "chopped", create: "1"),
        row("", nil, "salt", use: "0", line: "salt <to taste>")
      ]
    end

    recipe = Recipe.find_by!(name: "Soup")
    assert_redirected_with recipe_path(recipe),
      notice: "Recipe was successfully created. New ingredients: Leek."
    assert_equal @member, recipe.user
    assert_equal 6, recipe.servings
    assert_equal [ [ "Leek", 1.5 ], [ "Mælk", 2.0 ] ],
      recipe.meals.map { [ it.ingredient.name, it.quantity.to_f ] }.sort
    text = recipe.description.to_plain_text
    assert_includes text, "Boil."
    assert_includes text, "Notes on the ingredients:"
    assert_includes text, "Leek: chopped"
    assert_not_includes text, "1,5 g leek"
    assert_includes text, "salt <to taste>"
    assert_equal 1, @milk.reload.recipes_active_count
  end

  test "adds no ingredient that the user did not choose to add" do
    assert_no_difference [ "Recipe.unscoped.count", "Ingredient.unscoped.count" ] do
      import rows: [ row("2", @dl, "Leek") ]
    end

    assert_select "#error_explanation li", text: /\ALine 1, Leek: is not a known ingredient/
    assert_select "[data-controller=ingredient-picker]"
  end

  test "a member's new ingredient waits for approval, an administrator's does not" do
    import rows: [ row("2", @dl, "Leek", create: "1") ]
    assert_not Ingredient.find_by!(name: "Leek").approved?

    sign_in_admin
    post import_recipes_path, params: { recipe_import: { name: "Stew", category_id: @category.id,
      rows: { "1" => row("1", @dl, "Onion", create: "1") } } }
    assert Ingredient.find_by!(name: "Onion").approved?
  end

  test "keeps the original wording when the user picks another name" do
    changed = row("2", @dl, "Mælk", line: "2 dl frisk mælk").merge(read_as: "frisk mælk")
    same = row("1", @gram, "leek", line: "1 g Leek", create: "1").merge(read_as: "Leek")
    import rows: [ changed, same ]

    text = Recipe.find_by!(name: "Soup").description.to_plain_text
    assert_includes text, "Mælk: 2 dl frisk mælk"
    assert_not_includes text, "1 g Leek"
  end

  test "adds up an ingredient that is listed twice" do
    import rows: [ row("2", @dl, "Mælk"), row("1", @dl, "mælk") ]

    assert_equal [ 3.0 ], Recipe.find_by!(name: "Soup").meals.map { it.quantity.to_f }
  end

  test "refuses to add up a line without an amount" do
    assert_no_difference "Recipe.unscoped.count" do
      import rows: [ row("2", @dl, "Mælk"), row("", @dl, "mælk") ]
    end

    assert_select "#error_explanation li", text: "Line 2, mælk: has no quantity"
  end

  test "brings back a deleted ingredient instead of making another" do
    @milk.destroy

    assert_no_difference "Ingredient.unscoped.count" do
      import rows: [ row("2", @dl, "mælk") ]
    end
    assert_not @milk.reload.deleted?
  end

  test "saves nothing when a line is wrong" do
    assert_no_difference [ "Recipe.unscoped.count", "Ingredient.unscoped.count", "Meal.unscoped.count" ] do
      import rows: [ row("2", @dl, "Leek", create: "1"), row("", @dl, "Onion", create: "1"), row("1", nil, "Mælk"),
        row("1", @gram, "Leek") ]
    end

    assert_response :unprocessable_content
    assert_select "#error_explanation li", text: "Line 2, Onion: Quantity can't be blank"
    assert_select "#error_explanation li", text: /\ALine 3, Mælk: Unit/
    assert_select "#error_explanation li", text: "Line 4, Leek: is listed twice with different units"
    assert_select "#flash .is-danger", text: /Recipe/
    assert_select "input[name='recipe_import[rows][1][ingredient]'][value=Leek]"

    # Each wrong line says so, its field is marked and the first one gets the focus.
    assert_select "#import-line-1 .help.is-danger", false
    assert_select "#import-line-2 .help.is-danger", /remove the tick/
    assert_select "#import-line-2 input.is-danger[aria-invalid=true][autofocus][name$='[quantity]']"
    assert_select "#import-line-3 .select.is-danger select[aria-invalid=true]"
    assert_select "#import-line-4 .select.is-danger"
    assert_select "[autofocus]", 1
  end

  test "keeps the entries when the recipe itself is wrong" do
    create_recipe(name: "Soup")

    assert_no_difference "Recipe.count" do
      import rows: [ row("2", @dl, "Leek", create: "1") ]
    end

    assert_response :unprocessable_content
    assert_select "#error_explanation li", text: "Name has already been taken"
    assert_select "textarea[name='recipe_import[description]']", text: "Boil."
    assert_nil Ingredient.find_by(name: "Leek")
  end

  private

  def row(quantity, unit, ingredient, use: "1", line: "", detail: "", create: "0")
    { use:, quantity:, unit_id: unit&.id, ingredient:, line:, detail:, create: }
  end

  def import(rows:)
    post import_recipes_path, params: { recipe_import: {
      name: "Soup", category_id: @category.id, servings: "6", description: "Boil.",
      rows: rows.each.with_index(1).to_h { |row, number| [ number.to_s, row ] }
    } }
  end
end
