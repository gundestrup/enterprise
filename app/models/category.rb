# frozen_string_literal: true

class Category < ApplicationRecord
  include Sluggable
  include SoftDeletable

  # == Constants ============================================================
  MIN_NAME_LENGTH = 2
  MAX_NAME_LENGTH = 100

  # == Associations =========================================================
  has_many :recipes,
    dependent: :restrict_with_error,
    inverse_of: :category
  # == Validations ==========================================================
  with_options presence: true do
    validates :name,
      uniqueness: { case_sensitive: false },
      length: { minimum: MIN_NAME_LENGTH, maximum: MAX_NAME_LENGTH }
  end

  # == Scopes ==============================================================
  scope :ordered, -> { order(name: :asc) }

  # Default scope for all queries
  default_scope { ordered }

  # == Callbacks ============================================================
  before_validation :strip_name
  # The association only sees recipes that are not deleted; those can still be
  # restored, so they keep the category from being removed for good.
  before_destroy :keep_while_deleted_recipes_use_it, prepend: true

  # == Class Methods =======================================================
  def self.search(term)
    term.present? ? containing(term, "categories.name") : all
  end

  # == Instance Methods ====================================================
  # (Soft delete methods are provided by the SoftDeletable concern)

  private

  def keep_while_deleted_recipes_use_it
    # A soft delete saves instead of running this; only a permanent delete does.
    return unless Recipe.unscoped.deleted.exists?(category_id: id)

    errors.add(:base, :used_by_deleted_recipes)
    throw :abort
  end

  # Normalize the category name by stripping whitespace and capitalizing each word
  # @return [void]
  def strip_name
    return if name.blank?

    self.name = name.strip
    self.name = name.split.map(&:capitalize).join(" ") if name_changed?
  end
end
