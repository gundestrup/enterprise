# frozen_string_literal: true

# Lets a visitor choose the language by hand, which then wins over the browser's
# Accept-Language (see BrowserLocale). A plain link, not a form: the public pages
# have no CSRF token. A signed in user's choice is also kept on the account, as
# their default language on every device.
class LocalesController < ApplicationController
  def show
    cookies[BrowserLocale::COOKIE] = { value: params[:locale], expires: 1.year.from_now, httponly: true, same_site: :lax }
    # The route only lets known languages through. No validation, so that an old
    # account with another invalid field can still change its language.
    current_user&.update_attribute(:locale, params[:locale])
    redirect_back_or_to root_path, status: :see_other
  end
end
