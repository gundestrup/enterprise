# frozen_string_literal: true

# Errors are kept in a database of their own (config/database.yml) and shown to
# administrators at /red. Everything not set here has the gem's default, and what it can do
# more is in https://github.com/AnjanJ/rails_error_dashboard/blob/main/docs/guides/CONFIGURATION.md
RailsErrorDashboard.configure do |config|
  config.use_separate_database = true
  config.database = :error_dashboard

  # The app's own sign-in, not a second password. Runs in the gem's controller, which has
  # Devise's helpers but not those of ApplicationController.
  config.authenticate_with = -> {
    current_user&.admin? ||
      redirect_to(main_app.root_path, status: :see_other, alert: I18n.t("flash.defaults.unauthorized"))
  }

  # Saved before the answer is sent: the default job queue is in memory, so a crash would
  # lose the very error that explains it.
  config.async_logging = false
  # Removed by Admin::Cleanup when not seen for this long.
  config.retention_days = 90

  config.application_name = "Enterprise"
  config.app_version = Rails.root.join("VERSION").read.chomp
  # The deployed commit: Kamal sets this in the container, which has no .git to read it from.
  config.git_sha = ENV["KAMAL_VERSION"]
  # Shows the lines of code around the error.
  config.enable_source_code_integration = true
end

# The gem leaves out fields named email, but not an address inside a text, such as a mail
# server's "550 <someone@example.com> user unknown". Two of the fields are JSON, which writes
# "<" as "\u003c": such codes are kept whole. The lengths are limited, so that a long text
# without an address costs no time.
RailsErrorDashboard::Services::SensitiveDataFilter.singleton_class.prepend(Module.new do
  def filter_attributes(attributes)
    address = /(?<code>\\u\h{4}|\\.)|[[:word:].+%-]{1,64}(?:@|%40)[[:word:]-]{1,63}(?:\.[[:word:]-]{1,63})+/

    super.to_h do |field, value|
      next [ field, value ] unless self::FILTERED_FIELDS.include?(field) && value.is_a?(String)

      [ field, value.gsub(address) { $~[:code] || self::FILTERED_REPLACEMENT } ]
    end
  end
end)

# The gem's pages load these from a CDN. They are named one by one, so nothing else there
# may run, and only on these pages. Google's fonts are left out: the browser's own are used.
# After updating the gem, test/integration/error_dashboard_test.rb tells what changed.
Rails.application.config.to_prepare do
  RailsErrorDashboard::ApplicationController.content_security_policy do |policy|
    npm = "https://cdn.jsdelivr.net/npm"
    policy.script_src :self,
      "#{npm}/chart.js@4.4.0/dist/chart.umd.js",
      "#{npm}/chartjs-adapter-date-fns@3.0.0/dist/chartjs-adapter-date-fns.bundle.min.js",
      "#{npm}/chartkick@5.0.1/dist/chartkick.min.js",
      "#{npm}/@highlightjs/cdn-assets@11.9.0/highlight.min.js",
      "#{npm}/highlightjs-line-numbers.js@2.8.0/dist/highlightjs-line-numbers.min.js",
      "#{npm}/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js",
      "#{npm}/@hotwired/stimulus@3.2.2/dist/stimulus.umd.js"
    policy.style_src :self, :unsafe_inline,
      "#{npm}/bootstrap-icons@1.11.3/font/bootstrap-icons.min.css",
      "#{npm}/@catppuccin/highlightjs@1.0.0/css/catppuccin-mocha.css"
    policy.font_src :self, "#{npm}/bootstrap-icons@1.11.3/font/"
  end
end
