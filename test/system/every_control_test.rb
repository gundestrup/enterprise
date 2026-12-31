# frozen_string_literal: true

require "application_system_test_case"

# Walks every page that can be reached by clicking, as each kind of user, and
# checks each link and button: it must have a name, and one that shows only an
# icon must explain itself in a tooltip. Broken links fail on the console check.
class EveryControlTest < ApplicationSystemTestCase
  CONTROLS = <<~JS
    return [...document.querySelectorAll("a[href], button, input[type=submit], summary")]
      .filter(e => !e.closest("trix-toolbar"))
      .map(e => {
        const seen = e.cloneNode(true)
        seen.querySelectorAll(".is-sr-only, svg").forEach(x => x.remove())
        const text = (seen.textContent || e.value || "").trim()
        return {
          name: (e.getAttribute("aria-label") || e.textContent || e.value || e.title || "").trim(),
          iconOnly: text === "", tooltip: e.title, html: e.outerHTML.slice(0, 160)
        }
      })
  JS
  LINKS = <<~JS
    return [...document.querySelectorAll("a[href^='/']")]
      .filter(a => !a.dataset.turboMethod)
      .map(a => a.getAttribute("href"))
  JS

  setup do
    @member = create_user(email: "member@example.com", name: "Member", confirmed_at: Time.current)
    category = create_category(name: "Soups", description: "Warm")
    unit = Unit.create!(name: "g.", description: "gram")
    ingredient = Ingredient.create!(name: "Leek", description: "<div>Mild</div>", weight: 90)
    recipe = create_recipe(user: @member, category:, name: "Leek soup", description: "<div>Boil</div>")
    recipe.meals.create!(ingredient:, unit:, quantity: 100)
    %w[First Second Third].each { Feed.create!(name: it, description: it, link: "https://example.com/#{it}") }
    create_recipe(user: @member, category:, name: "Old soup").destroy
    create_category(name: "Old category").destroy
    Unit.create!(name: "old unit").destroy
    Ingredient.create!(name: "Old root").destroy
    Ingredient.create!(name: "Sumac", approved: false)
  end

  test "as a visitor" do
    sweep "/", "/d/users/sign_in"
  end

  test "as a member" do
    sign_in_as @member
    sweep "/", "/users/#{@member.id}", "/feeds", "/d/users/edit"
  end

  test "as an administrator" do
    sign_in_admin
    sweep "/", "/admin", "/users", "/feeds", "/users/#{@member.id}/manage"
  end

  private

  def sweep(*starts)
    queue = starts.dup
    visited = {}
    problems = []
    while (path = queue.shift)
      next if visited[path]
      visited[path] = true
      visit path
      assert page.has_selector?("h1", visible: :all), "no heading on #{path}"
      execute_script(CONTROLS).each do |control|
        problems << "#{path}: no name: #{control['html']}" if control["name"].empty?
        problems << "#{path}: no tooltip: #{control['html']}" if control["iconOnly"] && control["tooltip"].empty?
      end
      # One page of each kind of search result and feed format is enough.
      # An ingredient row's form is a piece of the recipe page, not a page itself.
      # The error dashboard's pages (/red) belong to a gem.
      queue.concat(execute_script(LINKS).reject { it.include?("#") || it.match?(/\.(xml|atom)|\/meals\/|\A\/red\b/) })
    end
    assert_operator visited.size, :>=, 10, "expected to reach more pages"
    assert_empty problems.uniq { it.sub(/\A\S+ /, "") }, "controls without a name or tooltip"
  end
end
