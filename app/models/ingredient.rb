# frozen_string_literal: true

class Ingredient < ApplicationRecord
  # == Includes ============================================================
  include Sluggable
  include SoftDeletable

  # == Constants ===========================================================
  NAME_MIN_LENGTH = 2
  NAME_MAX_LENGTH = 100

  # == Associations ========================================================
  has_many :meals,
    dependent: :destroy,
    inverse_of: :ingredient

  # Active recipes through non-deleted meals
  has_many :recipes,
    through: :meals

  has_rich_text :description

  # Recipes are searchable by ingredient name.
  # Their cards list the ingredient names, so they are touched too.
  after_update_commit -> { recipes.find_each { |recipe| recipe.touch && recipe.reindex } },
    if: -> { saved_change_to_name? || saved_change_to_deleted_at? }

  # == Validations =========================================================
  with_options presence: true do
    validates :name,
      uniqueness: { case_sensitive: false },
      length: { minimum: NAME_MIN_LENGTH, maximum: NAME_MAX_LENGTH }
  end

  # == Scopes ==============================================================
  scope :alphabetical, -> { order(name: :asc) }
  # Added by a user; an administrator has not looked at it yet.
  scope :pending, -> { where(approved: false) }

  # == Default Scope =======================================================
  default_scope { alphabetical }

  # == Callbacks ===========================================================
  before_destroy :check_for_associated_recipes, prepend: true
  after_destroy { Meal.unscoped.where(ingredient_id: id).delete_all }

  # == Class Methods =======================================================
  # Counts the recipes that use each ingredient and are not soft deleted.
  def self.refresh_active_counts(ids = unscoped.select(:id))
    unscoped.where(id: ids).find_each do |ingredient|
      count = Meal.unscoped.active.where(ingredient_id: ingredient.id)
        .joins(:recipe).merge(Recipe.unscoped.active).count
      ingredient.update_columns(recipes_active_count: count, updated_at: Time.current)
    end
  end

  # == Instance Methods ====================================================
  # (Soft delete methods are provided by the SoftDeletable concern)

  private

  # Prevent deletion if there are associated recipes
  # @raise [ActiveRecord::RecordNotDestroyed] if there are associated recipes
  # @return [void]
  def check_for_associated_recipes
    return if recipes_count.zero?

    errors.add(:base, :used_by_recipes)
    throw :abort
  end
end
