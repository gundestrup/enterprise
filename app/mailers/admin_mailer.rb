class AdminMailer < ApplicationMailer
  def cleanup_complete(admin, removed_count)
    @admin = admin
    @removed_count = removed_count
    mail(
      to: @admin.email,
      subject: t("admin.mailers.cleanup_complete.subject"),
      template_path: "admin/mailers"
    )
  end

  def cleanup_failed(admin, error_message)
    @admin = admin
    @error_message = error_message
    mail(
      to: @admin.email,
      subject: t("admin.mailers.cleanup_failed.subject"),
      template_path: "admin/mailers"
    )
  end
end
