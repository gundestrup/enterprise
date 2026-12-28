module Admin
  class MaintenanceController < ApplicationController
    before_action :authorize_admin

    def cleanup
      # In the request: the default queue lives in memory and a restart loses it.
      # The job also mails the admins.
      run(t("flash.admin.cleanup_done")) { CleanupJob.perform_now }
    end

    def truncate_logs
      Dir.glob(Rails.configuration.x.log_dir.join("*.log")).each { File.truncate(it, 0) }
      done t("flash.admin.logs_truncated")
    end

    def update_counters
      run(t("flash.admin.counters_updated")) { Admin::Maintenance.update_counters }
    end

    def regenerate_slugs
      run(t("flash.admin.slugs_regenerated")) { Admin::Maintenance.regenerate_slugs }
    end

    def run_all
      run(t("flash.admin.all_done")) do
        Admin::Cleanup.call
        Admin::Maintenance.update_counters
        Admin::Maintenance.regenerate_slugs
      end
    end

    private

    def run(message)
      yield
      done message
    rescue ActiveRecord::ActiveRecordError => e
      Rails.error.report(e, severity: :error)
      redirect_to admin_root_path, status: :see_other, alert: t("flash.admin.failed")
    end

    def done(message)
      redirect_to admin_root_path, status: :see_other, notice: message
    end
  end
end
