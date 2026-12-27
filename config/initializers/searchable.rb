# frozen_string_literal: true

# activerecord-searchable 0.1.2 strips every letter outside A to Z from a query
# (Ruby's \w is ASCII only), which breaks Danish words. Keep all letters, and
# quote each word so that AND, OR and NOT are searched for as words.
module UnicodeSearchTerms
  def sanitize_query(terms)
    terms.to_s.scan(/[[:word:]]+/).map { %("#{it}") }.join(" ").presence
  end
end

Rails.application.config.to_prepare do
  ActiveRecord::Searchable::QueryBuilder.prepend(UnicodeSearchTerms)
end
