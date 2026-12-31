# frozen_string_literal: true

# "Did you mean" for a recipe search that found nothing. A word that finds no
# recipe is swapped for the nearest word in the recipe and ingredient names. The
# result is offered only if searching for it finds something.
class RecipeSpelling
  MAX_WORDS = 6

  def self.correct(term)
    words = term.to_s.scan(/[[:word:]]+/).first(MAX_WORDS)
    return if words.empty?

    known = nil
    corrected = words.map do |word|
      next word if Recipe.search(word).exists?

      IngredientSuggestions.for(word, known ||= vocabulary, limit: 1).first or return
    end

    better = corrected.join(" ")
    better if corrected != words && Recipe.search(better).exists?
  end

  def self.vocabulary
    names = Recipe.pluck(:name) + Ingredient.joins(:recipes).merge(Recipe.all).distinct.pluck(:name)
    names.flat_map { it.downcase.scan(/[[:word:]]{3,}/) }.uniq
  end
  private_class_method :vocabulary
end
