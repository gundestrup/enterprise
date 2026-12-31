# frozen_string_literal: true

# Splits a pasted recipe, in Danish or English, into a name, ingredient lines,
# times and the rest. It only reads text and guesses: the user corrects the
# result before anything is saved (RecipeImport).
class RecipeText
  MAX_LENGTH = 1_000_000 # room for the source of a page
  MAX_INGREDIENTS = 100

  # +unit+ is a unit's name as this app writes it, without the full stop. It is
  # nil when the unit is not known. +amount+ is the amount as written, when it says
  # more than quantity and unit hold: "2-3 spsk." or "6 fed".
  Line = Data.define(:text, :quantity, :unit, :name, :amount)
  Pasted = Data.define(:text, :bullet)
  private_constant :Pasted

  INGREDIENTS_HEADING = /\A(ingredienser|ingredients|det skal du bruge|du skal bruge)\b.{0,30}\z/i
  METHOD_HEADING = /\A(fremgangsmåde|sådan (gør|laver|tilbereder) (du|man)\b[^.]{0,50}|how to make\b[^.]{0,50}|tilberedning|opskrift|instructions|method|directions|preparation)\s*:?\z/i
  GROUP_HEADING = /\A(til|for|for the)\s/i
  EQUIPMENT_HEADING = /\A(udstyr|redskaber|equipment|tools)\s*:?\z/i
  # "Servings: 6". Never the name of the recipe.
  LABEL = /\A[\p{L}. ]{2,25}:\s*\S/
  BULLET = /\A(?:[-–—•*·▢□☐◦‣]|\[\s?\])\s*/
  STEP_NUMBER = /\A\d{1,2}[.)]\s+(?=\p{Upper})/
  MARKDOWN_LINK = /\[([^\[\]]*)\]\(https?:[^()\s]*\)/

  FRACTIONS = { "½" => 0.5, "⅓" => 1.0 / 3, "⅔" => 2.0 / 3, "¼" => 0.25, "¾" => 0.75, "⅛" => 0.125 }.freeze
  FRACTION = /[#{FRACTIONS.keys.join}]/
  NUMBER = %r{\d+\s*/\s*\d+|\d+(?:[.,]\d+)?(?:\s*#{FRACTION}|\s+\d+/\d+)?|#{FRACTION}}
  QUANTITY = /\A(?:(?:ca\.?|cirka|about|approx\.?)\s+)?(?<first>#{NUMBER})(?<range>\s*(?:-|–|til|to)\s*(?:#{NUMBER}))?\s*/i

  # A page may write "Arbejdstid30 min." when its columns are copied.
  PREP_TIME = /\A(?:forberedelsestid|forberedelse|forb\. ?tid|prep(?:aration)?(?: time)?)[\s:.]*(?=\d)/i
  WORK_TIME = /\A(?:arbejdstid|work time|active time)[\s:.]*(?=\d)/i
  HOURS = /(#{NUMBER})\s*(?:time|hour|hr|[th]\b)/i
  MINUTES = /(\d+)\s*(?:min|m\b)/i

  # How many the recipe is for: "Antal8 pers.", "Serves: 4" or "Til 4 personer".
  SERVINGS_LABEL = /\A(?:antal(?: personer| portioner)?|serves|servings|portion(?:er|s)?|yield)\s*:?\s*(?=\d)/i
  PEOPLE = /(?:pers\b\.?|personer|portioner|portions?|people|servings)/i
  COUNTED_SERVINGS = /\A(?:(?:nok )?(?:til|for|serves)\s+)?(?=\d{1,3}(?:\s*[-–]\s*\d{1,3})?\s*#{PEOPLE}\s*:?\z)/i
  # "Ingredienser (4 personer)"
  HEADING_SERVINGS = /\b(\d{1,3})\s*#{PEOPLE}/i

  # Words for a unit, and the unit they mean here. nil: a unit this app does not
  # have, so the user picks one.
  UNITS = {
    "g" => %w[g gr gram grams],
    "kg" => %w[kg kilo kilogram kilograms],
    "l" => %w[l ltr liter liters litre litres],
    "dl" => %w[dl deciliter deciliters],
    "cl" => %w[cl centiliter centiliters],
    "spsk" => %w[spsk spiseske spiseskefuld spiseskefulde tbsp tbs tablespoon tablespoons],
    "tsk" => %w[tsk teske teskefuld teskefulde tsp teaspoon teaspoons],
    "knsp" => %w[knsp knivspids knivspidser pinch pinches],
    "stk" => %w[stk styk stykker pc pcs piece pieces],
    "pakke" => %w[pakke pakker pk package packages packet packets pack],
    "ps" => %w[ps pose poser bag bags],
    "bdt" => %w[bdt bundt bundter bunch bunches],
    "fl" => %w[fl flaske flasker bottle bottles],
    "stænk" => %w[stænk dash dashes],
    "pot" => %w[pot potte potter],
    nil => %w[cup cups oz ounce ounces lb lbs pound pounds dåse dåser can cans glas skive skiver slice slices]
  }.flat_map { |unit, words| words.map { [ it, unit ] } }.to_h.freeze
  MILLILITRES = %w[ml milliliter milliliters].freeze
  # Counted in pieces, but the word says what kind, so the line is kept too.
  PIECES = %w[fed clove cloves stængel stængler stalk stalks kvist kviste sprig sprigs blad blade dråbe dråber
    drop drops].freeze

  attr_reader :name, :ingredients, :description, :time_prep, :time_work, :servings

  # +name+ is given when it is known, and not to be found in the text.
  def initialize(text, name: nil)
    lines = clean(text)
    before, listed, after = split(lines)
    before, listed = read_servings(lines, before, listed)
    listed ? read_list(listed) : before = read_loose(before)

    @name = (name.presence || find_name(before))&.first(Recipe::MAX_NAME_LENGTH)
    read_times(before)
    @description = [ *before.map(&:text).without(@name), *@other, *after.map { it.text.sub(STEP_NUMBER, "") } ].join("\n")
  end

  private

  def clean(text)
    text.to_s.first(MAX_LENGTH).unicode_normalize(:nfc).lines.filter_map do |line|
      line = line.gsub(MARKDOWN_LINK, '\1').tr("\u00A0\t", "  ").strip
      stripped = line.sub(BULLET, "").strip
      Pasted.new(text: stripped, bullet: stripped != line) if stripped.present?
    end
  end

  # What comes before the ingredients, the ingredients (nil without a heading)
  # and the method.
  def split(lines)
    start = ingredients_start(lines)
    # Not the first line: "Sådan laver du pandekager" can be the title.
    method = (start.to_i + 1...lines.size).find { lines[it].text.match?(METHOD_HEADING) }
    return [ lines[...(method || lines.size)], nil, method ? lines[(method + 1)..] : [] ] unless start

    # Without a heading the method starts at the first real sentence.
    finish = method || (start + 1...lines.size).find { sentence?(lines[it].text) } || lines.size
    [ lines[...start], lines[(start + 1)...finish], lines[(method ? method + 1 : finish)..] ]
  end

  # A page can have the word in a menu too: the list is where amounts follow.
  def ingredients_start(lines)
    found = lines.each_index.select { lines[it].text.match?(INGREDIENTS_HEADING) }
    found.find { |index| lines[index + 1, 4].any? { it.text.match?(QUANTITY) } } || found.first
  end

  # Under the heading every line is an ingredient, also "salt", except for the
  # headings of groups. When every amount has a bullet, a line without one is
  # such a heading. Only then is it sure where a group of equipment ends.
  def read_list(lines)
    @ingredients = []
    @other = []
    amounts = lines.select { it.text.match?(QUANTITY) }
    bullets = amounts.any? && amounts.all?(&:bullet)
    equipment = false

    lines.each do |line|
      if group_heading?(line, bullets)
        equipment = bullets && line.text.match?(EQUIPMENT_HEADING)
        @other << line.text
      elsif equipment || @ingredients.size >= MAX_INGREDIENTS
        @other << line.text
      else
        @ingredients << read_ingredient(line.text)
      end
    end
  end

  def group_heading?(line, bullets)
    return false if line.text.match?(QUANTITY)

    line.text.end_with?(":") || line.text.match?(GROUP_HEADING) || line.text.match?(EQUIPMENT_HEADING) ||
      (bullets && !line.bullet)
  end

  # Without a heading, only short lines that start with an amount are
  # ingredients. Returns the other lines.
  def read_loose(lines)
    @other = []
    found, rest = lines.partition { loose_ingredient?(it.text) }
    @ingredients = found.first(MAX_INGREDIENTS).map { read_ingredient(it.text) }
    rest.map { it.with(text: it.text.sub(STEP_NUMBER, "")) } + found.drop(MAX_INGREDIENTS)
  end

  def loose_ingredient?(text)
    return false if text.length > 80 || text.match?(STEP_NUMBER) || !text.match?(QUANTITY)

    # "2 minutter er nok ..." is a step, "2 tsk ..." is not, however long.
    unit = text.sub(QUANTITY, "").split.first.to_s.downcase.delete_suffix(".")
    UNITS.key?(unit) || MILLILITRES.include?(unit) || text.split.size <= 7 || !text.match?(/[.!?]\z/)
  end

  # An ingredient can end like a sentence: "2 tsk sauce, evt. mere til at smage til."
  def sentence?(text)
    return true if text.match?(STEP_NUMBER)

    text.split.size > 7 && text.match?(/[.!?]\z/) && !text.match?(QUANTITY)
  end

  # On a whole page the title is there twice: at the top, and above the
  # ingredients, after the menus. Otherwise it is the first line.
  def find_name(lines)
    names = lines.map(&:text).reject { it.match?(LABEL) || it.match?(PREP_TIME) || it.match?(WORK_TIME) }
    names.select { it.length <= Recipe::MAX_NAME_LENGTH }.tally.select { |_, times| times > 1 }.keys.last || names.first
  end

  # Takes out the lines that only say the number; one that says more stays.
  def read_servings(lines, before, listed)
    found = [ *before, *listed ].filter_map { servings_of(it.text) }.first
    heading = lines.find { it.text.match?(INGREDIENTS_HEADING) }&.text
    @servings = found&.first || heading&.[](HEADING_SERVINGS, 1)&.to_i
    @servings = nil unless Recipe::SERVINGS.cover?(@servings)

    [ before, listed ].map { |part| part&.reject { servings_of(it.text)&.last } }
  end

  # The number, and whether the line says nothing else. nil for other lines.
  def servings_of(text)
    found = text.match(SERVINGS_LABEL) || text.match(COUNTED_SERVINGS)
    return unless found

    count, rest = found.post_match.match(/\A(\d+)(.*)\z/).captures
    [ count.to_i, rest.strip.match?(/\A(?:#{PEOPLE})?\s*:?\z/) ]
  end

  def read_times(lines)
    @time_prep = lines.filter_map { minutes($') if it.text =~ PREP_TIME }.first
    @time_work = lines.filter_map { minutes($') if it.text =~ WORK_TIME }.first
  end

  def minutes(text)
    hours = text[HOURS, 1]
    minutes = text[MINUTES, 1]
    return text[/\d+/].to_i unless hours || minutes

    (number(hours.to_s).to_f * 60).round + minutes.to_i
  end

  def read_ingredient(text)
    found = text.match(QUANTITY)
    return Line.new(text:, quantity: nil, unit: nil, name: text, amount: nil) unless found

    quantity = number(found[:first])
    word, after = found.post_match.split(" ", 2)
    word = word.to_s.downcase.delete_suffix(".")
    unit = "stk"
    name = found.post_match
    kind = PIECES.include?(word)

    if after.present?
      if MILLILITRES.include?(word)
        # Not a unit here; ten of them are one centilitre.
        unit, name, quantity = "cl", after, (quantity.to_f / 10).round(2)
      elsif kind
        name = after
      elsif UNITS.key?(word)
        unit, name = UNITS[word], after
      end
    end

    amount = text.delete_suffix(name).strip if found[:range] || kind
    Line.new(text:, quantity:, unit:, name: name.sub(/\A(?:af|of)\s+/i, "").strip, amount:)
  end

  def number(text)
    value = text.scan(%r{\d+\s*/\s*\d+|\d+(?:[.,]\d+)?|#{FRACTION}}).sum do |part|
      next FRACTIONS[part] if FRACTIONS.key?(part)
      next part.tr(",", ".").to_f unless part.include?("/")

      over, under = part.split("/").map(&:to_f)
      under.zero? ? 0 : over / under
    end
    value.positive? ? value.round(2) : nil
  end
end
