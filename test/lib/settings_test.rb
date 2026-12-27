# frozen_string_literal: true

require "test_helper"
require "open3"

class SettingsTest < ActiveSupport::TestCase
  EXAMPLE = Rails.root.join(".env.example").read

  test "an empty setting counts as not set in production" do
    assert_equal "nil|465", boot("SMTP_PORT" => "", "SMTP_ADDRESS" => "465", show: %w[SMTP_PORT SMTP_ADDRESS])
  end

  test "the size of uploads is a setting, 10 MB when it is empty" do
    assert_equal 25.megabytes, max_upload("25").to_i
    assert_equal 10.megabytes, max_upload("").to_i
    assert_match(/invalid value for Integer\(\): "large"/, max_upload("large", works: false))
  end

  test "Docker can read the example: no quotes and no comment after a value" do
    settings = EXAMPLE.lines(chomp: true).reject { it.empty? || it.start_with?("#") }

    assert_empty settings.grep_v(/\A[A-Z_]+=[^\s"'#]*\z/)
  end

  private

  def boot(show:, **settings)
    run_ruby "print %w[#{show.join(' ')}].map { ENV[it] || 'nil' }.join('|')", settings
  end

  def max_upload(megabytes, works: true)
    run_ruby "require 'active_support/all'; require './app/controllers/concerns/picture_uploads'
      print PictureUploads::MAX_SIZE", { "MAX_UPLOAD_MB" => megabytes }, works:
  end

  def run_ruby(code, settings, works: true)
    output, status = Open3.capture2e({ "RAILS_ENV" => "production", **settings },
      RbConfig.ruby, "-e", "require './config/boot'; #{code}", chdir: Rails.root.to_s)
    assert_equal works, status.success?, output
    output
  end
end
