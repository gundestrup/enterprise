# frozen_string_literal: true

source "https://rubygems.org"

ruby "3.4.13"

# Pagination (estate standard — same major as AID)
gem "pagy", ">= 43.6.0"

# Lucide
gem "lucide-rails", "~> 0.7.4"

# Friendly URLs
gem "friendly_id", "~> 5.7"

# Use sqlite3 as the database for Active Record
gem "sqlite3", ">= 2.1"

# Authentication
gem "devise", "~> 5.0"
## Device translations
gem "devise-i18n", "~> 1.16"

## Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1"

# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 8.0"

# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails", ">= 2.2.3"

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails", "~> 2.0", ">= 2.0.23"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails", "~> 1.3", ">= 1.3.4"

# position gem for feeds
# https://github.com/brendon/positioning
gem "positioning", "~> 0.5.1"

# caching counter
gem "counter_culture", "~> 3.14"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", "~> 1.24", ">= 1.24.6", require: false

# Settings for production in .env.local; read in config/boot.rb and config/deploy.yml
gem "dotenv", "~> 3.1", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 2.0"
gem "ruby-vips", "~> 2.3"

# Full-text search with SQLite FTS5
gem "activerecord-searchable", "~> 0.1.2"

# Keeps the errors that happen, for administrators at /red
gem "rails_error_dashboard", "~> 0.18.1"

group :development, :test do
  # Finds missing and unused translations (test/i18n_test.rb)
  gem "i18n-tasks", "~> 1.2", require: false
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", "~> 1.11", ">= 1.11.1", platforms: %i[mri windows]
end

group :development do
  # Deploys the app from the developer's machine. Keep it out of the production
  # image, where it would need libssl-dev to build.
  gem "kamal", ">= 2.13.0", require: false

  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console", "~> 4.3", ">= 4.3.0"
  # Ruby style; brings rubocop itself
  gem "rubocop-rails-omakase", "~> 1.1", require: false
  # vulnability finder
  gem "brakeman", "~> 8.0", require: false
  # dependency CVE audit
  gem "bundler-audit", "~> 0.9", require: false
end

group :test do
  # Coverage report in coverage/index.html
  gem "simplecov", "~> 1.1", require: false
  gem "simplecov-cobertura", "~> 4.0", require: false
  # Browser tests (bin/rails test:system), driving headless Chrome
  gem "capybara", "~> 3.40"
  gem "selenium-webdriver", "~> 4.0"
end
