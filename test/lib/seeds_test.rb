# frozen_string_literal: true

require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  MODELS = [ Category, Ingredient, Unit ].freeze
  LISTS = YAML.safe_load_file(Rails.root.join("db/seeds.yml"))

  test "an empty database gets every record in Danish" do
    seed "da"

    assert_equal LISTS.values.map(&:size), MODELS.map(&:count)
    assert_equal "Hovedret", Category.friendly.find("hovedret").name
    assert Ingredient.exists?(name: "Hvedemel")
    spoon = Unit.find_by!(name: "spsk.")
    assert_equal "spiseske, 15 ml", spoon.description
    assert spoon.drinks
    assert_equal 0, Recipe.count
    assert_equal 0, User.count
  end

  test "an empty database gets every record in English" do
    seed "en"

    assert_equal LISTS.values.map(&:size), MODELS.map(&:count)
    assert Category.exists?(name: "Main Course")
    assert Ingredient.exists?(name: "Wheat flour")
    assert_equal "tablespoon, 15 ml", Unit.find_by!(name: "tbsp.").description
  end

  test "English is used when no language is set" do
    seed ""

    assert Category.exists?(name: "Main Course")
  end

  test "none leaves the database empty" do
    seed "none"

    assert_equal [ 0, 0, 0 ], MODELS.map(&:count)
  end

  test "a second run in another language adds nothing" do
    seed "da"

    assert_no_difference(-> { MODELS.sum(&:count) }) { seed "en" }
  end

  test "a database with one deleted record is not empty" do
    create_category(name: "Mine").destroy
    seed "da"

    assert_equal [ 0, 0, 0 ], MODELS.map(&:count)
  end

  test "an unknown language is refused" do
    error = assert_raises(RuntimeError) { seed "de" }

    assert_equal "SEED_LANGUAGE is de; use en, da or none", error.message
    assert_equal [ 0, 0, 0 ], MODELS.map(&:count)
  end

  private

  def seed(language)
    before = ENV["SEED_LANGUAGE"]
    ENV["SEED_LANGUAGE"] = language
    load Rails.root.join("db/seeds.rb")
  ensure
    ENV["SEED_LANGUAGE"] = before
  end
end
