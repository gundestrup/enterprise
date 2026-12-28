# frozen_string_literal: true

module Api
  module V1
    class IngredientsController < BaseController
      def index
        render_page(Ingredient.containing(search_term, "ingredients.name")) { summary(it) }
      end

      def show
        render json: { data: summary(Ingredient.find(params[:id])) }
      end

      private

      def summary(record)
        { id: record.id, name: record.name, recipes_count: record.recipes_active_count, url: ingredient_url(record) }
      end
    end
  end
end
