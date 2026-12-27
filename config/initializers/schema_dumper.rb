# The cleanup job updates SQLite's query statistics, which are kept in a table that
# does not belong in db/schema.rb.
ActiveSupport.on_load(:active_record) do
  ActiveRecord::SchemaDumper.ignore_tables += [ /\Asqlite_stat\d\z/ ]
end
