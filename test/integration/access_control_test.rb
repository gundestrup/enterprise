# frozen_string_literal: true

require "test_helper"

# Who may do what. Every refused request must also leave the data alone.
class AccessControlTest < ActionDispatch::IntegrationTest
  setup do
    @category = create_category
    @unit = Unit.create!(name: "gram")
    @ingredient = Ingredient.create!(name: "Leek", approved: false)
    @owner = create_user(confirmed_at: Time.current)
    @recipe = create_recipe(user: @owner, category: @category)
    @meal = @recipe.meals.create!(ingredient: @ingredient, unit: @unit, quantity: 1)
    @feed = Feed.create!(name: "News", link: "https://example.com/feed", description: "Feed")
    @member = create_user(confirmed_at: Time.current)
    @api_key = ApiKey.create!(name: "Script", user: @owner)
  end

  test "visitors are sent to sign in" do
    (admin_requests + owner_requests + import_requests).each do |verb, path, params|
      assert_refused verb, path, params, to: new_user_session_path
    end
  end

  test "members cannot reach admin actions" do
    sign_in @member

    admin_requests.each { |verb, path, params| assert_refused verb, path, params, to: root_path }
  end

  test "members cannot touch another member's recipe" do
    sign_in @member

    owner_requests.each do |verb, path, params|
      next if path == recipes_path # anyone signed in may add a recipe

      assert_refused verb, path, params, to: root_path
    end
  end

  # The rich text editor uploads through Rails' own controller.
  test "only someone signed in can upload a file" do
    upload = { blob: { filename: "leek.png", byte_size: 5, checksum: Digest::MD5.base64digest("hello"),
      content_type: "image/png" } }

    post rails_direct_uploads_path, params: upload, as: :json
    assert_response :unauthorized
    assert_equal 0, ActiveStorage::Blob.count

    sign_in @member
    post rails_direct_uploads_path, params: upload, as: :json
    assert_response :success
    assert_equal 1, ActiveStorage::Blob.count
  end

  # Open to everyone, but it saves the language of the signed in user only.
  test "the language switch changes nobody else's account" do
    get locale_path(:da)
    assert_empty User.where.not(locale: nil)

    sign_in @member
    get locale_path(:da, user_id: @owner.id, id: @owner.id)
    assert_equal [ @member ], User.where.not(locale: nil).to_a
  end

  test "members see their own profile and no one else's" do
    sign_in @member

    get user_path(@member)
    assert_select "body", /#{Regexp.escape(@member.email)}/

    get user_path(@owner)
    assert_redirected_with root_path, alert: "You can only view your own profile."
  end

  private

  # Anyone signed in may import a recipe.
  def import_requests
    [
      [ :get, import_recipes_path ],
      [ :post, preview_import_recipes_path, { text: "Soup" } ],
      [ :post, preview_import_recipes_path, { url: "http://127.0.0.1/" } ],
      [ :post, import_recipes_path, { recipe_import: { name: "New", category_id: @category.id,
        rows: { "1" => { use: "1", quantity: "1", unit_id: @unit.id, ingredient: "Intruder" } } } } ]
    ]
  end

  def owner_requests
    [
      [ :post, recipes_path, { recipe: { name: "New", category_id: @category.id } } ],
      [ :get, edit_recipe_path(@recipe) ],
      [ :patch, recipe_path(@recipe), { recipe: { name: "Taken" } } ],
      [ :delete, recipe_path(@recipe) ],
      [ :patch, restore_recipe_path(@recipe) ],
      [ :post, recipe_meals_path(@recipe), { meal: { ingredient_id: @ingredient.id, unit_id: @unit.id, quantity: 9 } } ],
      [ :patch, recipe_meal_path(@recipe, @meal), { meal: { quantity: 9 } } ],
      [ :delete, recipe_meal_path(@recipe, @meal) ]
    ]
  end

  def admin_requests
    resources = [ [ @category, :category ], [ @unit, :unit ], [ @ingredient, :ingredient ] ].flat_map do |record, key|
      plural = key.to_s.pluralize
      [
        [ :get, url_for([ :new, key, { only_path: true } ]) ],
        [ :post, "/#{plural}", { key => { name: "Intruder" } } ],
        [ :patch, url_for([ record, { only_path: true } ]), { key => { name: "Taken" } } ],
        [ :delete, url_for([ record, { only_path: true } ]) ],
        [ :patch, url_for([ :restore, record, { only_path: true } ]) ],
        [ :get, "/#{plural}/deleted" ]
      ]
    end

    resources + [
      [ :get, deleted_recipes_path ],
      [ :get, pending_ingredients_path ],
      [ :patch, approve_ingredient_path(@ingredient) ],
      [ :delete, recipe_path(@recipe, permanent: true) ],
      [ :delete, unit_path(@unit, permanent: true) ],
      [ :post, feeds_path, { feed: { name: "Spam", link: "https://example.com/spam", description: "Spam" } } ],
      [ :patch, feed_path(@feed), { feed: { name: "Taken" } } ],
      [ :patch, reposition_feed_path(@feed, position: :top) ],
      [ :delete, feed_path(@feed) ],
      [ :get, users_path ],
      [ :get, new_user_path ],
      [ :post, users_path, { user: { email: "intruder@example.com" } } ],
      [ :post, make_admin_user_path(@member) ],
      [ :delete, remove_admin_user_path(@owner) ],
      [ :delete, user_path(@owner), { strategy: "delete_recipes" } ],
      [ :get, admin_root_path ],
      [ :post, admin_cleanup_path ],
      [ :post, admin_truncate_logs_path ],
      [ :post, admin_update_counters_path ],
      [ :post, admin_regenerate_slugs_path ],
      [ :post, admin_run_all_tasks_path ],
      [ :patch, admin_site_setting_path, { site_setting: { allow_signups: "0" } } ],
      [ :get, admin_api_keys_path ],
      [ :get, new_admin_api_key_path ],
      [ :post, admin_api_keys_path, { api_key: { name: "Intruder", user_id: @owner.id } } ],
      [ :delete, admin_api_key_path(@api_key) ]
    ]
  end

  def assert_refused(verb, path, params, to:)
    before = snapshot

    public_send(verb, path, params: params)

    assert_redirected_to to, "#{verb.upcase} #{path}"
    assert_equal before, snapshot, "#{verb.upcase} #{path} changed data"
  end

  def snapshot
    records = [ Category, Recipe, Unit, Ingredient, Meal, Feed, ApiKey ].map { it.unscoped.order(:id).pluck(:id, :updated_at) }
    records + [ User.order(:id).pluck(:id, :role), SiteSetting.allow_signups? ]
  end
end
