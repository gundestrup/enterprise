# frozen_string_literal: true

require "test_helper"

class RecipeImportTest < ActiveSupport::TestCase
  test "keeps what a row has no field for as its detail" do
    Ingredient.create!(name: "Løg")
    Ingredient.create!(name: "Fløde, piske")

    {
      "4 løg, skåret i tern" => [ "Løg", "skåret i tern" ],
      "6 fed hvidløg, knust" => [ "hvidløg", "6 fed, knust" ],
      "2-3 spsk. sukker" => [ "sukker", "2-3 spsk." ],
      "6 svineben, (kan undlades, men giver smag)" => [ "svineben", "kan undlades, men giver smag" ],
      "2 kg nakkefilet (gerne den gode)" => [ "nakkefilet", "gerne den gode" ],
      "2 spsk. krydderi el. lign." => [ "krydderi", "el. lign." ],
      "1 løg (rødt), hakket" => [ "løg (rødt)", "hakket" ],
      "2 dl mel (fint) af hvede" => [ "mel (fint) af hvede", "" ],
      "3 onions, finely chopped" => [ "onions", "finely chopped" ],
      "2 dl fløde, piske" => [ "Fløde, piske", "" ],
      "2 dl vand" => [ "vand", "" ]
    }.each do |line, expected|
      row = RecipeImport.from_text("Ingredienser\n#{line}", user: User.new).rows.sole
      assert_equal expected, [ row.ingredient, row.detail ], line
    end
  end

  test "another kind is not the ingredient there already is" do
    Ingredient.create!(name: "Sukker")

    [ "brunt sukker", "sukker, brunt", "sukker (brunt)" ].each do |name|
      row = RecipeImport.from_text("Ingredienser\n2 dl #{name}", user: User.new).rows.sole
      assert_equal [ name, false ], [ row.ingredient, row.recognised? ]
    end
  end

  # What is in brackets can be part of what it is, such as a syrup's ratio.
  test "keeps brackets that are not a remark in the name" do
    Ingredient.create!(name: "Sukkersirup")

    row = RecipeImport.from_text("Ingredienser\n1cl Sukkersirup (2:1)", user: User.new).rows.sole

    assert_equal [ "Sukkersirup (2:1)", "", false ], [ row.ingredient, row.detail, row.recognised? ]
  end
end
