# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class DumpAnonymizerTest < ActiveSupport::TestCase
  # VACUUM cannot run inside the transaction a test normally rolls back. The test
  # database is not written to: the rows are added to the copy.
  self.use_transactional_tests = false

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @path = DumpAnonymizer.dump(to: @directory / "copy.sqlite3")
    @database = SQLite3::Database.new(@path.to_s)
    @database.execute(<<~SQL)
      INSERT INTO users (id, email, name, login, encrypted_password, reset_password_token, current_sign_in_ip, role)
      VALUES (1, 'real.person@gmail.com', 'Real Person', 'real', 'x', 'secret-token', '203.0.113.9', 0),
             (2, 'other@gmail.com', 'Other', 'other', 'x', NULL, NULL, 1)
    SQL
    @database.execute("INSERT INTO categories (id, name, slug) VALUES (1, 'Soups', 'soups')")
  end

  teardown do
    @database.close
    FileUtils.remove_entry(@directory)
  end

  test "dump copies the schema and keeps the file private" do
    assert_equal 0o600, @path.stat.mode & 0o777
    tables = @database.execute("SELECT name FROM sqlite_master WHERE type = 'table'").flatten

    assert_includes tables, "users"
    assert_includes tables, "recipes"
  end

  test "dump does not replace a file" do
    assert_raises(RuntimeError) { DumpAnonymizer.dump(to: @path) }
  end

  test "anonymize replaces the people and keeps the rest" do
    people = DumpAnonymizer.anonymize(@path, password: "a-test-password")
    database = SQLite3::Database.new(@path.to_s)
    users = database.execute("SELECT id, email, name, login, reset_password_token, current_sign_in_ip, role FROM users")

    assert_equal [ [ 1, "Test User 2", "test-user-2", 0 ], [ 2, "Test Admin", "test-admin", 1 ] ], users.map { it.values_at(0, 2, 3, 6) }
    assert_equal people, users.to_h { it.values_at(2, 1) }
    users.each { |user| assert_match(/\A\h{8}@example\.test\z/, user[1]) }
    assert_equal 2, users.map { it[1] }.uniq.size
    assert_equal [ [ nil, nil ] ], users.map { it.values_at(4, 5) }.uniq
    assert_equal "Soups", database.get_first_value("SELECT name FROM categories")
    assert_no_match(/real\.person|gmail|secret-token|203\.0\.113/, File.binread(@path))
  end

  test "every user gets the given password" do
    DumpAnonymizer.anonymize(@path, password: "a-test-password")
    hashes = SQLite3::Database.new(@path.to_s).execute("SELECT encrypted_password FROM users").flatten

    assert_equal 2, hashes.size
    hashes.each { |hash| assert BCrypt::Password.new(hash).is_password?("a-test-password#{Devise.pepper}") }
  end
end
