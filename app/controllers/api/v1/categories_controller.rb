# frozen_string_literal: true

module Api
  module V1
    class CategoriesController < BaseController
      def index
        render_page(Category.search(search_term)) { summary(it) }
      end

      def show
        render json: { data: summary(Category.find(params[:id])) }
      end

      private

      def summary(record)
        { id: record.id, name: record.name, recipes_count: record.recipes_active_count, url: category_url(record) }
      end
    end
  end
end
