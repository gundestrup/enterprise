# frozen_string_literal: true

# A pasted recipe while the user checks it, and saving it: the recipe, its
# ingredient lines and the ingredients that did not exist yet, all or nothing.
class RecipeImport
  # One ingredient line of the review form. +line+ is the original text, +detail+
  # what it says beyond the other fields, such as "6 fed, knust",
  # and +read_as+ the ingredient as it was suggested to the user.
  Row = Struct.new(:use, :quantity, :unit_id, :ingredient, :line, :detail, :read_as, :create, keyword_init: true) do
    def use? = ActiveModel::Type::Boolean.new.cast(use)
    # The user has said that a new ingredient may be added.
    def create? = ActiveModel::Type::Boolean.new.cast(create)
    def renamed? = read_as.present? && read_as.squish.downcase != ingredient.to_s.squish.downcase
    # With another name, the original wording is kept: "Rosmarin: 4 stængler frisk rosmarin".
    def note = renamed? ? line : detail
    def recognised? = RecipeImport.find_ingredient(ingredient).present?

    # Why saving refused this line, and the fields that are to blame.
    attr_reader :error

    def refuse(message, *fields)
      @error = message
      @fields = fields
    end

    def invalid?(field) = Array(@fields).include?(field)
  end

  ATTRIBUTES = %i[name category_id time_prep time_work servings].freeze

  # Words that start a remark on an ingredient: how to prepare it, or a choice.
  # Anything else can make it another ingredient: "sukker, brunt" is not "sukker".
  REMARK = /
    (?:(?:fint|groft|let|tyndt|finely|roughly|coarsely|thinly|freshly|lightly)\s+)?
    (?:(?:fin|grof)?(?:hakket|hakkede|skåret|skårne|snittet|snittede|revet|revne)|knust|knuste|presset|pressede|
      pillet|pillede|skrællet|skrællede|smeltet|smeltede|pisket|piskede|delt|delte|halveret|halverede|
      i\s(?:tern|skiver|stykker|strimler|både)|blødt|stuetempereret|lunkent|
      evt|eventuelt|efter|eller|el|alternativt|gerne|helst|hvis|kan|til|
      chopped|sliced|diced|minced|grated|crushed|melted|peeled|beaten|softened|halved|cut|
      to\staste|optional|or|for|if|preferably|at\sroom)\b
  /xi
  REMARK_START = /(?:\s*,\s*\(?|\s*\(|\s+[–-]\s+|\s+(?=el\.?\slign))(?=#{REMARK})/i

  attr_reader :user, :recipe, :rows, :description, :new_ingredients

  # Guesses the review form's content from pasted +text+, which can be the source
  # of a web page. nil when there is no recipe in that source.
  def self.from_text(text, user:)
    return from_source(text, user:) if RecipeMarkup.source?(text)

    from_parsed(RecipeText.new(text), user:)
  end

  def self.from_source(source, user:)
    markup = RecipeMarkup.new(source)
    return unless markup.recipe?

    from_parsed(RecipeText.new(markup.to_text, name: markup.name), user:)
  end

  def self.from_parsed(parsed, user:)
    units = Unit.all.index_by { it.name.downcase.delete_suffix(".") }

    rows = parsed.ingredients.map do |line|
      name, rest = match_name(line.name)
      unit = units[line.unit]
      Row.new(use: line.quantity.present? && unit.present?,
        quantity: line.quantity && line.quantity.to_s.delete_suffix(".0"),
        unit_id: unit&.id, ingredient: name, read_as: name, line: line.text, detail: [ line.amount, rest ].compact_blank.join(", "))
    end

    new(user:, rows:, description: parsed.description,
      attributes: { name: parsed.name, time_prep: parsed.time_prep, time_work: parsed.time_work,
        servings: parsed.servings })
  end

  private_class_method :from_parsed

  # The name to suggest for +written+, as an existing ingredient spells it, and
  # the remark after it: "løg, hakket" gives "Løg" and "hakket".
  def self.match_name(written)
    found = find_ingredient(written)
    return [ found.name, "" ] if found

    name, separator, remark = written.partition(REMARK_START)
    remark = remark.delete_suffix(")") if separator.include?("(")
    [ find_ingredient(name)&.name || name, remark ]
  end

  # Also finds a deleted one: it keeps its name, so a new one cannot have it.
  def self.find_ingredient(name)
    Ingredient.unscoped.where("unicode_lower(ingredients.name) = ?", name.to_s.squish.downcase)
      .order(:deleted_at).first
  end

  def initialize(user:, attributes: {}, rows: [], description: "")
    @user = user
    @recipe = user.recipes.new(attributes.to_h.symbolize_keys.slice(*ATTRIBUTES))
    @rows = rows
    @description = description.to_s
    @new_ingredients = []
  end

  # Names the user has to search for or add before the recipe can be saved.
  def unknown_names
    rows.select(&:use?).reject(&:recognised?).map(&:ingredient).compact_blank.uniq
  end

  # False, with the reasons on +recipe+, when nothing was saved.
  def save
    problems = []

    Recipe.transaction do
      recipe.description = description_html
      problems = recipe.save ? add_meals : recipe.errors.full_messages
      raise ActiveRecord::Rollback if problems.any?
    end
    return true if problems.empty?

    # The rolled back recipe would look saved to the form.
    failed = recipe.dup
    problems.each { failed.errors.add(:base, it) }
    @recipe = failed
    false
  end

  private

  # Saves a line for each chosen row, and returns what was wrong with them.
  def add_meals
    problems = []
    meals = {}

    rows.each.with_index(1) do |row, number|
      next unless row.use?

      name = row.ingredient.to_s.squish
      add_meal(row, name, meals)
      problems << problem(number, name, row.error) if row.error
    end
    problems
  end

  def add_meal(row, name, meals)
    quantity = row.quantity.to_s.tr(",", ".")

    if (first = meals[name.downcase])
      # One ingredient is on a recipe once: amounts in the same unit are added.
      if first.unit_id.to_s != row.unit_id.to_s
        row.refuse(I18n.t("recipe_imports.errors.twice"), :unit_id)
      elsif !quantity.to_f.positive?
        row.refuse(I18n.t("recipe_imports.errors.no_quantity"), :quantity)
      elsif !first.update(quantity: first.quantity.to_f + quantity.to_f)
        refuse_for(row, first)
      end
    elsif !row.create? && !row.recognised?
      row.refuse(I18n.t("recipe_imports.errors.unknown"), :ingredient)
    elsif (ingredient = ingredient_for(name)).errors.any?
      row.refuse(ingredient.errors.full_messages.to_sentence, :ingredient)
    else
      meal = recipe.meals.new(ingredient:, unit: Unit.find_by(id: row.unit_id), quantity:)
      meal.save ? meals[name.downcase] = meal : refuse_for(row, meal)
    end
  end

  def refuse_for(row, meal)
    fields = { quantity: :quantity, unit: :unit_id, ingredient: :ingredient, ingredient_id: :ingredient }
    row.refuse(meal.errors.full_messages.to_sentence, *fields.values_at(*meal.errors.attribute_names).compact)
  end

  def ingredient_for(name)
    found = self.class.find_ingredient(name)
    if found
      found.restore if found.deleted?
      return found
    end

    ingredient = Ingredient.create(name:, approved: user.admin?)
    @new_ingredients << ingredient.name if ingredient.persisted?
    ingredient
  end

  def problem(number, name, message)
    name = name.presence || I18n.t("recipe_imports.errors.no_name")
    I18n.t("recipe_imports.errors.line", number:, name:, message:)
  end

  # Nothing that was read is lost: a line that is left out stays in the text, and
  # of the others what their row has no field for.
  def description_html
    notes = rows.filter_map do |row|
      next row.line.presence unless row.use?

      "#{row.ingredient.to_s.squish}: #{row.note}" if row.note.present?
    end
    notes = [ I18n.t("recipe_imports.notes"), *notes ] if notes.any?

    [ description.lines, notes ].filter_map do |block|
      block.map(&:strip).reject(&:empty?).map { "<p>#{ERB::Util.html_escape(it)}</p>" }.join.presence
    end.join("<p><br></p>")
  end
end
