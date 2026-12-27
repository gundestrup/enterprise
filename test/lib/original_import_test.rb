# frozen_string_literal: true

require "test_helper"

# A made-up database in the layout of the original program. A second SQLite file
# stands in for MySQL.
class OriginalImportTest < ActiveSupport::TestCase
  MADE = "'2012-05-01 10:00:00'"

  setup do
    @path = Rails.root.join("tmp/original_source_#{Process.pid}.sqlite3")
    FileUtils.rm_f(@path)
    write_source <<~SQL
      CREATE TABLE users (id INTEGER PRIMARY KEY, login TEXT, email TEXT, name TEXT, crypted_password TEXT, salt TEXT,
        created_at DATETIME, updated_at DATETIME, activated_at DATETIME, enabled BOOLEAN);
      INSERT INTO users VALUES (3, 'bo', 'bo@example.test', 'Bo', 'x', 'y', #{MADE}, #{MADE}, #{MADE}, 0),
        (8, 'ann', 'ann@example.test', NULL, 'x', 'y', #{MADE}, #{MADE}, #{MADE}, 1);
      CREATE TABLE roles (id INTEGER PRIMARY KEY, rolename TEXT);
      INSERT INTO roles VALUES (1, 'administrator');
      CREATE TABLE permissions (id INTEGER PRIMARY KEY, role_id INTEGER, user_id INTEGER);
      INSERT INTO permissions VALUES (1, 1, 8);
      CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT, film BOOLEAN, food BOOLEAN, created_at DATETIME, updated_at DATETIME);
      INSERT INTO categories VALUES (1, 'Western', 1, NULL, #{MADE}, #{MADE}), (9, 'supper', 0, 1, #{MADE}, #{MADE}),
        (10, 'Various', 0, NULL, #{MADE}, #{MADE});
      CREATE TABLE ingrediences (id INTEGER PRIMARY KEY, title TEXT, description TEXT, weight TEXT, created_at DATETIME, updated_at DATETIME);
      INSERT INTO ingrediences VALUES (4, 'Flour', 'White', NULL, #{MADE}, #{MADE}), (7, 'Milk', '', NULL, #{MADE}, #{MADE});
      CREATE TABLE units (id INTEGER PRIMARY KEY, name TEXT, description TEXT, glasses BOOLEAN, drinks BOOLEAN, foods BOOLEAN,
        created_at DATETIME, updated_at DATETIME);
      INSERT INTO units VALUES (106, 'g.', 'gram', 0, 1, 1, #{MADE}, #{MADE}), (999, 'dl.', 'deciliter', 0, 1, 1, #{MADE}, #{MADE});
      CREATE TABLE recipes (id INTEGER PRIMARY KEY, title TEXT, description TEXT, category_id INTEGER, created_at DATETIME,
        updated_at DATETIME, kj INTEGER, fe INTEGER, kcal INTEGER, time_prep INTEGER, time_work INTEGER, freezeable BOOLEAN);
      INSERT INTO recipes VALUES (5, 'Porridge', 'Stir it', 9, #{MADE}, '2013-01-02 03:04:05', NULL, NULL, 250, 5, 10, 1),
        (12, 'Øllebrød', '<p>Old bread</p>', 10, #{MADE}, #{MADE}, NULL, NULL, NULL, NULL, NULL, 0);
      CREATE TABLE meals (id INTEGER PRIMARY KEY, recipe_id INTEGER, quantity TEXT, ingredience_id INTEGER, unit_id INTEGER);
      INSERT INTO meals VALUES (1, 5, '200', 4, 106), (2, 5, '1,5', 7, 999), (3, 12, '1', 6, 106);
      CREATE TABLE feeds (id INTEGER PRIMARY KEY, name TEXT, description TEXT, link TEXT, position INTEGER, created_at DATETIME, updated_at DATETIME);
      INSERT INTO feeds VALUES (1, 'News', 'All news', 'https://example.test/feed', 1, #{MADE}, #{MADE});
      CREATE TABLE movies (id INTEGER PRIMARY KEY, title TEXT);
      INSERT INTO movies VALUES (1, 'Alien');
      CREATE TABLE sessions (id INTEGER PRIMARY KEY, data TEXT);
      INSERT INTO sessions VALUES (1, 'x');
    SQL
  end

  def after_teardown
    super
    MysqlImport::Source.remove_connection
    FileUtils.rm_f(Dir.glob("#{@path}*"))
  end

  test "converts the original database and keeps the recipes' ids and times" do
    result = import

    assert_equal({ "users" => 2, "recipes" => 2, "ingredients" => 2, "categories" => 2, "units" => 2, "meals" => 2, "feeds" => 1 }, result[:counts])
    porridge = Recipe.find(5)
    assert_equal [ "Porridge", "Supper", "ann", true, 250 ],
      [ porridge.name, porridge.category.name, porridge.user.login, porridge.freezeable, porridge.kcal ]
    assert_equal Time.utc(2013, 1, 2, 3, 4, 5), porridge.updated_at
    assert_equal [ [ "Flour", "g.", "200.0" ], [ "Milk", "dl.", "1.5" ] ],
      porridge.meals.map { [ it.ingredient.name, it.unit.name, it.quantity ] }.sort
    assert_equal "Various", Recipe.find(12).category.name
    assert_equal [ porridge ], Recipe.search("milk").to_a
  end

  test "the old accounts can choose a new password, except disabled ones" do
    import
    ann, bo = %w[ann bo].map { User.find_by!(login: it) }

    assert_equal [ true, true ], [ ann.admin?, ann.active_for_authentication? ]
    assert_equal [ false, false ], [ bo.admin?, bo.active_for_authentication? ]
    assert_difference("ActionMailer::Base.deliveries.size") { User.send_reset_password_instructions(email: ann.email) }
  end

  test "adds two lines of one ingredient together and skips one in another unit" do
    write_source <<~SQL
      INSERT INTO ingrediences VALUES (8, ' flour', '', NULL, #{MADE}, #{MADE});
      INSERT INTO meals VALUES (4, 5, '1/2', 8, 106), (5, 5, '3', 4, 999);
    SQL
    warnings = import[:warnings]

    assert_equal [ [ "Flour", "g.", "200.5" ], [ "Milk", "dl.", "1.5" ] ],
      Recipe.find(5).meals.map { [ it.ingredient.name, it.unit.name, it.quantity ] }.sort
    assert_equal 1, Ingredient.where(name: "flour").count
    assert_includes warnings, "Added together two lines: Porridge: Flour"
    assert_includes warnings, "Skipped line 4: Porridge already has Flour in another unit"
  end

  test "reads quantities the way people wrote them" do
    assert_equal [ 1.5, 0.5, 2.0, 0.0 ], [ "1,5", "1/2", "2-3", "" ].map { OriginalImport.quantity(it) }
  end

  test "says what it leaves behind" do
    assert_equal [ "Not imported: movies (1 rows)", "Skipped line 2: Øllebrød: unknown ingredient 6, g." ], import[:warnings].sort
  end

  test "a dry run saves nothing" do
    assert_equal 2, import(dry_run: true)[:counts]["recipes"]
    assert_not Recipe.unscoped.exists?
  end

  test "refuses a database that already has data" do
    create_category

    assert_match "already has: categories", assert_raises(RuntimeError) { import }.message
  end

  private

  def import(**)
    MysqlImport.call("sqlite3:#{@path}", **)
  end

  def write_source(sql)
    database = SQLite3::Database.new(@path.to_s)
    database.execute_batch(sql)
  ensure
    database&.close
  end
end
