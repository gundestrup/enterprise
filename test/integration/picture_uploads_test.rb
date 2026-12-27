# frozen_string_literal: true

require "test_helper"

# The editor uploads through Rails' own controllers.
class PictureUploadsTest < ActionDispatch::IntegrationTest
  setup { sign_in create_user(confirmed_at: Time.current) }

  test "takes the four picture types up to the limit" do
    %w[image/jpeg image/png image/webp image/gif].each { announce content_type: it }
    announce byte_size: 10.megabytes

    assert_equal 5, ActiveStorage::Blob.count
  end

  test "refuses a file that is too large, empty or without a size" do
    [ 10.megabytes + 1, 0, -1, nil, "large" ].each { announce byte_size: it, status: :unprocessable_content }

    assert_equal 0, ActiveStorage::Blob.count
  end

  test "refuses other types" do
    [ "text/html", "image/svg+xml", "application/pdf", "image/png; x", "", nil ].each do
      announce content_type: it, status: :unprocessable_content
    end

    assert_equal 0, ActiveStorage::Blob.count
  end

  test "stores no more than was announced" do
    announce byte_size: 5
    address = response.parsed_body["direct_upload"]["url"]

    put address, params: "hello and much more", headers: { "Content-Type" => "image/png" }
    assert_response :unprocessable_content
    assert_not ActiveStorage::Blob.sole.service.exist?(ActiveStorage::Blob.sole.key)

    put address, params: "hello", headers: { "Content-Type" => "image/png" }
    assert_response :no_content
    assert_equal "hello", ActiveStorage::Blob.sole.download
  end

  private

  def announce(status: :success, **blob)
    post rails_direct_uploads_path, as: :json, params: { blob: { filename: "leek.png", byte_size: 5,
      checksum: Digest::MD5.base64digest("hello"), content_type: "image/png", **blob } }
    assert_response status
  end
end
