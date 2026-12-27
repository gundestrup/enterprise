# frozen_string_literal: true

# Timestamped copies of the database beside it in storage/backups, taken before
# every deploy. They undo a bad migration; they do not replace a backup kept on
# another machine.
class DatabaseBackup
  KEEP = 20

  # Returns the new copy, or nil when there is no database yet.
  def self.create(database: ActiveRecord::Base.connection_db_config.database, directory: Rails.root.join("storage/backups"))
    return unless Rails.root.join(database).size?

    path = DumpAnonymizer.dump(to: directory.join("pre-deploy-#{Time.current.strftime('%Y%m%d-%H%M%S')}.sqlite3"))
    # Last, so a failed backup never costs an older one.
    directory.glob("pre-deploy-*.sqlite3").sort[0...-KEEP].each(&:delete)
    path
  end
end
