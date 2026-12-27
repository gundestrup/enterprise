# frozen_string_literal: true

class User < ApplicationRecord
  # == Enums ================================================================
  enum :role, { standard: 0, admin: 1 }, default: :standard

  # == Associations ========================================================
  has_many :recipes,
    dependent: :restrict_with_error,
    inverse_of: :user

  # == Validations ==========================================================
  validates :email, presence: true, uniqueness: { case_sensitive: false }
  # The language the user chose, or nil to follow the browser.
  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }, allow_nil: true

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
