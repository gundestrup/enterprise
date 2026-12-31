# frozen_string_literal: true

module Api
  module V1
    # Recipes are public on the site, so every key may read them all.
    class RecipesController < BaseController
      # ?q= searches as the site does. ?category= takes a category's id or slug.
      def index
        recipes = search_term.present? ? Recipe.search(search_term) : Recipe.order(:name)
        recipes = recipes.where(category_id: Category.find(params[:category]).id) if params[:category].present?

        render_page(recipes.includes(:category)) { summary(it) }
      end

      def show
        recipe = Recipe.includes(:category, meals: %i[ingredient unit]).find(params[:id])

        render json: { data: summary(recipe).merge(details(recipe)) }
      end

      private

      def summary(recipe)
        { id: recipe.id, name: recipe.name, url: recipe_url(recipe),
          category: { id: recipe.category_id, name: recipe.category&.name },
          preparation_minutes: recipe.time_prep, work_minutes: recipe.time_work, servings: recipe.servings,
          updated_at: recipe.updated_at }
      end

      def details(recipe)
        { description: recipe.description_text, freezeable: recipe.freezeable,
          nutrition: { kcal: recipe.kcal, kj: recipe.kj, fat_energy: recipe.fe },
          ingredients: recipe.meals.map { ingredient(it) } }
      end

      def ingredient(meal)
        { id: meal.ingredient_id, name: meal.ingredient&.name, quantity: meal.quantity.to_f, unit: meal.unit&.name }
      end
    end
  end
end
