# frozen_string_literal: true

class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Rows where any of the SQL +columns+ contains +term+, ignoring case.
  def self.containing(term, *columns)
    matches = columns.map { "unicode_lower(#{it}) LIKE :pattern ESCAPE '\\'" }.join(" OR ")
    where(matches, pattern: "%#{sanitize_sql_like(term.to_s.downcase)}%")
  end
end
