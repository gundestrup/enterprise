# frozen_string_literal: true

require "test_helper"

# Pages a shared cache may keep. A visitor without a session gets a public page
# with no cookie, token or nonce; anyone with a session stays private. If this
# breaks, the reverse proxy would hand one person's cookie to the next
# (docs/CACHING.md).
class PublicCachingTest < ActionDispatch::IntegrationTest
  setup do
    @category = create_category
    @unit = Unit.create!(name: "gram")
    @ingredient = Ingredient.create!(name: "Leek")
    @owner = create_user(confirmed_at: Time.current)
    @recipe = create_recipe(user: @owner, category: @category)
    @recipe.meals.create!(ingredient: @ingredient, unit: @unit, quantity: 1)
    # Off in the test environment, which would hide the token this checks.
    @forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
  end

  teardown { ActionController::Base.allow_forgery_protection = @forgery_protection }

  test "a visitor without a session gets a public page with no cookie, token or nonce" do
    public_paths.each do |path|
      get path

      assert_response :success, path
      assert_nil response.headers["Set-Cookie"], "#{path} sets a cookie"
      assert_match(/\bpublic\b/, response.headers["Cache-Control"], path)
      assert_match(/\bmax-age=0\b/, response.headers["Cache-Control"], "#{path}: the browser must ask again")
      assert_match(/\bs-maxage=60\b/, response.headers["Cache-Control"], path)
      assert_equal "60", response.headers["X-Accel-Expires"], path
      assert_select "meta[name=csrf-token]", false, "#{path} has a token"
      assert_select "script[nonce]", false, "#{path} has a nonce"
      assert_no_match(/nonce-/, script_src, path)
    end
  end

  test "the sitemap and the feeds set no cookie, also for a request with a session" do
    paths = [ sitemap_path, feeds_path(format: :xml), feeds_path(format: :atom) ]
    paths.each do |path|
      get path
      assert_response :success, path
      assert_nil response.headers["Set-Cookie"], path
      assert_match(/\bpublic\b/, response.headers["Cache-Control"], path)
    end

    get sitemap_path
    assert_match(/\bs-maxage=60\b/, response.headers["Cache-Control"])
    assert_equal "60", response.headers["X-Accel-Expires"]

    sign_in @owner
    get recipes_path # the helper signs in here, and the session is saved
    paths.each do |path|
      get path
      assert_response :success, path
      assert_nil response.headers["Set-Cookie"], path
    end
    get edit_user_registration_path
    assert_response :success, "still signed in"
  end

  test "the inline scripts of a cached page are allowed by hash" do
    get recipe_path(@recipe)

    inline = css_select("script").reject { |script| script["src"] }
    assert_operator inline.size, :>=, 3, "the theme script, the import map and the entry point"
    inline.each do |script|
      assert_includes script_src, "'sha256-#{Digest::SHA256.base64digest(script.text)}'"
    end
  end

  test "a request with a session stays private and keeps its token and nonce" do
    get new_user_session_path
    assert response.headers["Set-Cookie"].present?

    public_paths.each do |path|
      get path

      assert_response :success, path
      assert_match(/\bprivate\b/, response.headers["Cache-Control"], path)
      assert_no_match(/\bpublic\b/, response.headers["Cache-Control"], path)
      assert_nil response.headers["X-Accel-Expires"], path
      assert_select "meta[name=csrf-token]", 1, "#{path} has no token"
      assert_select "script[nonce]", minimum: 1
      assert_match(/'nonce-/, script_src, path)
    end
  end

  test "a visitor who chose a language by hand stays private" do
    cookies[:locale] = "da"

    public_paths.each do |path|
      get path

      assert_response :success, path
      assert_no_match(/\bpublic\b/, response.headers["Cache-Control"], path)
      assert_nil response.headers["X-Accel-Expires"], path
    end
  end

  test "a signed in user stays private" do
    sign_in @owner

    get recipe_path(@recipe)

    assert_match(/\bprivate\b/, response.headers["Cache-Control"])
    assert_select "meta[name=csrf-token]", 1
  end

  test "pages that change data or hold accounts are never public" do
    [ new_user_session_path, new_user_registration_path ].each do |path|
      get path

      assert_no_match(/\bpublic\b/, response.headers["Cache-Control"].to_s, path)
    end
  end

  test "a deleted recipe is not shown to a visitor" do
    @recipe.destroy

    get recipe_path(@recipe)

    assert_response :not_found
    assert_no_match(/\bpublic\b/, response.headers["Cache-Control"].to_s)
  end

  private

  def public_paths
    [ root_path, recipes_path, recipe_path(@recipe), categories_path, category_path(@category),
      ingredients_path, ingredient_path(@ingredient), units_path, unit_path(@unit) ]
  end

  def script_src
    response.headers["Content-Security-Policy"][/script-src[^;]*/]
  end
end
