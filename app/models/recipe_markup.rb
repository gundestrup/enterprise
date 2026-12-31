# frozen_string_literal: true

# Finds the recipe in the source of a web page. Most recipe sites describe it
# for search engines with schema.org's Recipe, as JSON-LD or as microdata, so
# this is not made for any one site. The result is plain text for RecipeText.
class RecipeMarkup
  SOURCE = /\A\s*<(?:!doctype|html|head|body|\?xml)|application\/ld\+json|itemprop=/i

  def self.source?(text)
    text.match?(SOURCE)
  end

  attr_reader :name

  def initialize(source)
    page = Nokogiri::HTML5(source, max_tree_depth: -1, max_attributes: -1)
    @found = json(page) || microdata(page) || {}
    @name = plain(@found["name"]).squish
  end

  def recipe?
    name.present? && ingredients.any?
  end

  def to_text
    [ plain(@found["description"]),
      servings,
      time(I18n.t("recipe_imports.prep_time"), "prepTime"),
      time(I18n.t("recipe_imports.cooking_time"), "cookTime"),
      "Ingredients", *ingredients.map { "- #{it}" },
      "Method", *steps(@found["recipeInstructions"]) ].compact_blank.join("\n")
  end

  private

  def ingredients
    @ingredients ||= Array.wrap(@found["recipeIngredient"] || @found["ingredients"]).map { plain(it).squish }.compact_blank
  end

  def servings
    value = plain(Array.wrap(@found["recipeYield"]).first).squish
    "#{I18n.t("recipe_imports.servings")}: #{value}" if value.present?
  end

  # Durations are written as PT1H30M.
  def time(label, key)
    minutes = ActiveSupport::Duration.parse(@found[key].to_s).in_minutes.round
    "#{label}: #{minutes} min" if minutes.positive?
  rescue ActiveSupport::Duration::ISO8601Parser::ParsingError
    nil
  end

  # A text, a list of steps, or sections that have their own steps.
  def steps(value)
    case value
    when Array then value.flat_map { steps(it) }
    when Hash then value["itemListElement"] ? [ plain(value["name"]), *steps(value["itemListElement"]) ] : steps(value["text"] || value["name"])
    else plain(value).lines.map(&:squish).compact_blank
    end
  end

  def json(page)
    page.css('script[type="application/ld+json"]').each do |script|
      found = find_recipe(JSON.parse(script.text))
      return found if found
    rescue JSON::ParserError
      next # a site's mistake; another block may be right
    end
    nil
  end

  def find_recipe(data)
    case data
    when Array then data.lazy.filter_map { find_recipe(it) }.first
    when Hash then Array.wrap(data["@type"]).include?("Recipe") ? data : find_recipe(data.values)
    end
  end

  def microdata(page)
    recipe = page.at_css('[itemtype$="schema.org/Recipe"]') or return

    recipe.css("[itemprop]").each_with_object({}) do |node, found|
      # A name inside the author or a comment is not the recipe's.
      next unless node.ancestors("[itemscope]").first == recipe
      # Nor is an element that wraps other parts, as one that is not closed does.
      next if node["itemscope"] || node.at_css("[itemprop]")

      value = node["content"] || node["datetime"] || node.inner_html
      node["itemprop"].split.each { |key| (found[key] ||= []) << value }
    end.to_h { |key, values| [ key, key.in?(%w[recipeIngredient ingredients recipeInstructions]) ? values : values.first ] }
  end

  # Without tags and entities, with a line for each paragraph.
  def plain(value)
    fragment = Nokogiri::HTML5.fragment(value.to_s, max_tree_depth: -1, max_attributes: -1)
    fragment.css("script, style").remove
    fragment.css("br, p, li, div, h1, h2, h3, h4").each { it.add_next_sibling("\n") }
    fragment.text.strip
  end
end
