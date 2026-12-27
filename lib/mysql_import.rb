# Fills the current, empty SQLite database from a MySQL one, which is only read. The
# database of the original program is converted (OriginalImport). From a later version
# with today's tables every row is copied, with its id, timestamps and password hash.
class MysqlImport
  SKIP = %w[schema_migrations ar_internal_metadata].freeze
  # Tables the program no longer has. Sessions are never worth keeping.
  UNUSED = %w[pages permissions roles sessions].freeze

  class Source < ActiveRecord::Base
    self.abstract_class = true
  end

  # @see OriginalImport#call for the options, which only the original program's data needs
  def self.call(url, **options)
    new(url).call(**options)
  end

  def initialize(url)
    require "mysql2" if url.start_with?("mysql") # in the optional :import group
    Source.establish_connection(url)
    @source = Source.lease_connection
    @target = ActiveRecord::Base.lease_connection
  end

  # @return [Hash] counts per table or model, and the warnings
  def call(**options)
    return OriginalImport.new(@source).call(**options) if OriginalImport.original?(@source)
    raise "This MySQL database is from a version in between, which cannot be imported" if @source.table_exists?("ingrediences")
    raise ArgumentError, "OWNER and DRY_RUN are only for the original program's database" if options[:owner] || options[:dry_run]

    { counts: copy_all, warnings: [] }
  end

  private

  def copy_all
    tables = @target.tables.grep_v(/_search_index/) - SKIP
    ensure_empty(tables)
    missing = @source.tables - tables - SKIP - unused
    raise "Tables only in MySQL, nothing copied: #{missing.join(', ')}" if missing.any?

    counts = @target.disable_referential_integrity do
      @target.transaction { (tables & @source.tables).to_h { [ it, copy(it) ] } }
    end
    Recipe.reindex_all # rows were copied without callbacks
    counts
  end

  def unused
    UNUSED.select { it == "sessions" || @source.table_exists?(it) && !row?(@source, it) }
  end

  def row?(connection, table)
    connection.select_value("SELECT 1 FROM #{connection.quote_table_name(table)} LIMIT 1")
  end

  def ensure_empty(tables)
    used = tables.select { row?(@target, it) }
    raise "The SQLite database is not empty: #{used.join(', ')}" if used.any?
  end

  def copy(table)
    columns = @target.columns(table).reject(&:virtual?).map(&:name)
    dropped = @source.columns(table).reject(&:virtual?).map(&:name) - columns
    raise "Columns only in MySQL #{table}, nothing copied: #{dropped.join(', ')}" if dropped.any?

    columns &= @source.columns(table).map(&:name)
    select = columns.map { @source.quote_column_name(it) }.join(", ")
    rows = @source.select_all("SELECT #{select} FROM #{@source.quote_table_name(table)}").to_a
    rows.each_slice(500) { model(table).insert_all!(it, record_timestamps: false) }

    count = @target.select_value("SELECT COUNT(*) FROM #{@target.quote_table_name(table)}")
    raise "#{table}: #{rows.size} rows in MySQL but #{count} in SQLite" unless count == rows.size

    count
  end

  # A bare model: no validations, callbacks or default scopes.
  def model(table)
    Class.new(ActiveRecord::Base) do
      self.table_name = table
      self.inheritance_column = nil
    end
  end
end
