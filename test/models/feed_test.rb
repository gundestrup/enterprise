# frozen_string_literal: true

require "test_helper"

class FeedTest < ActiveSupport::TestCase
  test "accepts only web links" do
    assert feed("https://example.com/news").valid?

    [ "javascript:alert(1)", "javascript:alert(1)//http://example.com", "see http://example.com" ].each do |link|
      assert_not feed(link).valid?, link
    end
  end

  private

  def feed(link)
    Feed.new(name: "News", description: "News", link:)
  end
end
