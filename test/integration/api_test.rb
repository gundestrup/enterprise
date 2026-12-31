# frozen_string_literal: true

require "test_helper"

class ApiTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user(confirmed_at: Time.current)
    @key = ApiKey.create!(name: "Script", user: @user)
    @soups = create_category(name: "Soups")
    @leek = Ingredient.create!(name: "Leek")
    @gram = Unit.create!(name: "gram")
    @soup = create_recipe(name: "Leek soup", user: @user, category: @soups, kcal: 250, time_prep: 5, description: "<p>Stir <b>well</b></p>")
    @soup.meals.create!(ingredient: @leek, unit: @gram, quantity: 1.5)
    @cake = create_recipe(name: "Apple cake", user: @user, category: create_category(name: "Cakes"))
  end

  test "lists recipes by name, without private details" do
    ask api_v1_recipes_path

    assert_response :ok
    assert_equal [ "Apple cake", "Leek soup" ], names
    assert_equal({ "page" => 1, "pages" => 1, "count" => 2 }, body.except("data"))
    assert_equal recipe_url(@soup), body["data"].last["url"]
    assert_no_match @user.email, response.body
    assert_nil response.headers["set-cookie"]
  end

  test "shows one recipe with its ingredients, by id or slug" do
    [ @soup.id, @soup.slug ].each do |id|
      ask api_v1_recipe_path(id)

      recipe = body["data"]
      assert_equal [ "Leek soup", "Soups", "Stir well", 5 ],
        [ recipe["name"], recipe["category"]["name"], recipe["description"], recipe["preparation_minutes"] ]
      assert_equal 250, recipe["nutrition"]["kcal"]
      assert_equal [ true, nil ], [ recipe.key?("servings"), recipe["servings"] ]
      assert_equal [ { "id" => @leek.id, "name" => "Leek", "quantity" => 1.5, "unit" => "gram" } ], recipe["ingredients"]
    end
  end

  test "searches, filters and pages" do
    ask api_v1_recipes_path(q: "leek")
    assert_equal [ "Leek soup" ], names

    ask api_v1_recipes_path(category: @soups.slug)
    assert_equal [ "Leek soup" ], names

    ask api_v1_recipes_path(limit: 1, page: 2)
    assert_equal [ "Leek soup" ], names
    assert_equal({ "page" => 2, "pages" => 2, "count" => 2 }, body.except("data"))

    ask api_v1_recipes_path(page: 9)
    assert_equal [ [], 9 ], [ names, body["page"] ]

    ask api_v1_recipes_path(limit: "all", page: "-1")
    assert_equal 1, names.size
  end

  test "lists categories, ingredients and units" do
    { api_v1_categories_path => %w[Cakes Soups], api_v1_ingredients_path => %w[Leek], api_v1_units_path => %w[gram] }.each do |path, expected|
      ask path
      assert_equal expected, names, path
    end
    Ingredient.create!(name: "Øl")
    ask api_v1_ingredients_path(q: "øL")
    assert_equal %w[Øl], names
    ask api_v1_category_path(@soups)
    assert_equal [ "Soups", 1 ], body["data"].values_at("name", "recipes_count")
    ask api_v1_ingredient_path(@leek)
    assert_equal "Leek", body["data"]["name"]
    ask api_v1_unit_path(@gram)
    assert_equal "gram", body["data"]["name"]
  end

  test "deleted records are not found" do
    @cake.destroy

    ask api_v1_recipes_path
    assert_equal [ "Leek soup" ], names
    [ api_v1_recipe_path(@cake.id), api_v1_recipes_path(category: "none") ].each do |path|
      ask path
      assert_response :not_found
      assert_equal({ "error" => "not_found" }, body)
    end
  end

  test "only a key in the header opens it" do
    sign_in @user
    [ {}, { "Authorization" => "Bearer wrong" }, { "Authorization" => @key.token }, { "X-API-Key" => @key.token } ].each do |headers|
      get api_v1_recipes_path(token: @key.token, api_key: @key.token), headers: headers

      assert_response :unauthorized
      assert_equal({ "error" => "unauthorized" }, body)
      assert_equal "Bearer", response.headers["www-authenticate"]
    end
  end

  test "it only reads" do
    [ :post, :patch, :delete ].each do |verb|
      public_send(verb, "/api/v1/recipes/#{@soup.id}", headers: authorization, params: { recipe: { name: "Taken" } })
      assert_response :not_found
    end
    assert_equal "Leek soup", @soup.reload.name
  end

  test "allows 120 requests a minute from one address" do
    counting_requests do
      120.times { get api_v1_units_path }
      ask api_v1_units_path
      assert_response :too_many_requests
      assert_equal({ "error" => "too_many_requests" }, body)

      travel 61.seconds
      ask api_v1_units_path
      assert_response :ok
    end
  end

  test "a list makes the same number of queries for any number of recipes" do
    ask api_v1_recipes_path # the first request notes that the key was used
    few = count_queries { ask api_v1_recipes_path }
    5.times { create_recipe(user: @user, category: create_category) }

    assert_equal few, count_queries { ask api_v1_recipes_path }
  end

  private

  def ask(path) = get(path, headers: authorization)
  def authorization = { "Authorization" => "Bearer #{@key.token}" }
  def body = response.parsed_body
  def names = body["data"].pluck("name")

  def count_queries(&)
    count = 0
    ActiveSupport::Notifications.subscribed(->(*) { count += 1 }, "sql.active_record", &)
    count
  end
end
