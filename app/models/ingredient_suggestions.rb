# frozen_string_literal: true

# "Did you mean": the ingredient names that hold what was typed, or are spelled
# nearly like it. They are only offered; the user decides whether one is the same.
class IngredientSuggestions
  LIMIT = 6
  MAX_LENGTH = 100

  def self.for(typed, names = Ingredient.pluck(:name), limit: LIMIT)
    typed = typed.to_s.first(MAX_LENGTH).squish.downcase
    return [] if typed.length < 2

    ranked = names.filter_map do |name|
      rank = name.downcase.include?(typed) ? 0 : spelling_distance(typed, name)
      [ rank, name.downcase, name ] if rank
    end
    ranked.sort.first(limit).map(&:last)
  end

  # How many letters differ from the nearest way to write +name+, or nil when
  # that is too many for a slip of the finger.
  def self.spelling_distance(typed, name)
    allowed = case typed.length
    when ..3 then 0
    when 4..5 then 1
    else 2
    end
    distance = forms(name).map { edits(typed, it) }.min
    distance if distance <= allowed
  end

  # "Fløde, piske" is also written "fløde", "piske fløde" and "piskefløde".
  def self.forms(name)
    plain = name.downcase.gsub(/\([^)]*\)/, " ").squish
    first, second = plain.split(",", 2).map(&:strip)
    [ name.downcase, plain, first, *([ "#{second} #{first}", "#{second}#{first}" ] if second.present?) ].compact_blank.uniq
  end

  # Damerau-Levenshtein: a letter added, left out, changed or swapped with its
  # neighbour is one edit.
  def self.edits(one, other)
    before = nil
    last = (0..other.length).to_a
    one.each_char.with_index(1) do |letter, i|
      row = [ i ]
      other.each_char.with_index(1) do |match, j|
        cost = [ last[j] + 1, row[j - 1] + 1, last[j - 1] + (letter == match ? 0 : 1) ].min
        swapped = i > 1 && j > 1 && letter == other[j - 2] && one[i - 2] == match
        cost = [ cost, before[j - 2] + 1 ].min if swapped
        row << cost
      end
      before, last = last, row
    end
    last.last
  end
  private_class_method :spelling_distance, :forms, :edits
end
