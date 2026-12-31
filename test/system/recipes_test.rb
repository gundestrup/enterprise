# frozen_string_literal: true

require "application_system_test_case"

class RecipesTest < ApplicationSystemTestCase
  # A 2x2 pixel PNG.
  IMAGE = "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP4z8AARAwQCgAf7gP9i18U1AAAAABJRU5ErkJggg=="

  setup { sign_in_admin }

  test "uploads a picture in the editor and shows it on the recipe" do
    create_category(name: "Soups")
    visit new_recipe_path
    fill_in "Name", with: "Leek soup"
    select "Soups", from: "Category"
    assert_selector "trix-toolbar"
    execute_script <<~JS, IMAGE
      const bytes = Uint8Array.from(atob(arguments[0]), c => c.charCodeAt(0))
      document.querySelector("trix-editor").editor.insertFile(new File([bytes], "leek.png", { type: "image/png" }))
    JS
    # The signed id arrives when the upload has finished.
    assert_selector "trix-editor figure[data-trix-attachment*='sgid']"
    click_button "Create Recipe"
    assert_flash "Recipe was successfully created."

    assert_selector ".trix-content figure img"
    image = find(".trix-content figure img")
    assert_operator image.evaluate_async_script("this.decode().then(() => arguments[0](this.naturalWidth))"), :>, 0
  end

  test "refuses other files and too large pictures in the editor" do
    visit new_recipe_path
    assert_selector "trix-toolbar"
    assert_text "You can add pictures: JPEG, PNG, WebP or GIF, at most 10 MB each."
    refused = "The file was not added. Choose a JPEG, PNG, WebP or GIF picture of at most 10 MB."
    assert_no_text refused

    insert_files 'new File(["hello"], "note.txt", { type: "text/plain" })'
    assert_text refused
    assert_no_selector "trix-editor figure"

    insert_files 'new File(["small"], "leek.png", { type: "image/png" })'
    assert_selector "trix-editor figure[data-trix-attachment*='sgid']", count: 1
    assert_no_text refused

    # A good picture in the same go is added, and the message stays.
    insert_files 'new File([new Uint8Array(10 * 1024 * 1024 + 1)], "big.png", { type: "image/png" })',
                 'new File(["small"], "onion.png", { type: "image/png" })'
    assert_selector "trix-editor figure[data-trix-attachment*='sgid']", count: 2
    assert_text refused
  end

  test "removes a deleted recipe for good" do
    create_recipe(name: "Leek soup").destroy
    visit deleted_recipes_path

    accept_confirm { click_button "Delete Now" }
    assert_flash "Recipe was permanently deleted."

    assert_text "No deleted recipes found."
    assert_not Recipe.unscoped.exists?(name: "Leek soup")
  end

  test "deletes, restores and removes a recipe from the profile page" do
    create_recipe(user: @admin, name: "Leek soup")
    visit user_path(@admin)

    accept_confirm { click_button "Delete this item" }
    assert_flash "Recipe was successfully deleted."
    assert_text "Soft deleted"
    click_button "Restore this recipe"
    assert_flash "Recipe was successfully restored."
    assert_text "Active"

    accept_confirm { click_button "Delete this item" }
    accept_confirm { click_button "Permanently delete this item" }
    assert_flash "Recipe was permanently deleted."
    assert_text "No recipes yet"
  end

  test "turns the pages of a long list" do
    category = create_category
    13.times { create_recipe(name: "Recipe number #{it}", category:, user: @admin, created_at: it.minutes.ago) }
    visit recipes_path
    assert_no_link "Recipe number 12"

    within(".pagination") { click_link "2" }

    assert_link "Recipe number 12"
  end

  test "keeps the screen on and lets it go again" do
    visit recipes_path

    click_button "Keep the screen on"
    assert_selector "button[aria-pressed=true]"
    click_button "Let the screen turn off"
    assert_selector "button[aria-pressed=false][data-controller=wake-lock]"
  end

  private

  def insert_files(*files)
    execute_script "document.querySelector('trix-editor').editor.insertFiles([#{files.join(", ")}])"
  end

  test "scales the amounts to another number of servings" do
    recipe = create_recipe(name: "Cake", servings: 4)
    unit = Unit.create!(name: "dl.")
    recipe.meals.create!(ingredient: Ingredient.create!(name: "Milk"), unit:, quantity: 3)

    visit recipe_path(recipe)
    assert_text "3 dl. Milk"
    assert_no_text "The amounts are scaled"

    fill_in "Servings", with: "8"
    assert_text "6 dl. Milk"
    assert_text "The amounts are scaled from 4. The recipe is not changed."

    click_button "One serving fewer"
    assert_text "5.25 dl. Milk"
    click_button "Reset"
    assert_field "Servings", with: "4"
    assert_text "3 dl. Milk"
    assert_no_text "The amounts are scaled"

    # A row that comes back after editing is scaled like the others.
    click_button "One serving more"
    click_link "Edit this item", match: :first
    click_link "Cancel"
    assert_text "3.75 dl. Milk"
    assert_equal 3, recipe.meals.sole.quantity.to_f
  end

  test "has no scaling without a number of servings" do
    recipe = create_recipe(name: "Cake")

    visit recipe_path(recipe)
    assert_no_field "Servings"
  end

  test "offers a better spelling of a search" do
    create_recipe(name: "Pancakes")

    visit search_recipes_path(term: "pancaks")
    assert_text "Did you mean:"
    click_link "pancakes"

    assert_field "Search recipes", with: "pancakes"
    assert_link "Pancakes"
    assert_no_text "Did you mean:"
  end
end
