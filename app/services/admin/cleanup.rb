module Admin
  # Permanently removes records that were soft deleted more than 30 days ago, and
  # accounts that were not confirmed in time, and errors not seen for 90 days.
  # Then updates the row statistics SQLite uses to choose indexes.
  # Used by the cleanup job and the maintenance rake task.
  class Cleanup
    MODELS = [ Recipe, Ingredient, Category, Unit ].freeze

    def self.call
      removed = MODELS.to_h do |model|
        count = model.unscoped.deleted.where(deleted_at: ...30.days.ago).to_a.count(&:permanent_delete)
        [ model.model_name.plural.to_sym, count ]
      end
      removed[:users] = User.delete_unconfirmed
      removed[:errors] = RailsErrorDashboard::RetentionCleanupJob.perform_now.to_i
      update_query_statistics
      removed
    end

    # 0x10002: look at every table, not only those this connection has queried.
    def self.update_query_statistics
      ApplicationRecord.with_connection { |connection| connection.execute("PRAGMA optimize=0x10002") }
    end
    private_class_method :update_query_statistics
  end
end
