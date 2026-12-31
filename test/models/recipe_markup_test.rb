# frozen_string_literal: true

require "test_helper"

class RecipeMarkupTest < ActiveSupport::TestCase
  test "reads JSON-LD, also in a graph and with sections" do
    data = { "@context": "https://schema.org", "@graph": [ { "@type": "WebPage", name: "A page" }, {
      "@type": [ "Recipe" ], name: "Fish &amp; chips", prepTime: "PT1H5M", cookTime: "PT20M", recipeYield: [ "4" ],
      recipeIngredient: [ "500 g fish", "salt" ],
      recipeInstructions: [
        { "@type": "HowToSection", name: "Fish", itemListElement: [ { "@type": "HowToStep", text: "<p>Fry it.</p>" } ] },
        { "@type": "HowToStep", text: "Serve." }
      ]
    } ] }
    markup = RecipeMarkup.new(page(%(<script type="application/ld+json">{broken</script>
      <script type="application/ld+json">#{data.to_json}</script>)))

    assert markup.recipe?
    recipe = RecipeText.new(markup.to_text, name: markup.name)
    assert_equal "Fish & chips", recipe.name
    assert_equal 65, recipe.time_prep
    assert_equal [ [ 500.0, "g", "fish" ], [ nil, nil, "salt" ] ],
      recipe.ingredients.map { [ it.quantity, it.unit, it.name ] }
    assert_equal 4, recipe.servings
    assert_equal "Prep time: 65 min\nCooking time: 20 min\nFish\nFry it.\nServe.", recipe.description
  end

  # The ingredients of such a page may be impossible to select and copy.
  test "reads microdata, without the names of others and an unclosed description" do
    markup = RecipeMarkup.new(page(<<~HTML))
      <div itemscope itemtype="http://schema.org/Recipe">
        <span itemprop="author" itemscope itemtype="https://schema.org/Person"><span itemprop="name">Anna</span></span>
        <div itemprop="description">Menu
          <h2 itemprop="name">Brun sovs</h2>
          <ul><li>Til sovsen</li><li itemprop="recipeIngredient">2 spsk sm&oslash;r</li>
            <li itemprop="recipeIngredient">4 l&oslash;g</li></ul>
          <div itemprop="recipeInstructions"><p>Smelt.<br>R&oslash;r.</p><p>Kog.</p></div>
        </div>
      </div>
    HTML

    assert_equal "Brun sovs", markup.name
    assert_equal "Ingredients\n- 2 spsk smør\n- 4 løg\nMethod\nSmelt.\nRør.\nKog.", markup.to_text
  end

  test "knows source from text, and a page without a recipe" do
    assert RecipeMarkup.source?("\n<!DOCTYPE html><html>")
    assert_not RecipeMarkup.source?("Soup\n2 < 3 eggs")
    assert_not RecipeMarkup.new(page("<p>Hello</p>")).recipe?
  end

  private

  def page(body)
    "<!DOCTYPE html><html><body>#{body}</body></html>"
  end
end
