module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :ensure_signups_allowed, only: %i[new create]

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

    def ensure_signups_allowed
      return if SiteSetting.allow_signups?

      redirect_to new_user_session_path, status: :see_other,
        alert: t("flash.user.signup_disabled")
    end
  end
end
