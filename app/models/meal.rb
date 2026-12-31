# frozen_string_literal: true

class Meal < ApplicationRecord
  include SoftDeletable

  # == Associations ========================================================
  belongs_to :recipe
  belongs_to :ingredient,
    class_name: "Ingredient"

  belongs_to :unit

  # == Counter Culture Configuration =======================================
  # Counter cache for recipes and ingredients
  # Recipies update
  counter_culture :recipe, column_name: :ingredients_count,
    touch: true
  counter_culture :recipe,
    column_name: ->(record) { "ingredients_active_count" if record.deleted_at.nil? },
    column_names: -> { { "meals.deleted_at IS NULL" => "ingredients_active_count" } },
    touch: true
  # Ingredients update
  counter_culture :ingredient, column_name: :recipes_count

  counter_culture :ingredient,
    column_name: ->(record) { "recipes_active_count" if record.deleted_at.nil? },
    column_names: -> { { "meals.deleted_at IS NULL" => "recipes_active_count" } },
    touch: true

  # == Callbacks ============================================================
  before_validation :normalize_quantity
  # == Search ===============================================================
  # The recipe's search entry lists its ingredients. Touching the recipe does
  # not refresh it, and a freshly loaded recipe sees the committed rows.
  # A permanent delete only runs the destroy callbacks.
  after_commit :reindex_recipe
  after_destroy :reindex_recipe

  # == Validations ==========================================================
  # belongs_to already requires the recipe, ingredient and unit. A blank quantity
  # is only said to be missing, not also out of range.
  validates :quantity, presence: true
  validates :quantity, numericality: {
    greater_than: 0,
    less_than: 1_000_000,
    message: :quantity_range
  }, allow_blank: true

  # Ensure an ingredient is only used once per recipe (even if soft-deleted)
  validates :ingredient_id, uniqueness: {
    scope: :recipe_id,
    message: :already_in_recipe
  }

  private

  def reindex_recipe
    Recipe.find_by(id: recipe_id)&.reindex
  end

  # Normalize quantity to 2 decimal places
  def normalize_quantity
    self.quantity = quantity.to_f.round(2) if quantity.present?
  end
end
