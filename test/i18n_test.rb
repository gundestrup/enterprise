# frozen_string_literal: true

require "test_helper"
require "i18n/tasks"

# Both languages must have every text the code asks for, and no text may be
# left unused. Fix with: bundle exec i18n-tasks missing / unused
class I18nTest < ActiveSupport::TestCase
  include Rails::Dom::Testing::Assertions

  setup { @i18n = I18n::Tasks::BaseTask.new }

  test "every language of the app is checked" do
    assert_equal I18n.available_locales.map(&:to_s).sort, @i18n.locales.sort
  end

  test "no translation is missing" do
    missing = @i18n.missing_locale_forest

    assert_empty missing, "Missing translations:\n#{missing.inspect}"
  end

  test "no translation is unused" do
    unused = @i18n.unused_locale_forest

    assert_empty unused, "Unused translations:\n#{unused.inspect}"
  end

  test "every field that can have an error has a name in every language" do
    Rails.application.eager_load!
    unnamed = I18n.available_locales.product(ApplicationRecord.descendants).flat_map do |locale, model|
      fields = model.validators.grep(ActiveModel::EachValidator).flat_map(&:attributes).uniq
      fields.reject { |field| field_named?(locale, model, field) }.map { |field| "#{locale}: #{model}##{field}" }
    end

    assert_empty unnamed
  end

  test "the error pages have a Danish text" do
    Rails.public_path.glob("[45]*.html").each do |page|
      assert_select Nokogiri::HTML5(page.read), "p[lang=da]", { count: 1 }, page.basename.to_s
    end
  end

  test "translation files are normalized" do
    paths = @i18n.non_normalized_paths

    assert_empty paths, "Run: bundle exec i18n-tasks normalize\n#{paths.inspect}"
  end

  test "interpolation variables are the same in every language" do
    inconsistent = @i18n.inconsistent_interpolations_locale_forest

    assert_empty inconsistent, "Different variables:\n#{inconsistent.inspect}"
  end

  private

  def field_named?(locale, model, field)
    [ "activerecord.attributes.#{model.model_name.i18n_key}.#{field}", "attributes.#{field}" ]
      .any? { |key| I18n.exists?(key, locale, fallback: false) }
  end
end
