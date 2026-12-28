ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.

# In production the settings may come from .env.local; variables that are already set
# win. The image has no such file: Docker and Kamal pass the settings on. An empty one,
# as Docker makes of "SMTP_PORT=", counts as not set.
if ENV["RAILS_ENV"] == "production"
  require "dotenv"
  Dotenv.load(File.expand_path("../.env.local", __dir__))
  %w[APP_HOST ALLOWED_HOSTS FORCE_SSL SECRET_KEY_BASE DEFAULT_FROM_EMAIL SMTP_ADDRESS SMTP_PORT SMTP_USERNAME
    SMTP_PASSWORD TURNSTILE_SITE_KEY TURNSTILE_SECRET_KEY HEALTH_CHECK_API_KEY MAX_UPLOAD_MB SEED_LANGUAGE RAILS_LOG_LEVEL
    RAILS_MAX_THREADS].each { |name| ENV.delete(name) if ENV[name] == "" }
end
