# Imports the MySQL database of the original program (Rails 2, migration 26) into an
# empty SQLite database. The old database is only read.
class OriginalImport
  include ActionView::Helpers::TextHelper

  TARGETS = [ Recipe, Ingredient, Category, Unit, Meal, Feed ].freeze
  IGNORED = %w[schema_migrations schema_info sessions roles permissions].freeze
  IMPORTED = %w[users recipes ingrediences categories units meals feeds].freeze

  def self.original?(connection)
    connection.table_exists?("ingrediences") && connection.column_exists?("ingrediences", "title")
  end

  # "1,5" and "1/2" are numbers; "2-3" keeps the lower one.
  # @return [Float]
  def self.quantity(text)
    value = text.to_s.strip.tr(",", ".")
    return ($1.to_f / $2.to_i).round(2) if value =~ %r{\A(\d+)\s*/\s*([1-9]\d*)\z}

    value[/\d+(\.\d+)?/].to_f
  end

  def initialize(connection)
    @connection = connection
    @warnings = []
    @saved = []
  end

  # @param owner [User, nil] receives every recipe, as the old database does not say
  #   who wrote them; by default the first old administrator
  # @param dry_run [Boolean] do everything, then roll back
  # @return [Hash] counts per model and the warnings
  def call(owner: nil, dry_run: false)
    used = TARGETS.select { it.unscoped.exists? }
    raise "The database already has: #{used.map { it.model_name.plural }.join(', ')}" if used.any?

    left_behind
    counts = nil
    ApplicationRecord.transaction do
      ActiveRecord::Base.no_touching { import(owner) }
      counts = [ User, *TARGETS ].to_h { [ it.model_name.plural, it.unscoped.count ] }
      raise ActiveRecord::Rollback if dry_run
    end
    { counts:, warnings: @warnings }
  end

  private

  def left_behind
    (@connection.tables - IMPORTED - IGNORED).each do |table|
      count = @connection.select_value("SELECT COUNT(*) FROM #{@connection.quote_table_name(table)}").to_i
      @warnings << "Not imported: #{table} (#{count} rows)" if count.positive?
    end
  end

  # @return [Array<Hash>] the rows with every value as a String, or nil
  def rows(table)
    (@rows ||= {})[table] ||= @connection
      .select_all("SELECT * FROM #{@connection.quote_table_name(table)} ORDER BY id")
      .map { |row| row.transform_values { text(it) } }
  end

  def text(value)
    case value
    when nil then nil
    when true then "1"
    when false then "0"
    when Time, DateTime then value.to_time.utc.strftime("%F %T.%6N")
    else value.to_s
    end
  end

  def import(owner)
    users = import_users
    owner ||= users.find(&:admin?) or raise "No administrator in the old data; name one with OWNER=you@example.com"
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
  # were disabled stay unconfirmed, which keeps them from signing in. Existing
  # accounts are left alone.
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
      confirmed_at: (time(row["activated_at"]) if row["enabled"] == "1"), **times(row))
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

  def import_meals(recipes, ingredients, units)
    sources = rows("recipes").index_by { it["id"] }
    meals = {}
    rows("meals").each_with_index do |row, index|
      recipe, ingredient, unit = recipes[row["recipe_id"]], ingredients[row["ingredience_id"]], units[row["unit_id"]]
      unless recipe && ingredient && unit
        @warnings << "Skipped line #{index}: #{recipe&.name}: #{ingredient&.name || "unknown ingredient #{row['ingredience_id']}"}, " \
          "#{unit&.name || "unknown unit #{row['unit_id']}"}"
        next
      end

      quantity = self.class.quantity(row["quantity"])
      if (twin = meals[[ recipe.id, ingredient.id ]])
        if twin.unit_id == unit.id
          twin.update_columns(quantity: (twin.quantity.to_f + quantity).round(2).to_s)
          @warnings << "Added together two lines: #{recipe.name}: #{ingredient.name}"
        else
          @warnings << "Skipped line #{index}: #{recipe.name} already has #{ingredient.name} in another unit"
        end
        next
      end
      meals[[ recipe.id, ingredient.id ]] = save(Meal.new(recipe:, ingredient:, unit:, quantity:, **times(sources[row["recipe_id"]])))
    end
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
