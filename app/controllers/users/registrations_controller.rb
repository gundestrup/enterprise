module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :ensure_signups_allowed, only: %i[new create]
    before_action :refuse_filled_trap, only: :create
    rate_limit to: 5, within: 1.hour, name: "signups-address", only: :create, with: :refuse_until_later
    before_action :check_turnstile, only: :create
    # Every sign-up sends an e-mail, so the whole site has a limit too. It comes last, so
    # that refused attempts do not use it up.
    rate_limit to: 100, within: 1.day, name: "signups-site", only: :create, with: :refuse_until_later,
      by: -> { "everyone" }
    # Only the sign-up form may load the widget from Cloudflare.
    content_security_policy only: %i[new create], if: -> { Turnstile.enabled? } do |policy|
      policy.script_src(*policy.directives["script-src"], Turnstile::ORIGIN)
      policy.frame_src :self, Turnstile::ORIGIN
    end

    # Devise reports success even when the account could not be removed.
    def destroy
      refusal = closing_refusal
      return super unless refusal

      redirect_to edit_user_registration_path, status: :see_other, alert: refusal
    end

    private

    def closing_refusal
      return t("flash.user.cannot_remove_last_admin") if resource.last_admin?

      # Deleted recipes count too: they can still be restored.
      t("flash.user.has_recipes") if Recipe.unscoped.exists?(user_id: resource.id)
    end

    # The form has a field that people cannot see, and programs fill in.
    def refuse_filled_trap
      refuse_sign_up(:sign_up_refused) if params[:website].present?
    end

    def check_turnstile
      return unless Turnstile.enabled?
      return if Turnstile.passed?(params["cf-turnstile-response"].to_s, ip: request.remote_ip, host: request.host)

      refuse_sign_up(:sign_up_not_verified)
    end

    def refuse_sign_up(message)
      logger.warn "Sign-up refused for #{request.remote_ip}: #{message}"
      redirect_to new_user_registration_path, status: :see_other, alert: t("flash.user.#{message}")
    end

    def ensure_signups_allowed
      return if SiteSetting.allow_signups?

      redirect_to new_user_session_path, status: :see_other,
        alert: t("flash.user.signup_disabled")
    end
  end
end
