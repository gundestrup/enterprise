# frozen_string_literal: true

require "application_system_test_case"

class NavigationTest < ApplicationSystemTestCase
  setup do
    @member = create_user(name: "Member", confirmed_at: Time.current)
    @category = create_category(name: "Soups")
    @recipe = create_recipe(user: @member, category: @category, name: "Leek soup")
    @recipe.meals.create!(ingredient: Ingredient.create!(name: "Leek"), unit: Unit.create!(name: "g."), quantity: 1)
  end

  test "follows the menu, the cards and the back buttons" do
    visit root_path
    click_link "Categories"
    click_link "Soups"
    assert_selector "h1", text: "Soups"
    click_link "Go back"
    click_link "Ingredients"
    assert_selector "h1", text: "Ingredients"
    click_link "Recipes"
    click_link "Leek soup"
    click_link "Leek"
    assert_selector "h1", text: "Leek"
    click_link "NCC-1701-D"
    within(".card", text: "Leek soup") { click_link "Soups" }
    assert_selector "h1", text: "Soups"
    click_link "Login"
    assert_selector "h1", text: "Log in"
  end

  # What a cache serves a visitor: no cookie, token or nonce. Scripts must still
  # run, Turbo must keep working and signing in from there must succeed with
  # the token checks switched on, as in production.
  test "a page cached for visitors works, and signing in from it works" do
    forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    visit recipes_path
    assert_no_selector "meta[name=csrf-token]", visible: :all
    assert_no_selector "script[nonce]", visible: :all
    find("button[x-data=themeToggle]").click
    assert_selector "html[data-theme=dark]"
    assert_equal [], page.driver.browser.manage.all_cookies.map { |cookie| cookie[:name] }

    click_link "Leek soup"
    assert_selector "h1", text: "Leek soup"
    click_link "Login"
    fill_in "Email", with: @member.email
    fill_in "Password", with: TestFactory::PASSWORD
    click_button "Log in"
    assert_selector "#user-menu-button"
    click_link "Recipes"
    assert_selector "h1", text: "Recipes"
  ensure
    ActionController::Base.allow_forgery_protection = forgery_protection
  end

  test "searches from the top bar, the list and the search page" do
    visit root_path
    fill_in "navbar_term", with: "leek"
    find("#navbar_term").send_keys :enter
    assert_text "Search results for \"leek\""
    assert_link "Leek soup"

    # Without a term the search page sends you to the whole list.
    click_link "Clear search"
    assert_current_path recipes_path
    find("main input[type=search]").set("nothing here")
    within("main") { click_button "Search" }
    assert_text "No recipes found"

    find("[role=tab]", text: "Categories").click
    assert_text "No categories found"

    visit recipes_path
    find("main input[type=search]").set("soup")
    within("main") { click_button "Search" }
    assert_link "Leek soup"
  end

  test "searches while typing on the search page" do
    visit search_recipes_path(term: "nothing")
    field = find("main input[type=search]")

    field.set "lee"
    assert_link "Leek soup"
    assert_current_path search_recipes_path(term: "lee")

    # The field kept its focus, so typing goes on where it was.
    assert_equal "term", evaluate_script("document.activeElement.name")
    page.driver.browser.action.send_keys("k").perform
    assert_text "Search results for \"leek\""
    assert_current_path search_recipes_path(term: "leek")

    field.send_keys [ :backspace ] * 4
    assert_no_link "Leek soup"
    assert_no_selector "[role=tab]"

    field.send_keys "leek"
    click_link "Leek soup"
    assert_selector "h1", text: "Leek soup"
  end

  test "links the footer to other sites in a new tab" do
    visit root_path

    within "footer" do
      [ "CSS Validator", "HTML5 Validator", "Borg-Collective" ].each do |name|
        assert_selector "a[target=_blank][rel='noopener noreferrer'][href^='https://']", text: name
      end
    end
  end

  test "shows a member only what a member may do" do
    create_recipe(name: "Someone else's", category: @category)
    sign_in_as @member
    visit recipes_path

    assert_link "Create a new recipe"
    assert_no_link "View deleted recipes"
    within(".card", text: "Leek soup") { assert_link "Edit this item" }
    within(".card", text: "Someone else's") do
      assert_no_link "Edit this item"
      assert_no_button "Delete this item"
    end
    find("#user-menu-button").click
    assert_link "Feeds"
    assert_no_link "Admin"

    within(".card", text: "Leek soup") { click_link "Edit this item" }
    click_link "View details"
    assert_selector "h1", text: "Leek soup"
  end

  test "cancels out of every form without saving" do
    sign_in_admin
    Feed.create!(name: "News", description: "n", link: "https://example.com/n")

    visit edit_recipe_path(@recipe)
    fill_in "Name", with: "Changed"
    click_link "Go back"
    assert_link "Leek soup"

    visit recipe_path(@recipe)
    within("#ingredients-list") do
      click_link "Edit this item"
      click_link "Cancel"
    end
    assert_selector "#ingredients-list", text: "1 g. Leek"

    visit new_ingredient_path
    click_link "Cancel action"
    assert_selector "h1", text: "Ingredients"

    visit units_path
    click_link "Create a new unit"
    within("#new_unit") { click_link "Cancel action" }
    assert_no_selector "#new_unit input"
    click_link "Edit g. unit"
    within("#edit_unit") { click_link "Cancel action" }
    assert_no_selector "#edit_unit input"

    visit feeds_path
    click_link "Edit News feed"
    click_link "Cancel action"
    assert_no_field "Feed URL"

    visit users_path
    click_link "Delete user", match: :first
    click_link "Cancel"
    assert_selector "h1", text: "Users"
    assert_equal "Leek soup", @recipe.reload.name
  end

  test "moves feeds to the top, down and to the bottom" do
    %w[Alpha Beta Gamma].each { Feed.create!(name: it, description: it, link: "https://example.com/#{it}") }
    sign_in_admin
    visit feeds_path

    assert_selector "button[disabled][title='Already at the top']", minimum: 1
    move "Gamma", "Move to top"
    assert_text(/Gamma.*Alpha.*Beta/m)
    move "Gamma", "Move down"
    assert_text(/Alpha.*Gamma.*Beta/m)
    move "Alpha", "Move to bottom"
    assert_text(/Gamma.*Beta.*Alpha/m)
  end

  test "closes menus with Escape or a click elsewhere, and messages by themselves" do
    sign_in_through_form @member
    assert_text "Signed in successfully."
    find("#user-menu-button").click
    assert_link "My Profile"
    find("h1").click
    assert_no_link "My Profile"
    assert_no_text "Signed in successfully.", wait: 8

    page.current_window.resize_to(400, 800)
    click_button "Open main menu"
    assert_link "Categories"
    find("body").send_keys :escape
    assert_no_link "Categories"
  ensure
    page.current_window.resize_to(1280, 900)
  end

  test "says what is wrong with a form" do
    sign_in_admin
    visit new_category_path
    fill_in "Category Name", with: "Soups"
    click_button "Save"

    assert_selector "#error_explanation", text: "Name has already been taken"
  end

  private

  def move(feed, button)
    find("h2", text: feed).ancestor(".box").click_button(button)
  end

  test "switches the language with the flag in the menu" do
    visit root_path
    click_button "Language"
    click_link "Switch to Dansk"
    assert_selector "h1", text: "Opskrifter"
    assert_selector "html[lang=da]"

    click_button "Sprog"
    click_link "Skift til English"
    assert_selector "h1", text: "Recipes"
    assert_selector "html[lang=en]"
  end
end
