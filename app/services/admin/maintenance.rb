module Admin
  # Repairs derived data. Used by the dashboard and the maintenance rake tasks.
  class Maintenance
    SLUGGED = [ Category, Recipe, Ingredient, Unit ].freeze

    def self.update_counters
      Recipe.counter_culture_fix_counts
      Meal.counter_culture_fix_counts
      # counter_culture cannot skip the meals of soft-deleted recipes.
      Ingredient.refresh_active_counts
    end

    def self.regenerate_slugs(models = SLUGGED)
      models.each do |model|
        model.find_each do |record|
          record.slug = nil
          record.save(validate: false)
        end
      end
    end
  end
end
