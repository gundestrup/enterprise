# frozen_string_literal: true

require "test_helper"

class PageHeadTest < ActionDispatch::IntegrationTest
  test "names each tab after its page" do
    recipe = create_recipe(name: "Leek soup")

    get recipe_path(recipe)
    assert_select "title", "Leek soup · Enterprise NCC-1701-D"

    get categories_path
    assert_select "title", "Categories · Enterprise NCC-1701-D"

    get new_user_session_path
    assert_select "title", "Log in · Enterprise NCC-1701-D"
  end

  test "tells browsers which features the site never uses" do
    get root_path

    assert_match(/camera=\(\).*microphone=\(\).*screen-wake-lock=\(self\)/, response.headers["permissions-policy"])
  end

  test "heads the profile page" do
    sign_in_admin

    get user_path(@admin)

    assert_select "h1", /User Profile/
  end

  test "loads the editor only for rich text fields" do
    sign_in_admin

    get recipes_path
    assert_select "[data-controller=rich-text]", false
    assert_select "link[rel=modulepreload][href*=trix]", false
    assert_select "link[rel=modulepreload][href*=actiontext]", false

    [ new_recipe_path, new_ingredient_path ].each do |path|
      get path
      assert_select "[data-controller=rich-text] trix-editor"
    end
  end

  test "lists the public pages in the sitemap" do
    recipe = create_recipe
    removed = create_recipe
    removed.destroy

    get sitemap_path

    urls = Nokogiri::XML(response.body).css("loc").map(&:text)
    assert_includes urls, recipe_url(recipe)
    assert_not_includes urls, recipe_url(removed)
  end
end
