# frozen_string_literal: true

# Lets a shared cache, such as the reverse proxy, keep a public page for a
# visitor who has no session. Such a request gets no session cookie, no CSRF
# token and no per-session script nonce, and the page is marked public for a
# short time, for the shared cache only: the browser must ask again, or a visitor
# who signs in would be shown the signed out page from its own cache. A request
# that carries the session cookie, or a signed in user, is left alone and stays
# private, and so is one with the language cookie. See docs/CACHING.md.
module PublicCaching
  extend ActiveSupport::Concern

  PUBLIC_CACHE_TTL = 1.minute

  class_methods do
    # Marks the given actions as cacheable for visitors without a session.
    def cache_publicly(**options)
      before_action :cache_for_visitors, **options
    end
  end

  private

  def cache_for_visitors
    return if request.cookies.key?(Rails.application.config.session_options[:key]) || user_signed_in?
    return if request.cookies.key?(BrowserLocale::COOKIE.to_s) # chose a language by hand

    cache_for_everyone
  end

  # Only for a response that is the same whoever asks, such as the sitemap.
  def cache_for_everyone
    skip_session
    expires_in 0, public: true, "s-maxage": PUBLIC_CACHE_TTL.to_i
    response.headers["X-Accel-Expires"] = PUBLIC_CACHE_TTL.to_i.to_s
  end

  # No session cookie on the response, so that a shared cache may keep it.
  def skip_session
    request.session_options[:skip] = true
  end
end
