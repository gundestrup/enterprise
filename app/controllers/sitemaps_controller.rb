# frozen_string_literal: true

# The public pages, for search engines.
class SitemapsController < ApplicationController
  before_action :cache_for_everyone

  def show
    @records = [ Recipe, Category, Ingredient ].flat_map { it.order(:id).to_a }
    fresh_when @records, public: true
  end
end
