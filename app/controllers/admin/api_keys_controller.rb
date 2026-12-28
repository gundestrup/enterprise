module Admin
  class ApiKeysController < ApplicationController
    before_action :authorize_admin

    def index
      @api_keys = ApiKey.includes(:user).order(created_at: :desc)
      # Shown once, right after it was made. Taken out here, so the layout does not show
      # it as an ordinary message.
      @new_token = flash[:new_api_key]
      flash.delete(:new_api_key)
      no_store if @new_token
    end

    def new
      @api_key = ApiKey.new(user: current_user)
    end

    def create
      @api_key = ApiKey.new(params.expect(api_key: [ :name, :user_id, :expires_on ]))
      return render_invalid(:new, @api_key) unless @api_key.save

      flash[:new_api_key] = @api_key.token
      redirect_to admin_api_keys_path, notice: default_flash_message(:create, ApiKey)
    end

    def destroy
      ApiKey.find(params[:id]).destroy!
      redirect_to admin_api_keys_path, status: :see_other, notice: t("flash.api_key.destroy.notice")
    end
  end
end
