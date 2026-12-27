# frozen_string_literal: true

# The rich text editor uploads through Rails' own controller, which lets anybody
# in. Only signed-in users can write a description, so only they may upload, and
# only pictures of a limited size.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.include PictureUploads
end
