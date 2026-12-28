class ApplicationController < ActionController::Base
  # Changes to the importmap invalidate cached HTML responses.
  stale_when_importmap_changes

  include Pagy::Method
  include BrowserLocale
  include PublicCaching

  allow_browser versions: :modern

  before_action :configure_permitted_parameters, if: :devise_controller?
  # Every form of Devise that a visitor can send: sign-in, sign-up and the e-mails.
  # Counted per form and address, in the cache.
  rate_limit to: 10, within: 3.minutes, with: :refuse_repeated_attempts,
    if: -> { devise_controller? && action_name == "create" }

  # Password, confirmation and unlock e-mails: a flood would cost money and get the site
  # marked as a sender of spam. The limit for the whole site comes last, so that one
  # address cannot use it up.
  with_options within: 1.day, scope: "account-emails", with: :refuse_until_later, if: :requests_account_email? do
    rate_limit to: 10, name: "address"
    rate_limit to: 100, name: "site", by: -> { "everyone" }
  end

  helper_method :current_user_admin?

  private

  def current_user_admin?
    current_user.present? && current_user.admin?
  end

  def authorize_admin
    authenticate_user!
    deny_access unless current_user_admin?
  end

  def authorize_owner_or_admin(recipe)
    deny_access unless current_user_admin? || recipe.user == current_user
  end

  def deny_access(message = t("flash.defaults.unauthorized"))
    redirect_to root_path, status: :see_other, alert: message
  end

  # Returns to the list a delete came from, keeping its search and page. The
  # deleted record's own page is gone, so from there it goes to +fallback+.
  def redirect_after_delete(record, fallback:, **options)
    from = url_from(request.referer)
    from = nil if from && URI(from).path == polymorphic_path(record)

    redirect_to from || fallback, status: :see_other, **options
  end

  # Shows the form again, with a message, when a record could not be saved.
  def render_invalid(template, record)
    action = template == :new ? :create : :update
    flash.now[:alert] = default_flash_message(action, record.class, variant: :alert)
    render template, status: :unprocessable_content
  end

  # After a rename the old address still finds the record. Leads to the new one.
  def redirect_to_current_address(record)
    redirect_to record, status: :moved_permanently if params[:id] != record.to_param
  end

  def refuse_repeated_attempts
    redirect_to({ action: :new }, status: :see_other, alert: t("flash.user.too_many_attempts"))
  end

  def refuse_until_later
    redirect_to({ action: :new }, status: :see_other, alert: t("flash.user.too_many_requests"))
  end

  def requests_account_email?
    devise_controller? && action_name == "create" && controller_name.in?(%w[passwords confirmations unlocks])
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :name ])
    devise_parameter_sanitizer.permit(:account_update, keys: [ :name ])
  end

  def permanent_delete?
    action_name == "destroy" && params[:permanent] == "true"
  end

  # @return [Array] page of records; @pagy holds the Pagy object for the view
  def paginate_collection(collection, per_page: 12)
    @pagy, records = pagy(:offset, collection, limit: per_page)
    # Deleting or restoring the only record on the last page leaves it empty.
    @pagy, records = pagy(:offset, collection, limit: per_page, page: @pagy.last) if @pagy.page > @pagy.last
    records
  end

  def default_flash_message(action, resource_class, variant: :notice)
    resource = resource_class.model_name.human
    t("flash.#{resource_class.model_name.i18n_key}.#{action}.#{variant}",
      default: :"flash.defaults.#{action}.#{variant}", resource:)
  end
end
