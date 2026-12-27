module Admin
  class DashboardController < ApplicationController
    before_action :authorize_admin

    def index
      @deleted_counts = Admin::DeletedRecordsSummary.call
      # None in production, where the app logs to standard output.
      @log_files = Rails.configuration.x.log_dir.glob("*.log").sort.to_h { [ it.basename.to_s, File.size?(it).to_i ] }
      @site_setting = SiteSetting.instance
    end
  end
end
