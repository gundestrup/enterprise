# frozen_string_literal: true

# Copies the whole database to a file, and makes a copy that holds no personal
# data, for tests and demos. The copy is made by SQLite itself, so it is
# consistent while the app runs. The recipes stay as they are; only the people
# are replaced. Free text in recipe descriptions is not checked.
class DumpAnonymizer
  def self.dump(to:)
    path = Pathname(to)
    raise "#{path} exists; choose another name" if path.exist?

    path.dirname.mkpath
    connection = ActiveRecord::Base.connection
    connection.execute("VACUUM INTO #{connection.quote(path.to_s)}")
    path.chmod(0o600)
    path
  end

  # The first administrator becomes "Test Admin" and the others "Test User 2", "Test User 3"
  # and so on, with a random address at example.test, where no mail can arrive, and
  # the same password.
  # @return [Hash{String => String}] name to e-mail address
  def self.anonymize(path, password:)
    hash = User.new(password: password).encrypted_password
    admin = User.roles.fetch("admin")
    people = {}
    database = SQLite3::Database.new(path.to_s)
    database.transaction do
      # The old addresses must be out of the way of the unique index.
      database.execute("UPDATE users SET email = 'old-' || id")
      database.execute("SELECT id, role FROM users ORDER BY role = ? DESC, id", [ admin ]).each.with_index(1) do |(id, role), number|
        name = [ "Test", role == admin ? "Admin" : "User", (number if number > 1) ].compact.join(" ")
        people[name] = "#{SecureRandom.hex(4)}@example.test"
        database.execute(<<~SQL, [ people[name], name.parameterize, name, hash, id ])
          UPDATE users SET
            email = ?, login = ?, name = ?, encrypted_password = ?, unconfirmed_email = NULL,
            reset_password_token = NULL, reset_password_sent_at = NULL, remember_created_at = NULL,
            confirmation_token = NULL, unlock_token = NULL,
            sign_in_count = 0, current_sign_in_at = NULL, last_sign_in_at = NULL,
            current_sign_in_ip = NULL, last_sign_in_ip = NULL
          WHERE id = ?
        SQL
      end
    end
    database.execute("VACUUM")
    people
  ensure
    database&.close
  end
end
