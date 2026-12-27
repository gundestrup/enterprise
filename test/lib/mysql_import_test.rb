# frozen_string_literal: true

require "test_helper"

# A second SQLite file stands in for MySQL, so this runs without a server. The
# mysql2 connection itself is not covered.
class MysqlImportTest < ActiveSupport::TestCase
  setup do
    @path = Rails.root.join("tmp/import_source_#{Process.pid}.sqlite3")
    @url = "sqlite3:#{@path}"
    FileUtils.rm_f(@path)
    # Written outside Active Record, so it is committed before the import reads it.
    write_source <<~SQL
      CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT, slug TEXT, deleted_at DATETIME);
      INSERT INTO categories VALUES (42, 'Supper', 'supper', '2024-03-01 12:30:00');
    SQL
  end

  # Not in teardown: Rails rolls back its test transaction after that, which
  # opens the old database again and leaves an empty file.
  def after_teardown
    super
    MysqlImport::Source.remove_connection
    FileUtils.rm_f(Dir.glob("#{@path}*"))
  end

  test "copies rows with their ids, also soft-deleted ones" do
    assert_equal({ "categories" => 1 }, MysqlImport.call(@url)[:counts])

    category = Category.unscoped.find(42)
    assert_equal [ "Supper", "supper" ], category.values_at(:name, :slug)
    assert_equal Time.utc(2024, 3, 1, 12, 30), category.deleted_at
  end

  test "refuses a database that already has data" do
    create_category

    error = assert_raises(RuntimeError) { MysqlImport.call(@url) }
    assert_match(/not empty: .*categories/, error.message)
  end

  test "copies nothing when the old database has something the new one lacks" do
    write_source "ALTER TABLE categories ADD COLUMN legacy TEXT"

    error = assert_raises(RuntimeError) { MysqlImport.call(@url) }
    assert_match "categories, nothing copied: legacy", error.message
    assert_not Category.unscoped.exists?
  end

  test "leaves out tables the program no longer has, unless they hold something" do
    write_source "CREATE TABLE sessions (id INTEGER); INSERT INTO sessions VALUES (1); CREATE TABLE pages (id INTEGER)"
    write_source "CREATE TABLE roles (id INTEGER); INSERT INTO roles VALUES (1)"

    error = assert_raises(RuntimeError) { MysqlImport.call(@url) }
    assert_equal "Tables only in MySQL, nothing copied: roles", error.message

    write_source "DELETE FROM roles"
    assert_equal({ "categories" => 1 }, MysqlImport.call(@url)[:counts])
  end

  test "refuses a database from between the original program and today" do
    write_source "CREATE TABLE ingrediences (id INTEGER PRIMARY KEY, name TEXT)"

    assert_match "version in between", assert_raises(RuntimeError) { MysqlImport.call(@url) }.message
  end

  private

  def write_source(sql)
    database = SQLite3::Database.new(@path.to_s)
    database.execute_batch(sql)
  ensure
    database&.close
  end
end
