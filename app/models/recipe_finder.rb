# frozen_string_literal: true

# Finds recipes by their ingredients. Each chosen ingredient is one the recipe
# must have, one that is nice to have, or one it must not have. The most chosen
# ingredients come first, then the fewest others that are needed.
class RecipeFinder
  ROLES = %i[must want avoid].freeze
  MAX_CHOSEN = 30 # of each

  # +has+ are the chosen ingredients the recipe uses, +needs+ the others that are
  # not basics.
  Match = Data.define(:recipe, :has, :needs)

  attr_reader :category, :chosen

  # +chosen+ holds ingredient slugs for each role. An unknown one is skipped, and
  # one that is given twice keeps its first role.
  def initialize(chosen, category: nil)
    @category = Category.find_by(slug: category) if category.present?
    taken = []
    @chosen = ROLES.index_with do |role|
      slugs = Array(chosen[role]).grep(String).first(MAX_CHOSEN)
      (Ingredient.where(slug: slugs).to_a - taken).tap { taken.concat(it) }
    end
  end

  def searching?
    chosen.values.any?(&:present?)
  end

  # What the address of this search holds.
  def to_params
    chosen.transform_values { |ingredients| ingredients.map(&:slug).presence }
      .merge(category: category&.slug).compact
  end

  def matches
    @matches ||= searching? ? find : []
  end

  private

  def find
    must, want, avoid = chosen.values_at(*ROLES).map { |ingredients| ingredients.map(&:id) }
    recipes = category ? Recipe.where(category:) : Recipe.all
    used = Meal.where(recipe_id: recipes.select(:id)).joins(:ingredient)
      .pluck(:recipe_id, "ingredients.id", "ingredients.name", "ingredients.basic")
      .group_by(&:first)

    found = recipes.includes(:category).filter_map do |recipe|
      rows = used.fetch(recipe.id, [])
      ids = rows.map(&:second)
      next unless (must - ids).empty? && (avoid & ids).empty?

      has, others = rows.partition { (must + want).include?(it.second) }
      next if has.empty? && (must + want).any?

      Match.new(recipe:, has: has.map(&:third).sort, needs: others.reject(&:fourth).map(&:third).sort)
    end

    found.sort_by { [ -it.has.size, it.needs.size, it.recipe.name.downcase ] }
  end
end
