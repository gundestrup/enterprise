class CleanupJob < ApplicationJob
  queue_as :default

  def perform(*_args)
    removed = Admin::Cleanup.call.values.sum

    # Notify admin when done
    User.admin.find_each do |admin|
      AdminMailer.cleanup_complete(admin, removed).deliver_later
    end
  rescue => e
    Rails.logger.error "Cleanup job failed: #{e.message}"
    User.admin.find_each do |admin|
      AdminMailer.cleanup_failed(admin, e.message).deliver_later
    end
    raise # Re-raise to mark job as failed
  end
end
