module Admin
  class SiteSettingsController < ApplicationController
    before_action :authorize_admin

    def update
      setting = SiteSetting.instance

      if setting.update(params.expect(site_setting: [ :allow_signups ]))
        redirect_to admin_root_path, status: :see_other,
          notice: setting.allow_signups? ? t("flash.admin.signup_enabled") : t("flash.admin.signup_disabled")
      else
        redirect_to admin_root_path, status: :see_other, alert: setting.errors.full_messages.to_sentence
      end
    end
  end
end
