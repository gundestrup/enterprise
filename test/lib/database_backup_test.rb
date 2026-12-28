require "test_helper"

class DatabaseBackupTest < ActiveSupport::TestCase
  # VACUUM INTO cannot run inside a transaction.
  self.use_transactional_tests = false

  setup { @directory = Pathname(Dir.mktmpdir) }
  teardown { @directory.rmtree }

  test "copies the whole database, readable by the owner only" do
    path = DatabaseBackup.create(directory: @directory)

    assert_equal "600", (path.stat.mode & 0o777).to_s(8)
    copy = SQLite3::Database.new(path.to_s, readonly: true)
    assert_equal "ok", copy.get_first_value("PRAGMA integrity_check")
    count = "SELECT count(*) FROM sqlite_master"
    assert_equal ActiveRecord::Base.connection.select_value(count), copy.get_first_value(count)
  ensure
    copy&.close
  end

  test "keeps the newest backups and leaves other files alone" do
    old = (1..DatabaseBackup::KEEP).map { @directory.join("pre-deploy-20200101-#{format('%06d', it)}.sqlite3") }
    other = @directory.join("mine.sqlite3")
    FileUtils.touch([ *old, other ])

    path = DatabaseBackup.create(directory: @directory)

    assert_path_exists path
    assert_path_exists other
    refute_path_exists old.first
    assert_path_exists old.second
  end

  test "a dump does not replace a file" do
    file = @directory.join("mine.sqlite3")
    file.write("mine")

    assert_raises(RuntimeError) { DatabaseBackup.dump(to: file) }
    assert_equal "mine", file.read
  end

  test "does nothing when there is no database yet" do
    assert_nil DatabaseBackup.create(database: "storage/none.sqlite3", directory: @directory)
    assert_empty @directory.children
  end
end
