# frozen_string_literal: true

require "net/http"

# Cloudflare Turnstile tells people from programs on the sign-up form. It is on when both
# keys are set in .env.local, and nothing is loaded from Cloudflare otherwise.
module Turnstile
  ORIGIN = "https://challenges.cloudflare.com"
  VERIFY_URL = URI("#{ORIGIN}/turnstile/v0/siteverify")
  SCRIPT_URL = "#{ORIGIN}/turnstile/v0/api.js"
  # Names our form in the widget and in Cloudflare's answer.
  ACTION = "signup"
  MAX_TOKEN_LENGTH = 2048

  class << self
    def enabled?
      site_key.present? && ENV["TURNSTILE_SECRET_KEY"].present?
    end

    def site_key
      ENV["TURNSTILE_SITE_KEY"]
    end

    # Whether Cloudflare accepts the token the widget put in the form. No answer counts
    # as no: programs must not get in just when they cannot be checked.
    def passed?(token, ip:, host:)
      return false if token.blank? || token.length > MAX_TOKEN_LENGTH

      answer = verify(secret: ENV.fetch("TURNSTILE_SECRET_KEY"), response: token, remoteip: ip)
      answer["success"] == true && ours?(answer, host)
    rescue StandardError => error
      Rails.logger.error "Turnstile could not check: #{error.class}: #{error.message}"
      false
    end

    private

    # A token from another form or site does not count. Only checked in production,
    # because Cloudflare's test keys answer with made-up values.
    def ours?(answer, host)
      !Rails.env.production? || (answer["action"] == ACTION && answer["hostname"] == host)
    end

    def verify(fields)
      Net::HTTP.start(VERIFY_URL.host, VERIFY_URL.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        JSON.parse(http.post(VERIFY_URL.path, URI.encode_www_form(fields), "Content-Type" => "application/x-www-form-urlencoded").body)
      end
    end
  end
end
