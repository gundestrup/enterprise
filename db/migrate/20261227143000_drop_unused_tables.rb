# Left over from the first version of the program. A new database never had them.
class DropUnusedTables < ActiveRecord::Migration[8.1]
  def up
    %i[pages permissions roles sessions].each { drop_table it, if_exists: true }
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
