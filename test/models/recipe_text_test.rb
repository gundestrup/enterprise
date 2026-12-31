# frozen_string_literal: true

require "test_helper"

class RecipeTextTest < ActiveSupport::TestCase
  test "reads a Danish recipe with headings" do
    recipe = RecipeText.new(<<~TEXT)
      Pandekager

      For 4 personer
      Forberedelsestid: 15 min
      Arbejdstid: 1 time 10 min

      Ingredienser:
      - 3 æg
      - 2½ dl mælk
      1kg Hvedemel
      Til fyldet:
      salt

      Fremgangsmåde
      1. Pisk æggene.
      2. Bag dem på panden.
    TEXT

    assert_equal "Pandekager", recipe.name
    assert_equal 15, recipe.time_prep
    assert_equal 70, recipe.time_work
    assert_equal [ [ 3.0, "stk", "æg" ], [ 2.5, "dl", "mælk" ], [ 1.0, "kg", "Hvedemel" ], [ nil, nil, "salt" ] ],
      recipe.ingredients.map { [ it.quantity, it.unit, it.name ] }
    assert_includes recipe.description, "Pisk æggene.\nBag dem på panden."
    assert_equal 4, recipe.servings
    assert_includes recipe.description, "Til fyldet:"
  end

  test "reads amounts and units as they are written" do
    {
      "1 1/2 tsk kanel" => [ 1.5, "tsk", "kanel", nil ],
      "1,5 liter vand" => [ 1.5, "l", "vand", nil ],
      "¾ tablespoons of oil" => [ 0.75, "spsk", "oil", nil ],
      "300 ml fløde" => [ 30.0, "cl", "fløde", nil ],
      "ca. 200 g. smør" => [ 200.0, "g", "smør", nil ],
      "2-3 spsk. sukker" => [ 2.0, "spsk", "sukker", "2-3 spsk." ],
      "2 fed hvidløg" => [ 2.0, "stk", "hvidløg", "2 fed" ],
      "2 cups flour" => [ 2.0, nil, "flour", nil ],
      "2 store løg" => [ 2.0, "stk", "store løg", nil ]
    }.each do |text, expected|
      line = RecipeText.new("Ingredients\n#{text}").ingredients.sole
      assert_equal expected, [ line.quantity, line.unit, line.name, line.amount ], text
    end
  end

  test "finds ingredient lines without headings" do
    recipe = RecipeText.new("Toast\n2 skiver brød\n1 spsk smør\n1. Rist brødet.\n2 minutter er nok til at det bliver helt gyldent.")

    assert_equal "Toast", recipe.name
    assert_equal [ "brød", "smør" ], recipe.ingredients.map(&:name)
    assert_includes recipe.description, "Rist brødet."
    assert_includes recipe.description, "2 minutter"
  end

  test "copes with empty text" do
    recipe = RecipeText.new("  \n ")

    assert_nil recipe.name
    assert_empty recipe.ingredients
  end

  # Copied from a site that puts labels, menus and groups around the recipe.
  test "reads a whole page with menus, groups and a title that is there twice" do
    recipe = RecipeText.new(<<~TEXT)
      OPSKRIFTER
      MADPLAN
      Ingredienser
      Opskrift
      Brun sovs
      En god sovs.

      Brun sovs
      Tid i alt3 timer
      Arbejdstid30 min.

      Ingredienser
      4 løg, skåret i tern
      2 tsk soja, og der skal måske lidt mere i til at smage til.
      4 stængler persille
      Til sovsen
      2 dl fløde
      salt og peber
      Fremgangsmåde
      Kog det hele.
    TEXT

    assert_equal "Brun sovs", recipe.name
    assert_equal 30, recipe.time_work
    assert_equal [ "løg, skåret i tern", "soja, og der skal måske lidt mere i til at smage til.", "persille", "fløde",
      "salt og peber" ], recipe.ingredients.map(&:name)
    assert_equal "4 stængler", recipe.ingredients.third.amount
    assert_match(/Til sovsen\nKog det hele\.\z/, recipe.description)
  end

  test "bullets tell groups and equipment from ingredients" do
    recipe = RecipeText.new(<<~TEXT)
      Forb. tid:30minutter minutter
      Tilb. tid:10timer timer
      Ret: Hovedret
      Servings: [6](https://example.com/burger/#)
      Ingredienser
      Udstyr

      * 1 stk. kuglegrill el. lign.
      * Træ til røg

      Kød

      * 2 kg Nakkefilet (hvis du kan, så brug den gode)
      * salt

      Sådan gør du
      * Ca. 12 timer før tændes ovnen
    TEXT

    assert_nil recipe.name, "a label is not a name"
    assert_equal 30, recipe.time_prep
    assert_equal 6, recipe.servings
    assert_equal [ "Nakkefilet (hvis du kan, så brug den gode)", "salt" ], recipe.ingredients.map(&:name)
    [ "Tilb. tid:10timer timer", "1 stk. kuglegrill el. lign.", "Kød", "Ca. 12 timer før tændes ovnen" ].each do
      assert_includes recipe.description.lines(chomp: true), it
    end
  end

  test "without a heading for the method, it starts at the first sentence" do
    recipe = RecipeText.new("Toast\nIngredients\n2 eggs\nsalt\nWhisk the eggs well and fry them in butter.\nServe.")

    assert_equal [ "eggs", "salt" ], recipe.ingredients.map(&:name)
    assert_equal "Whisk the eggs well and fry them in butter.\nServe.", recipe.description
  end

  test "reads times with halves and hours" do
    { "Arbejdstid: 1½ time" => 90, "Work time: 1 hour 5 min" => 65, "Arbejdstid: 20" => 20 }.each do |text, expected|
      assert_equal expected, RecipeText.new("Soup\n#{text}").time_work, text
    end
  end

  test "reads a drink, with a method heading that names it" do
    recipe = RecipeText.new(<<~TEXT)
      Amaretto Sour
      Ingredienser
      4 cl Disaronno Amaretto
      2,5cl Friskpresset Citron Juice
      1 dash Angostura Bitters
      Garnish: Amarenakirsebær
      Sådan laver du en Amaretto Sour
      Hæld alt i din shaker
      Shake uden is
    TEXT

    assert_equal "Amaretto Sour", recipe.name
    assert_equal [ [ 4.0, "cl", "Disaronno Amaretto" ], [ 2.5, "cl", "Friskpresset Citron Juice" ],
      [ 1.0, "stænk", "Angostura Bitters" ], [ nil, nil, "Garnish: Amarenakirsebær" ] ],
      recipe.ingredients.map { [ it.quantity, it.unit, it.name ] }
    assert_equal "Hæld alt i din shaker\nShake uden is", recipe.description
  end

  test "a title can look like a heading for the method" do
    recipe = RecipeText.new("Sådan laver du pandekager\n3 æg\nPisk æggene.")

    assert_equal "Sådan laver du pandekager", recipe.name
    assert_equal [ "æg" ], recipe.ingredients.map(&:name)
  end

  test "reads how many the recipe is for, and drops a line that only says that" do
    { "Antal8 pers. " => 8, "Servings: [6](https://example.com/#)" => 6, "Serves: 1" => 1, "Til 4 personer" => 4,
      "Antal: 12 stk" => 12, "4-6 personer" => 4, "Portion: 1 cocktail" => 1, "Nok til 2 pers." => 2 }.each do |line, expected|
      recipe = RecipeText.new("Kage\n#{line}\nIngredienser\n2 æg")

      assert_equal expected, recipe.servings, line
      assert_equal [ "æg" ], recipe.ingredients.map(&:name), line
    end

    assert_equal "", RecipeText.new("Kage\nAntal: 8\nIngredienser\n2 æg").description
    [ "4-6 personer", "Antal: 12 stk", "Portion: 1 cocktail" ].each do |line|
      assert_includes RecipeText.new("Kage\n#{line}\nIngredienser\n2 æg").description, line.delete_prefix("Servings: ")
    end
  end

  test "reads the number from the ingredients heading, and not from other text" do
    assert_equal 4, RecipeText.new("Kage\nIngredienser (4 personer)\n2 æg").servings

    [ "Kage til 8 personer\nIngredienser\n2 æg", "Kage\nIngredienser\n4 portioner ris", "Kage\nAntal: 0" ].each do |text|
      assert_nil RecipeText.new(text).servings, text
    end
  end
end
