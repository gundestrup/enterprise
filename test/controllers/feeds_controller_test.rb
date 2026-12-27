# frozen_string_literal: true

require "test_helper"

class FeedsControllerTest < ActionDispatch::IntegrationTest
  setup { @feed = create_feed("News") }

  test "lists feeds to visitors" do
    get feeds_path

    assert_select "body", /News/
    assert_select "link[rel=alternate][href=?]", feeds_url(format: :xml)
  end

  test "publishes each feed in RSS and Atom" do
    get feeds_path(format: :xml)
    assert_equal [ "News" ], xml.xpath("/rss/channel/item/title").map(&:text)

    get feeds_path(format: :atom)
    assert_equal [ "News" ], xml.xpath("/a:feed/a:entry/a:title", a: "http://www.w3.org/2005/Atom").map(&:text)
  end

  test "readers revalidate and see every change" do
    other = create_feed("Old")
    other.update_column(:updated_at, 1.day.ago)

    get feeds_path(format: :xml)
    assert_equal "public, no-cache", response.headers["Cache-Control"]
    assert_nil response.headers["Last-Modified"]
    etag = response.headers["ETag"]

    get feeds_path(format: :xml), headers: { "If-None-Match" => etag }
    assert_response :not_modified

    other.destroy # not the last updated one
    get feeds_path(format: :xml), headers: { "If-None-Match" => etag }
    assert_response :success
  end

  test "adds, changes, reorders and removes feeds" do
    sign_in_admin

    get new_feed_path
    assert_select "turbo-frame form[action=?]", feeds_path

    post feeds_path, params: { feed: { name: "Two", link: "https://example.com/two", description: "Two" } }
    assert_redirected_with feeds_path, notice: "Feed was successfully created."
    second = Feed.find_by!(name: "Two")

    get edit_feed_path(second)
    assert_select "input[name='feed[name]'][value=Two]"

    patch feed_path(second), params: { feed: { name: "Second" } }
    assert_redirected_with feeds_path, notice: "Feed was successfully updated."

    patch reposition_feed_path(second, position: :higher)
    assert_redirected_with feeds_path, notice: "Feed position updated successfully."
    assert_equal [ "Second", "News" ], Feed.pluck(:name)

    delete feed_path(second)
    assert_redirected_with feeds_path, notice: "Feed was successfully deleted."
    assert_equal [ "News" ], Feed.pluck(:name)
  end

  test "reports a move that is not possible" do
    sign_in_admin

    patch reposition_feed_path(@feed, position: :higher)

    assert_redirected_with feeds_path, alert: "Failed to update feed position."
  end

  private

  def xml
    Nokogiri::XML(response.body) { it.strict }
  end

  def create_feed(name)
    Feed.create!(name:, link: "https://example.com/#{name.downcase}", description: name)
  end

  test "moves a feed to the top and the bottom" do
    create_feed("Two")
    third = create_feed("Three")
    sign_in_admin

    patch reposition_feed_path(third, position: :top)
    assert_equal %w[Three News Two], Feed.pluck(:name)

    patch reposition_feed_path(third, position: :bottom)
    assert_equal %w[News Two Three], Feed.pluck(:name)

    patch reposition_feed_path(@feed, position: :lower)
    assert_equal %w[Two News Three], Feed.pluck(:name)
  end
end
