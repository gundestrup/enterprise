# frozen_string_literal: true

# What the rich text editor may upload, for Rails' own upload controller (see
# config/initializers/active_storage.rb). Rails refuses a file that is not as large as
# announced here. The editor checks the same before it sends (rich_text_controller.js).
module PictureUploads
  extend ActiveSupport::Concern

  # In whole megabytes. A value that is not a number stops the app from starting.
  MAX_SIZE = Integer(ENV.fetch("MAX_UPLOAD_MB", "10"), 10).megabytes
  CONTENT_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze

  included do
    before_action :authenticate_user!, :accept_only_pictures
  end

  private

  def accept_only_pictures
    upload = params.expect(blob: [ :byte_size, :content_type ])
    size_allowed = upload[:byte_size].to_i.between?(1, MAX_SIZE)

    head :unprocessable_content unless size_allowed && CONTENT_TYPES.include?(upload[:content_type])
  end
end
