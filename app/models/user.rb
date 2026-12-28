# frozen_string_literal: true

class User < ApplicationRecord
  # == Enums ================================================================
  enum :role, { standard: 0, admin: 1 }, default: :standard

  # == Associations ========================================================
  has_many :recipes,
    dependent: :restrict_with_error,
    inverse_of: :user
  has_many :api_keys, dependent: :destroy

  # == Validations ==========================================================
  validates :email, presence: true, uniqueness: { case_sensitive: false }
  # The language the user chose, or nil to follow the browser.
  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }, allow_nil: true

  # How long a new account has to confirm its e-mail address.
  CONFIRMATION_DEADLINE = 31.days

  # Removes accounts that never confirmed their address. Administrators, disabled
  # accounts and anyone with recipes are kept.
  # @return [Integer] how many were removed
  def self.delete_unconfirmed
    owners = Recipe.unscoped.where.not(user_id: nil).select(:user_id)
    standard.where(confirmed_at: nil, disabled_at: nil, created_at: ...CONFIRMATION_DEADLINE.ago)
      .where.not(id: owners).to_a.count(&:destroy)
  end

  # A disabled account cannot sign in, not even after confirming its address again.
  def active_for_authentication? = super && disabled_at.nil?

  def inactive_message = disabled_at ? :disabled : super

  # Letters such as "å" take more than one byte (see password_length in devise.rb).
  validate do
    limit = Devise.password_length.max
    errors.add(:password, :too_many_bytes, count: limit) if password && password.length <= limit && password.bytesize > limit
  end

  # Without an administrator nobody can reach the admin pages again.
  def last_admin?
    admin? && User.admin.one?
  end

  # == Devise Configuration =================================================
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable, :registerable,
    :recoverable, :rememberable, :trackable, :validatable,
    :confirmable, :lockable, :timeoutable
end
