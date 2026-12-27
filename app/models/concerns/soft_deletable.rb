# frozen_string_literal: true

# Provides soft delete functionality for models
#
# Example:
#   class Post < ApplicationRecord
#     include SoftDeletable
#   end
module SoftDeletable
  extend ActiveSupport::Concern

  included do
    # Scopes
    scope :active, -> { where(deleted_at: nil) }
    scope :deleted, -> { where.not(deleted_at: nil) }
    scope :inactive, -> { deleted }
    # Default scope to only show non-deleted records
    default_scope { active }
  end

  # Soft delete the record. Saving (without validation) keeps counter caches
  # and touches running.
  # @return [Boolean] true if successful, false otherwise
  def soft_delete
    self.deleted_at = Time.current
    save(validate: false)
  end

  # Restore a soft-deleted record
  # @return [Boolean] true if successful, false otherwise
  def restore
    self.deleted_at = nil
    save(validate: false)
  end

  # Check if the record is soft-deleted
  # @return [Boolean] true if deleted, false otherwise
  def deleted?
    deleted_at.present?
  end

  # Check if the record has been deleted for more than 30 days
  # @return [Boolean] true if deleted more than 30 days ago
  def aged_deletion?
    deleted? && deleted_at < 30.days.ago
  end

  # Permanently delete the record (bypass soft delete)
  # @return [Boolean] false if a destroy callback refused
  def permanent_delete
    deleted = transaction do
      run_callbacks(:destroy) do
        self.class.unscoped { self.class.where(id: id).delete_all }
        true
      end
    end
    return false unless deleted

    @destroyed = true
    freeze
    true
  end

  # Soft delete, except when a parent is being permanently deleted and takes
  # its dependents with it.
  def destroy
    destroyed_by_association ? permanent_delete : soft_delete
  end

  # Override the default delete method to use soft delete
  def delete
    soft_delete
  end

  # Override the default reload method to include soft-deleted records
  def reload(options = nil)
    self.class.unscoped { super }
  end

  # Class methods that will be available on the including class
  module ClassMethods
    # Override the default delete_all method to use soft delete
    def delete_all
      update_all(deleted_at: Time.current, updated_at: Time.current)
    end

    # Override the default destroy_all method to use soft delete
    def destroy_all
      find_each(&:soft_delete)
    end
  end
end
