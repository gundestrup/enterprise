# frozen_string_literal: true

# For a monitor that sends HEALTH_CHECK_API_KEY as X-API-Key. /up only says that the app
# has started; this also tries what it depends on, and answers 503 when something fails.
# The reason is in the log, not in the answer. No session, language or HTML, so it does
# not build on ApplicationController.
class HealthController < ActionController::API
  # The Content Security Policy would start a session for its nonce.
  before_action { request.session_options[:skip] = true }
  before_action :authenticate_monitor

  def show
    checks = { database: works? { database? }, cache: works? { cache? }, storage: works? { storage? } }
    healthy = checks.values.all?

    response.headers["Cache-Control"] = "no-store"
    render json: { status: healthy ? "ok" : "error", version: AppVersion.new.to_s,
      **checks.transform_values { it ? "ok" : "error" } }, status: healthy ? :ok : :service_unavailable
  end

  private

  # Without a key in the settings nobody gets in.
  def authenticate_monitor
    expected = ENV["HEALTH_CHECK_API_KEY"]
    return if expected.present? &&
      ActiveSupport::SecurityUtils.secure_compare(request.headers["X-API-Key"].to_s, expected)

    render json: { status: "unauthorized" }, status: :unauthorized
  end

  def works?
    yield.present?
  rescue StandardError => error
    Rails.error.report(error, handled: true, severity: :error)
    false
  end

  # Reads a table, so a missing or damaged file is noticed.
  def database?
    SiteSetting.uncached { SiteSetting.count } >= 0
  end

  def cache?
    token = SecureRandom.hex(8)
    Rails.cache.write("health-check", token, expires_in: 1.minute)
    Rails.cache.read("health-check") == token
  end

  # The database, uploads and backups are all written there.
  def storage?
    File.writable?(ActiveStorage::Blob.service.root)
  end
end
