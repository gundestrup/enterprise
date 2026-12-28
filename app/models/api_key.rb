# frozen_string_literal: true

# Lets a program use the API as +user+, with that user's rights and no more. The key itself
# is only known when it is made (+token+). A plain SHA-256 is enough to store, because the
# key is long and random, unlike a password.
class ApiKey < ApplicationRecord
  PREFIX = "enterprise_" # so that people and secret scanners recognise it
  USE_PRECISION = 5.minutes

  belongs_to :user

  attr_reader :token

  validates :name, presence: true, length: { maximum: 100 }
  validates :expires_on, comparison: { greater_than_or_equal_to: -> { Date.current } }, allow_nil: true, on: :create

  before_create :generate_token

  # @return [ApiKey, nil] nil for an unknown or expired key, and when its user may not sign in
  def self.authenticate(token)
    return if token.blank?

    key = includes(:user).find_by(token_digest: digest(token))
    return if key.nil? || key.expired? || !key.user&.active_for_authentication?

    key.tap(&:record_use)
  end

  def self.digest(token) = Digest::SHA256.hexdigest(token)

  # Works to the end of its last day.
  def expired? = expires_on.present? && expires_on.past?

  # Not on every request: that would be a write for each read.
  def record_use
    update_columns(last_used_at: Time.current) if last_used_at.nil? || last_used_at < USE_PRECISION.ago
  end

  private

  def generate_token
    @token = PREFIX + SecureRandom.base58(40)
    self.token_digest = self.class.digest(@token)
    self.token_hint = @token.last(4)
  end
end
