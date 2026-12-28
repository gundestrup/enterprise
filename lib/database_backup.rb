# frozen_string_literal: true

# Copies of the database. SQLite makes them itself, so they are consistent while the app
# runs. Those in storage/backups are taken before every deploy: they undo a bad migration,
# but do not replace a backup kept on another machine.
class DatabaseBackup
  KEEP = 20

  # Copies the whole database to a new file that only its owner can read.
  # @return [Pathname]
  def self.dump(to:)
    path = Pathname(to)
    raise "#{path} exists; choose another name" if path.exist?

    path.dirname.mkpath
    connection = ActiveRecord::Base.connection
    connection.execute("VACUUM INTO #{connection.quote(path.to_s)}")
    path.chmod(0o600)
    path
  end

  # Returns the new copy, or nil when there is no database yet.
  def self.create(database: ActiveRecord::Base.connection_db_config.database, directory: Rails.root.join("storage/backups"))
    return unless Rails.root.join(database).size?

    path = dump(to: directory.join("pre-deploy-#{Time.current.strftime('%Y%m%d-%H%M%S')}.sqlite3"))
    # Last, so a failed backup never costs an older one.
    directory.glob("pre-deploy-*.sqlite3").sort[0...-KEEP].each(&:delete)
    path
  end
end
