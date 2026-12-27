# frozen_string_literal: true

require "test_helper"

class VersionTest < ActiveSupport::TestCase
  test "VERSION is the newest release in the changelog" do
    version = Rails.root.join("VERSION").read.chomp
    changelog = Rails.root.join("CHANGELOG.md").read

    assert_match(/\A\d+\.\d+\.\d+\z/, version)
    assert_equal version, changelog[/^## \[(\d[^\]]*)\] - \d{4}-\d\d-\d\d$/, 1]
    assert_includes changelog, "[#{version}]: https://github.com/gundestrup/enterprise/releases/tag/v#{version}\n"
  end
end
