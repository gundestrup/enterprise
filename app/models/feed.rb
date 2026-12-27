# frozen_string_literal: true

class Feed < ApplicationRecord
  positioned
  default_scope { order(position: :asc) }

  # Validations
  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :link, presence: true, uniqueness: true, format: { with: /\A#{URI::DEFAULT_PARSER.make_regexp(%w[http https])}\z/, message: :invalid_url }
  validates :description, presence: true
end
