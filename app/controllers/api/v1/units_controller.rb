# frozen_string_literal: true

module Api
  module V1
    class UnitsController < BaseController
      def index
        render_page(Unit.search(search_term)) { summary(it) }
      end

      def show
        render json: { data: summary(Unit.find(params[:id])) }
      end

      private

      def summary(record)
        { id: record.id, name: record.name, description: record.description }
      end
    end
  end
end
