# Accounts that were never confirmed and are older than the deadline come from the original
# program, where they were disabled. They are kept, and stay shut.
class AddDisabledAtToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :disabled_at, :datetime
    execute <<~SQL
      UPDATE users SET disabled_at = CURRENT_TIMESTAMP
      WHERE confirmed_at IS NULL AND datetime(created_at) < datetime('now', '-31 days')
    SQL
  end

  def down
    remove_column :users, :disabled_at
  end
end
