# frozen_string_literal: true

# Shows each request in the language saved on the signed in user's account, else
# the one the visitor chose with the language switch (a cookie), else the one the
# browser asks for (Accept-Language), when the app has it, and in the default
# language otherwise. The account comes first, so that a choice made on one device
# is not undone by an older cookie on another. The response says it varies by the
# header, so a shared cache can keep one copy per language; a request with the
# cookie is kept out of shared caches (see PublicCaching).
module BrowserLocale
  extend ActiveSupport::Concern

  COOKIE = :locale

  private

  # Around the whole action, not an around_action: Devise puts its own filters
  # first, and their messages need the language too.
  def process_action(*)
    use_browser_locale { super }
  end

  def use_browser_locale
    response.headers["Vary"] = [ response.headers["Vary"], "Accept-Language" ].compact_blank.join(", ")
    # Looking up the user can end an expired session, and Devise words that
    # message in the current language, so there must be one already.
    I18n.with_locale(chosen_locale || browser_locale) do
      I18n.with_locale(user_locale || I18n.locale) do
        Pagy::I18n.locale = I18n.locale # Pagy keeps its own language setting
        yield
      end
    end
  end

  # @return [Symbol, nil] the language chosen with the switch, if the app has it
  def chosen_locale
    available_locale(cookies[COOKIE])
  end

  # @return [Symbol, nil] the signed in user's saved language
  def user_locale
    available_locale(current_user&.locale)
  end

  # @return [Symbol] the first language in Accept-Language that the app has
  def browser_locale
    accepted_languages.lazy.filter_map { available_locale(it) }.first || I18n.default_locale
  end

  # @return [Array<String>] the languages in Accept-Language, the most wanted first,
  #   without those the browser refuses (q=0)
  def accepted_languages
    header = request.headers["Accept-Language"].to_s
    preferred = header.split(",").filter_map { language_and_quality(it) }
    preferred.sort_by { |_, quality| -quality }.filter_map { |language, quality| language unless quality.zero? }
  end

  # @return [Array(String, Float), nil] one entry of Accept-Language, such as
  #   "da-DK;q=0.8", as ["da", 0.8]
  def language_and_quality(entry)
    tag, *options = entry.split(";").map(&:strip)
    return if tag.blank?

    quality = options.find { it.start_with?("q=") }&.delete_prefix("q=") || 1
    [ tag.downcase.split("-").first, quality.to_f ]
  end

  # @return [Symbol, nil] +name+ as a language of the app, or nil if the app has not got it
  def available_locale(name)
    name.to_sym if I18n.available_locales.map(&:to_s).include?(name.to_s)
  end
end
