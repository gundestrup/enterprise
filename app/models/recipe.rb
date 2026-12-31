# frozen_string_literal: true

class Recipe < ApplicationRecord
  include SoftDeletable

  # == Constants ============================================================
  MIN_NAME_LENGTH = 2
  MAX_NAME_LENGTH = 100
  NUMBERS = 0..999_999 # nutrition and minutes
  SERVINGS = 1..999

  # == Extensions ============================================================
  include Sluggable
  include ActiveRecord::Searchable

  # Full-text index (SQLite FTS5), ranked with name matches first.
  searchable do
    field :name, weight: 2.0
    field :description, via: :description_text
    field :ingredients, via: :ingredient_names
  end

  # == Validations ===========================================================
  with_options presence: true do
    validates :name,
      uniqueness: { case_sensitive: false },
      length: { in: MIN_NAME_LENGTH..MAX_NAME_LENGTH }

    validates :category, :user
  end

  validates :kj, :kcal, :fe, :time_prep, :time_work,
    numericality: { only_integer: true, greater_than_or_equal_to: NUMBERS.min, less_than_or_equal_to: NUMBERS.max },
    allow_nil: true
  validates :servings,
    numericality: { only_integer: true, greater_than_or_equal_to: SERVINGS.min, less_than_or_equal_to: SERVINGS.max },
    allow_nil: true

  # == Relationships ==========================================================
  belongs_to :category,
    touch: true

  belongs_to :user,
    touch: true

  # Main meals association with soft-delete scope
  has_many :meals, dependent: :destroy
  has_many :ingredients, through: :meals

  has_rich_text :description

  # == Cache counter =======================================================
  # Counter cache for all recipes in category
  counter_culture :category,
    column_name: :recipes_count
  # Counter cache for active recipes (non-deleted)
  counter_culture :category,
    column_name: ->(record) { "recipes_active_count" if record.deleted_at.nil? },
    column_names: -> { { "recipes.deleted_at IS NULL" => "recipes_active_count" } }
  # Users update
  counter_culture :user, column_name: :recipes_count
  counter_culture :user,
    column_name: ->(record) { "recipes_active_count" if record.deleted_at.nil? },
    column_names: -> { { "recipes.deleted_at IS NULL" => "recipes_active_count" } },
    touch: true

  # == Scopes ==============================================================
  # == Search ===============================================================
  # Every word must be in the name, description or an ingredient's name, also
  # inside a longer word.
  # The index works from three letters; shorter words are matched without it.
  def self.search(term)
    words = term.to_s.scan(/[[:word:]]+/)
    return none if words.empty?
    return super if words.all? { it.length >= 3 }

    words.reduce(all) do |found, word|
      matches = unscoped.left_outer_joins(:rich_text_description)
        .containing(word, "recipes.name", "action_text_rich_texts.body")
      used_in = Meal.joins(:ingredient).containing(word, "ingredients.name")
      found.where(id: matches.select(:id)).or(found.where(id: used_in.select(:recipe_id)))
    end
  end

  # == Callbacks ============================================================
  before_validation :normalize_name

  after_save :refresh_ingredient_counts, if: :saved_change_to_deleted_at?
  # dependent: :destroy only loads live meals
  after_destroy { Meal.unscoped.where(recipe_id: id).delete_all }
  after_destroy :remove_from_search_index

  # == Instance Methods =====================================================

  # The category and ingredients may have been deleted after the recipe was.
  # A restored recipe needs them, so they come back with it.
  def restore
    transaction do
      Category.unscoped.deleted.where(id: category_id).find_each(&:restore)
      Ingredient.unscoped.deleted.where(id: Meal.where(recipe_id: id).select(:ingredient_id)).find_each(&:restore)
      super
    end
  end

  # The description without its HTML, for the search index.
  def description_text
    description.to_plain_text
  end

  # One per line, so that a search cannot match across two names.
  def ingredient_names
    Meal.where(recipe_id: id).joins(:ingredient).pluck("ingredients.name").join("\n")
  end

  private

  def normalize_name
    self.name = name.to_s.squish if name.present?
  end

  def refresh_ingredient_counts
    Ingredient.refresh_active_counts(Meal.unscoped.where(recipe_id: id).select(:ingredient_id))
  end
end
