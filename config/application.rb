require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module EnterpriceRails
  class Application < Rails::Application
    # Framework defaults for the Rails version the app targets.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # English is the default; a visitor's browser can ask for Danish.
    config.i18n.available_locales = [ :en, :da ]
    config.i18n.default_locale = :en
    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.yml")]

    # Directory the admin dashboard reports on and truncates.
    config.x.log_dir = root.join("log")

    # Browser features the site never uses, also not in anything it embeds. Rails' own
    # permissions_policy still sends the old header name, which browsers ignore.
    config.action_dispatch.default_headers["Permissions-Policy"] =
      "camera=(), geolocation=(), microphone=(), payment=(), usb=(), screen-wake-lock=(self)"

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
