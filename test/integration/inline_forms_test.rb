# frozen_string_literal: true

require "test_helper"

# An invalid inline form must redraw only its own frame and show a message.
class InlineFormsTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "new and edit forms for categories, units and feeds" do
    category = create_category
    unit = Unit.create!(name: "gram")
    feed = Feed.create!(name: "News", link: "https://example.com/feed", description: "Feed")

    {
      "new_category" => [ :post, categories_path, :category ],
      "edit_category" => [ :patch, category_path(category), :category ],
      "new_unit" => [ :post, units_path, :unit ],
      "edit_unit" => [ :patch, unit_path(unit), :unit ],
      "edit_feed_frame" => [ :post, feeds_path, :feed ],
      "feed_#{feed.id}" => [ :patch, feed_path(feed), :feed ]
    }.each do |frame, (verb, path, key)|
      public_send(verb, path, params: { key => { name: "" } }, headers: TURBO_STREAM)

      assert_only_frame_replaced frame
    end
  end

  test "an ingredient row on a recipe" do
    recipe = create_recipe
    meal = recipe.meals.create!(ingredient: Ingredient.create!(name: "Leek"), unit: Unit.create!(name: "gram"), quantity: 1)

    patch recipe_meal_path(recipe, meal), params: { meal: { quantity: 0 } }, headers: TURBO_STREAM

    assert_only_frame_replaced "meal_#{meal.id}"
    assert_equal "1.0", meal.reload.quantity
  end

  private

  def assert_only_frame_replaced(frame)
    assert_response :unprocessable_content, frame
    assert_select "turbo-stream[action=replace]", { count: 1 }, frame
    assert_select "turbo-stream[action=replace][target=?] turbo-frame[id=?] #error_explanation", frame, frame
    assert_select "turbo-stream[action=update][target=flash] .notification.is-danger", { count: 1 }, frame
  end
end
