# frozen_string_literal: true

require "test_helper"

# The language follows the browser's Accept-Language header: Danish when it
# asks for it first, English otherwise.
class LocaleTest < ActionDispatch::IntegrationTest
  setup do
    @category = create_category(name: "Soups")
    @owner = create_user(confirmed_at: Time.current)
    @recipe = create_recipe(user: @owner, category: @category, name: "Leek soup")
  end

  test "is English without a language header" do
    get recipes_path

    assert_select "html[lang=en]"
    assert_select "h1", text: "Recipes"
  end

  test "is Danish when the browser asks for Danish" do
    get recipes_path, headers: { "Accept-Language" => "da-DK,da;q=0.9,en;q=0.8" }

    assert_response :success
    assert_select "html[lang=da]"
    assert_select "h1", text: "Opskrifter"
    assert_select "input[placeholder='Søg i opskrifter...']"
    assert_select ".card-header-title a", text: "Leek soup"
  end

  test "follows the order of preference and ignores languages it does not have" do
    get recipes_path, headers: { "Accept-Language" => "de, en;q=0.8, da;q=0.5" }
    assert_select "html[lang=en]"

    get recipes_path, headers: { "Accept-Language" => "en;q=0.4, da;q=0.9" }
    assert_select "html[lang=da]"

    get recipes_path, headers: { "Accept-Language" => "da;q=0, en" }
    assert_select "html[lang=en]"

    get recipes_path, headers: { "Accept-Language" => "*;q=0.1, ;;; garbage" }
    assert_select "html[lang=en]"
  end

  test "tells a shared cache that the page depends on the language" do
    get recipes_path

    assert_includes response.headers["Vary"].split(/,\s*/), "Accept-Language"
  end

  test "keeps a cached list in the language of each request" do
    store = ActiveSupport::Cache::MemoryStore.new
    old = [ ActionController::Base.cache_store, ActionController::Base.perform_caching ]
    ActionController::Base.cache_store = store
    ActionController::Base.perform_caching = true

    # A card without ingredients has a text of its own.
    get recipes_path
    assert_select ".card", text: /#{I18n.t("recipes.recipe.no_ingredients", locale: :en)}/
    get recipes_path, headers: { "Accept-Language" => "da" }
    assert_select ".card", text: /#{I18n.t("recipes.recipe.no_ingredients", locale: :da)}/
    get categories_path, headers: { "Accept-Language" => "da" }
    assert_select "th", text: "Opskrifter"
    get categories_path
    assert_select "th", text: "Recipes"
  ensure
    ActionController::Base.cache_store, ActionController::Base.perform_caching = old
  end

  test "shows messages and errors in Danish" do
    sign_in_admin

    post categories_path, params: { category: { name: "" } }, headers: { "Accept-Language" => "da" }

    assert_response :unprocessable_content
    assert_select "#flash", text: /Kategori kunne ikke oprettes\./
    assert_select "#error_explanation li", text: /Navn/

    patch category_path(@category), params: { category: { name: "Gryderetter" } }, headers: { "Accept-Language" => "da" }
    assert_redirected_to category_path(@category.reload)
    follow_redirect!
    assert_select "#flash", text: /Kategori blev opdateret\./
  end

  test "sends the Devise pages and mails in Danish" do
    get new_user_session_path, headers: { "Accept-Language" => "da" }
    assert_select "h1", text: /Log ind/i

    I18n.with_locale(:da) { @owner.send_reset_password_instructions }
    assert_match "Skift adgangskode", ActionMailer::Base.deliveries.last.body.to_s
  end

  test "sends the cleanup mails in the language of the request" do
    admin = create_user(role: :admin, confirmed_at: Time.current)

    I18n.with_locale(:da) { AdminMailer.cleanup_complete(admin, 0).deliver_now }
    mail = ActionMailer::Base.deliveries.last

    assert_equal "Oprydningen er gennemført", mail.subject
    assert_match "Hej", mail.body.to_s
    assert_match "automatisk besked", mail.body.to_s
    assert_no_match "automated message", mail.body.to_s
    assert_equal "Cleanup Job Failed", AdminMailer.cleanup_failed(admin, "x").subject
  end

  test "the headings and fields that were once English only are in Danish" do
    sign_in create_user(role: :admin, confirmed_at: Time.current)
    danish = { "Accept-Language" => "da" }

    get new_recipe_path, headers: danish
    assert_select "h1", text: "Ny opskrift"
    get edit_user_registration_path, headers: danish
    assert_select "h1", text: "Rediger Bruger"
    get new_user_path, headers: danish
    assert_select "label", text: "Navn"
  end

  test "the language switch offers the other language" do
    get recipes_path
    assert_select "#language-menu-button", text: /English/
    assert_select "#language-menu-button img.language-flag"
    assert_select "a[href='#{locale_path(:da)}'][aria-label='Switch to Dansk'] img.language-flag"
    assert_select "a[href='#{locale_path(:en)}']", count: 0

    get recipes_path, headers: { "Accept-Language" => "da" }
    assert_select "#language-menu-button", text: /Dansk/
    assert_select "a[href='#{locale_path(:en)}'][aria-label='Skift til English']"
    assert_select "a[href='#{locale_path(:da)}']", count: 0
  end

  test "a chosen language wins over the browser and is remembered" do
    get locale_path(:da), headers: { "Referer" => recipes_url }
    assert_redirected_to recipes_url
    assert_equal "da", cookies[:locale]

    get recipes_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"
    assert_select "h1", text: "Opskrifter"

    get locale_path(:en)
    assert_redirected_to root_path
    get recipes_path, headers: { "Accept-Language" => "da" }
    assert_select "html[lang=en]"
  end

  test "ignores a language cookie the app does not have" do
    cookies[:locale] = "de"

    get recipes_path

    assert_select "html[lang=en]"
  end

  test "does not offer a language the app does not have" do
    get "/locale/de"

    assert_response :not_found
  end

  test "keeps a page with the language cookie out of shared caches" do
    get recipes_path
    assert_match(/s-maxage=60/, response.headers["Cache-Control"])

    get locale_path(:da)
    get recipes_path

    assert_no_match(/public|s-maxage/, response.headers["Cache-Control"])
  end

  test "a signed in user's choice is saved and used on any device" do
    sign_in @owner

    get locale_path(:da)
    assert_equal "da", @owner.reload.locale

    cookies.delete(:locale)
    get recipes_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"
  end

  test "a choice on one device wins over an older cookie on another" do
    sign_in @owner
    get locale_path(:da)

    @owner.reload.update!(locale: "en") # chosen elsewhere
    get recipes_path

    assert_select "html[lang=en]"
  end

  test "saves the choice of an account that is invalid for another reason" do
    @owner.update_column(:email, "")
    sign_in @owner

    get locale_path(:da)

    assert_equal "da", @owner.reload.locale
  end

  test "says in Danish that the session has expired" do
    # A page of ours and one of Devise's, which looks up the user earlier.
    [ recipes_path, edit_user_registration_path ].each do |path|
      sign_in @owner
      get recipes_path

      travel Devise.timeout_in + 1.minute do
        get path, headers: { "Accept-Language" => "da" }
        assert_equal "Din adgang er udløbet. Venligst log ind igen for at fortsætte.", flash[:alert], path
      end
    end
  end

  test "a user's saved language wins over the browser, and the switch changes it" do
    @owner.update!(locale: "da")
    sign_in @owner

    get recipes_path, headers: { "Accept-Language" => "en" }
    assert_select "html[lang=da]"

    get locale_path(:en)
    get recipes_path, headers: { "Accept-Language" => "da" }
    assert_select "html[lang=en]"
    assert_equal "en", @owner.reload.locale
  end

  test "a visitor's choice is not saved anywhere but the cookie" do
    assert_no_difference -> { User.where.not(locale: nil).count } do
      get locale_path(:da)
    end
  end

  test "rejects a language the app does not have for a user" do
    assert_not @owner.update(locale: "de")
    assert_predicate @owner.errors[:locale], :any?
  end
end
