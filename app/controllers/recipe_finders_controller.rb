# Finds recipes by their ingredients. Open to everyone, and the whole search is in
# the address, so that it can be kept or shared.
class RecipeFindersController < ApplicationController
  def show
    @finder = RecipeFinder.new(chosen_params, category: params[:category].to_s)
    return add if params[:role].present?

    @pagy, @matches = pagy(:offset, @finder.matches, limit: 12)
  end

  private

  def chosen_params
    RecipeFinder::ROLES.index_with { Array(params[it]) }
  end

  # The form adds one ingredient to a role, and leads to the address of the
  # search with it. A name that is not exact gets suggestions instead.
  def add
    name = params[:ingredient].to_s.squish
    role = RecipeFinder::ROLES.find { it.to_s == params[:role] }
    found = Ingredient.where("unicode_lower(ingredients.name) = ?", name.downcase).first

    if role && found
      chosen = @finder.to_params
      RecipeFinder::ROLES.each { chosen[it] = Array(chosen[it]) - [ found.slug ] }
      chosen[role] += [ found.slug ]
      redirect_to find_recipes_path(chosen.compact_blank)
    else
      @unknown = name.presence
      @suggestions = @unknown ? IngredientSuggestions.for(name, limit: 12) : []
      @pagy, @matches = pagy(:offset, @finder.matches, limit: 12)
    end
  end
end
