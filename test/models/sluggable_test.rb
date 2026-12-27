# frozen_string_literal: true

require "test_helper"

class SluggableTest < ActiveSupport::TestCase
  test "the address is spelled the Danish way in every language" do
    slugs = I18n.available_locales.map do |locale|
      I18n.with_locale(locale) { create_category(name: "Rødgrød På Æble #{locale}").slug }
    end

    assert_equal I18n.available_locales.map { "roedgroed-paa-aeble-#{it}" }, slugs
  end

  test "a rename keeps the Danish spelling" do
    category = create_category(name: "Soups")

    I18n.with_locale(:en) { category.update!(name: "Smørrebrød") }

    assert_equal "smoerrebroed", category.slug
  end

  # /recipes/search and /recipes/deleted are pages, so such a record could not be opened.
  test "a name that would hide behind a page is refused" do
    [ Recipe, Category, Ingredient, Unit ].product(%w[Search deleted New]).each do |model, name|
      record = model.new(name:)

      assert_not record.valid?, "#{model} #{name}"
      assert_includes record.errors.full_messages, "Name is reserved", "#{model} #{name}"
    end
  end

  test "every page beside the records has a reserved name" do
    sluggable = %w[recipes categories ingredients units]
    pages = Rails.application.routes.routes.filter_map do |route|
      route.path.spec.to_s[%r{\A/(?:#{sluggable.join("|")})/([a-z_]+)\(}, 1]
    end

    assert_includes pages, "deleted"
    assert_empty pages.uniq - Recipe.friendly_id_config.reserved_words
  end
end
