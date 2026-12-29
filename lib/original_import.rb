# Imports the database of the original program (Rails 2, migration 26) into an empty one,
# from a SQLite file that DBeaver made of the MySQL database. The file is only read.
class OriginalImport
  include ActionView::Helpers::TextHelper

  TARGETS = [ Recipe, Ingredient, Category, Unit, Meal, Feed ].freeze
  IGNORED = %w[schema_migrations schema_info sessions roles permissions].freeze
  IMPORTED = %w[users recipes ingrediences categories units meals feeds].freeze
  # A whole or decimal number, or a fraction: what an amount can hold without loss.
  NUMBER = %r{\A\d+([.,]\d+)?\z|\A\d+\s*/\s*[1-9]\d*\z}

  # The file to import: FILE of the command, else IMPORT_FILE of .env.local, which only production loads.
  # @return [String]
  def self.file(settings: Rails.root.join(".env.local"))
    require "dotenv"
    ENV["FILE"].presence || ENV["IMPORT_FILE"].presence || Dotenv.parse(settings)["IMPORT_FILE"].presence || "storage/original.sqlite"
  end

  # "1,5" and "1/2" are numbers; "2-3" keeps the lower one.
  # @return [Float]
  def self.quantity(text)
    value = text.to_s.strip.tr(",", ".")
    return ($1.to_f / $2.to_i).round(2) if value =~ %r{\A(\d+)\s*/\s*([1-9]\d*)\z}

    value[/\d+(\.\d+)?/].to_f
  end

  # @param path [String, Pathname] the SQLite file
  def initialize(path)
    path = File.expand_path(path)
    raise ArgumentError, "There is no file #{path}" unless File.file?(path)

    @source = SQLite3::Database.new(path, readonly: true, results_as_hash: true)
    @warnings = []
    @saved = []
  end

  # @param owner [User, nil] receives every recipe, as the old database does not say
  #   who wrote them; by default the first old administrator
  # @param dry_run [Boolean] do everything, then roll back
  # @return [Hash] counts per model and the warnings
  def call(owner: nil, dry_run: false)
    missing = IMPORTED + [ "permissions" ] - tables
    raise ArgumentError, "Not the whole database of the original program; missing: #{missing.join(', ')}" if missing.any?

    used = TARGETS.select { it.unscoped.exists? }
    raise ArgumentError, "The database already has: #{used.map { it.model_name.plural }.join(', ')}" if used.any?

    left_behind
    counts = nil
    ApplicationRecord.transaction do
      ActiveRecord::Base.no_touching { import(owner) }
      counts = [ User, *TARGETS ].to_h { [ it.model_name.plural, it.unscoped.count ] }
      raise ActiveRecord::Rollback if dry_run
    end
    { counts:, warnings: @warnings }
  ensure
    @source.close
  end

  private

  def tables
    @source.execute("SELECT name FROM sqlite_master WHERE type = 'table'").map { it["name"] }
  rescue SQLite3::NotADatabaseException
    raise ArgumentError, "This is not a SQLite file"
  end

  def left_behind
    (tables - IMPORTED - IGNORED).each do |table|
      count = @source.get_first_value("SELECT COUNT(*) FROM \"#{table.gsub('"', '""')}\"")
      @warnings << "Not imported: #{table} (#{count} rows)" if count.positive?
    end
  end

  # @return [Array<Hash>] the rows with every value as a String, or nil
  def rows(table)
    (@rows ||= {})[table] ||= @source.execute("SELECT * FROM #{table} ORDER BY id")
      .map { |row| row.transform_values { it&.to_s } }
  end

  def import(owner)
    users = import_users
    owner ||= users.find(&:admin?) || raise("No administrator in the old data; name one with OWNER=you@example.com")
    units = import_units
    ingredients = import_ingredients
    recipes = import_recipes(import_categories, owner)
    import_meals(recipes, ingredients, units)
    import_feeds
    # Counter caches touched the records; put the old times back.
    @saved.each { |record, updated_at| record.update_columns(updated_at:) }
  end

  # Old passwords are SHA-1 digests Devise cannot check, so every account gets a
  # random one; set a new one with "bin/rails db:set_password". Accounts that
  # were disabled stay disabled. Existing accounts are left alone.
  # @return [Array<User>] in the old order
  def import_users
    # The only old role is administrator.
    admins = rows("permissions").map { it["user_id"] }

    rows("users").map do |row|
      User.find_by(email: row["email"]) || save(old_user(row, admin: admins.include?(row["id"])))
    end
  end

  def old_user(row, admin:)
    user = User.new(email: row["email"], login: row["login"], name: row["name"].presence || row["login"],
      password: SecureRandom.base58(24), role: admin ? :admin : :standard,
      confirmed_at: (time(row["activated_at"]) if row["enabled"] == "1"),
      disabled_at: (Time.current unless row["enabled"] == "1"), **times(row))
    user.skip_confirmation_notification!
    user
  end

  # @return [Hash{String => Unit}] by old id
  def import_units
    import_named("units", "name") do |row, name|
      Unit.new(name:, description: row["description"], glasses: row["glasses"] == "1", drinks: row["drinks"] == "1", **times(row))
    end
  end

  # @return [Hash{String => Ingredient}] by old id
  def import_ingredients
    # Of several with the same name, the last id is kept.
    ids = rows("ingrediences").to_h { [ key(it["title"]), it["id"] ] }
    import_named("ingrediences", "title") do |row, name|
      Ingredient.new(id: ids[key(name)], name:, weight: row["weight"], description: html(row["description"]), **times(row))
    end
  end

  # The categories of films are left behind, unless a recipe uses one.
  # @return [Hash{String => Category}] by old id
  def import_categories
    used = rows("recipes").map { it["category_id"] }
    import_named("categories", "name", only: ->(row) { row["food"] == "1" || used.include?(row["id"]) }) do |row, name|
      Category.new(name:, **times(row))
    end
  end

  # Rows with the same name become one record.
  def import_named(table, column, only: ->(_) { true })
    by_name = {}
    rows(table).select(&only).to_h do |row|
      name = row[column].to_s.squish
      [ row["id"], by_name[key(name)] ||= save(yield(row, name)) ]
    end
  end

  def key(name) = name.to_s.squish.downcase

  # @return [Hash{String => Recipe}] by old id
  def import_recipes(categories, owner)
    rows("recipes").to_h do |row|
      recipe = Recipe.new(row.slice("id", "kj", "fe", "kcal", "time_prep", "time_work", "freezeable"))
      recipe.assign_attributes(name: row["title"], description: html(row["description"]), user: owner,
        category: categories.fetch(row["category_id"]), **times(row))
      [ row["id"], save(recipe) ]
    end
  end

  # A recipe has one line per ingredient, with a number. When that cannot hold what the
  # old recipe said, such as "1-2" or a second line in another unit, the old amounts are
  # added to its text.
  def import_meals(recipes, ingredients, units)
    times = rows("recipes").to_h { [ recipes[it["id"]], times(it) ] }
    old_amounts = Hash.new { |hash, recipe| hash[recipe] = [] }

    meal_lines(recipes, ingredients, units).group_by { it.values_at(:recipe, :ingredient) }.each do |(recipe, ingredient), lines|
      unit = lines.first[:unit]
      quantity = lines.select { it[:unit] == unit }.sum { self.class.quantity(it[:quantity]) }.round(2)
      save(Meal.new(recipe:, ingredient:, unit:, quantity:, **times[recipe]))
      next if lines.one? && lines.first[:quantity].match?(NUMBER)

      old_amounts[recipe] << "#{ingredient.name}: #{lines.map { "#{it[:quantity]} #{it[:unit].name}".strip }.join(' + ')}"
    end
    old_amounts.each { |recipe, amounts| add_to_text(recipe, amounts) }
  end

  def meal_lines(recipes, ingredients, units)
    rows("meals").filter_map do |row|
      line = { recipe: recipes[row["recipe_id"]], ingredient: ingredients[row["ingredience_id"]],
        unit: units[row["unit_id"]], quantity: row["quantity"].to_s.squish }
      next line if line.values.all?

      @warnings << skipped_line_warning(row, line)
      nil
    end
  end

  # Names what is there of a line that lacks its recipe, ingredient or unit.
  def skipped_line_warning(row, line)
    recipe = line[:recipe]&.name || "unknown recipe #{row['recipe_id']}"
    unit = line[:unit]&.name || "unknown unit #{row['unit_id']}"
    ingredient = line[:ingredient]&.name || "unknown ingredient #{row['ingredience_id']}"
    "Skipped an ingredient of \"#{recipe}\": #{line[:quantity]} #{unit} #{ingredient}"
  end

  def add_to_text(recipe, amounts)
    recipe.description = "#{recipe.description&.body&.to_html}#{tag.p(safe_join(amounts, tag.br))}"
    recipe.save!(validate: false)
    @warnings << "Old amounts added to the text of \"#{recipe.name}\": #{amounts.join('; ')}"
  end

  def import_feeds
    rows("feeds").sort_by { it["position"].to_i }.each do |row|
      save(Feed.new(row.slice("name", "description", "link").merge(times(row))))
    end
  end

  # Old data is kept even where today's rules would refuse it, and reported.
  def save(record)
    unless record.valid?
      @warnings << "#{record.class.name} \"#{record.try(:name) || record.try(:recipe)&.name}\": #{record.errors.full_messages.to_sentence}"
    end
    updated_at = record.updated_at
    record.save!(validate: false)
    @saved << [ record, updated_at ] if updated_at
    record
  end

  def html(text)
    return if text.blank?

    text.match?(/<\w+[^>]*>/) ? text : simple_format(text)
  end

  def times(row)
    { created_at: time(row["created_at"]), updated_at: time(row["updated_at"]) }.compact
  end

  def time(text)
    Time.zone.parse(text) if text
  end
end
