# frozen_string_literal: true

class Unit < ApplicationRecord
  include SoftDeletable

  # == Constants ============================================================
  MIN_NAME_LENGTH = 2
  MAX_NAME_LENGTH = 50
  VALID_NAME_REGEX = /\A[\p{Word}\s\-.]+\z/

  enum :system, { metric: 0, imperial: 1, other: 2 }

  # == Extensions ===========================================================
  include Sluggable

  # == Validations ==========================================================
  with_options presence: true do
    validates :name,
      length: { in: MIN_NAME_LENGTH..MAX_NAME_LENGTH },
      format: { with: VALID_NAME_REGEX, message: :invalid_unit_name }

    validates :position,
      numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  end

  validates :description,
    length: { maximum: 1000 },
    allow_blank: true

  # Deleted units keep their name, as in the database's unique index: they can
  # still be restored.
  validates :name, uniqueness: { case_sensitive: false }

  # == Associations =========================================================
  belongs_to :created_by, class_name: "User", optional: true
  has_many :meals,
    dependent: :restrict_with_error,
    inverse_of: :unit
  has_many :ingredients, through: :meals

  # Slug validations are handled by FriendlyId

  # == Scopes ==============================================================
  default_scope { order(position: :asc, name: :asc) }
  scope :ordered, -> { order(:name) }

  # == Callbacks ============================================================
  before_validation :normalize_name

  # == Class Methods =======================================================
  def self.search(term)
    return all if term.blank?

    containing(term, "units.name", "units.description")
  end

  # == Instance Methods =====================================================

  private

  # Normalize the name by stripping whitespace and ensuring consistent formatting
  # @return [void]
  def normalize_name
    return unless name.present?

    self.name = name.strip.squeeze(" ")
  end
end
