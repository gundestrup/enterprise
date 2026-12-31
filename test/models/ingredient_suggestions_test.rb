# frozen_string_literal: true

require "test_helper"

class IngredientSuggestionsTest < ActiveSupport::TestCase
  NAMES = [ "Fløde, piske", "Fløde", "Hvedemel", "Sukker", "Vanille sukker", "Koriander (frisk)", "Is", "Gin", "Mel" ].freeze

  test "suggests close spellings, also the other way round" do
    {
      "flode" => [ "Fløde", "Fløde, piske" ],
      "pikefløde" => [ "Fløde, piske" ],
      "piskefløde" => [ "Fløde, piske" ],
      "hvedmel" => [ "Hvedemel" ],
      "HVEDMEEL" => [ "Hvedemel" ],
      "sukekr" => [ "Sukker" ],
      "koriandr" => [ "Koriander (frisk)" ]
    }.each do |typed, expected|
      assert_equal expected, suggest(typed), typed
    end
  end

  test "names that hold what was typed come first" do
    assert_equal [ "Sukker", "Vanille sukker" ], suggest("sukker")
  end

  test "another kind, a short word or nothing gets no suggestion" do
    [ "brunt sukker", "brunsukker", "gen", "i", " ", "æggeblomme" ].each do |typed|
      assert_empty suggest(typed), typed
    end
  end

  test "keeps to the limit and to long input" do
    assert_equal [ "Fløde" ], IngredientSuggestions.for("fløde", NAMES, limit: 1)
    assert_empty suggest("x" * 10_000)
  end

  private

  def suggest(typed)
    IngredientSuggestions.for(typed, NAMES)
  end
end
