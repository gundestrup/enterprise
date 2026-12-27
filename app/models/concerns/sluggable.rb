# frozen_string_literal: true

# Provides consistent slug generation, validation, and lookup using FriendlyId
#
# Example:
#   class Post < ApplicationRecord
#     include Sluggable
#   end
module Sluggable
  extend ActiveSupport::Concern

  # Constants for slug validation
  SLUG_FORMAT = /\A[a-z0-9-]+\z/
  SLUG_MAX_LENGTH = 110

  included do
    extend FriendlyId

    # With :history an address from before a rename still finds the record.
    friendly_id :name, use: [ :slugged, :finders, :history ]

    # Records that were imported, or made before the history was kept, have no
    # row for the address they are about to lose.
    before_update -> { slugs.find_or_create_by!(slug: slug_in_database) },
      if: -> { slug_changed? && slug_in_database.present? }

    # Validations
    validates :slug,
      format: {
        with: SLUG_FORMAT,
        message: :invalid_slug
      },
      uniqueness: true,
      length: { maximum: SLUG_MAX_LENGTH },
      allow_blank: true

    # Overrides must live inside `included do` — friendly_id includes
    # FriendlyId::Slugged into the model *after* this concern, so methods
    # defined at module level are shadowed by Slugged's defaults.
    def should_generate_new_friendly_id?
      name_changed? || slug.blank? || super
    end

    # The Danish spelling whatever the language of the request (ø becomes oe), so
    # that an address does not depend on who saved the record.
    def normalize_friendly_id(value)
      I18n.with_locale(:da) { super }
    end

    # The stored slug: after a refused rename, the form must still lead to the record.
    def to_param
      slug_in_database.presence || slug.presence || super
    end

    # An address is taken if another record has it now or had it before. The
    # method this replaces, in FriendlyId::History, overlooks records without history.
    def scope_for_slug_generator
      self.class.unscoped.friendly.where.not(id:)
    end
    private :scope_for_slug_generator
  end
end
