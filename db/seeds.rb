# frozen_string_literal: true

# Gives a new site its first categories, ingredients and units (db/seeds.yml), in the
# language of SEED_LANGUAGE. bin/rails db:prepare runs this for a new database and
# bin/rails db:seed at any time; nothing is added once there are records, deleted ones
# included, so a site never gets both languages or loses its own data.
language = ENV["SEED_LANGUAGE"].presence || I18n.default_locale.to_s
languages = I18n.available_locales.map(&:to_s)

if language != "none"
  raise "SEED_LANGUAGE is #{language}; use #{languages.join(', ')} or none" unless languages.include?(language)

  if [ Category, Ingredient, Unit, Recipe ].none? { it.unscoped.exists? }
    seeds = YAML.safe_load_file(File.join(__dir__, "seeds.yml"), symbolize_names: true)

    ApplicationRecord.transaction do
      { categories: Category, ingredients: Ingredient, units: Unit }.each do |list, model|
        seeds.fetch(list).each do |values|
          # Names and descriptions have one text per language; the rest is the same in all.
          model.create!(values.transform_values { it.is_a?(Hash) ? it.fetch(language.to_sym) : it })
        end
      end
    end
  end
end
