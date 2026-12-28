# frozen_string_literal: true

require "test_helper"

class AppVersionTest < ActiveSupport::TestCase
  URL = "https://github.com/gundestrup/enterprise"

  setup do
    @root = Pathname(Dir.mktmpdir)
    write "- A new button."
  end

  teardown { @root.rmtree }

  test "VERSION is the newest release in the changelog" do
    version = AppVersion.new.to_s
    changelog = Rails.root.join("CHANGELOG.md").read

    assert_match(/\A\d+\.\d+\.\d+\z/, version)
    assert_equal version, changelog[/^## \[(\d[^\]]*)\] - \d{4}-\d\d-\d\d$/, 1]
    assert_includes changelog, "[Unreleased]: #{URL}/compare/v#{version}...main\n"
    assert_includes changelog, "[#{version}]: #{URL}/releases/tag/v#{version}\n"
  end

  test "raises the patch, minor or major number" do
    { "patch" => "1.9.4", "minor" => "1.10.0", "major" => "2.0.0" }.each do |part, version|
      write "- A new button."

      assert_equal version, bump(part)
      assert_equal "#{version}\n", @root.join("VERSION").read
    end
  end

  test "moves the unreleased changes to a dated heading" do
    bump "patch"

    assert_equal <<~MARKDOWN, @root.join("CHANGELOG.md").read
      # Changelog

      ## [Unreleased]

      ## [1.9.4] - 2027-01-02

      - A new button.

      ## [1.9.3] - 2026-12-31

      - Old.

      [Unreleased]: #{URL}/compare/v1.9.4...main
      [1.9.4]: #{URL}/releases/tag/v1.9.4
      [1.9.3]: #{URL}/releases/tag/v1.9.3
    MARKDOWN
  end

  test "changes nothing for an unknown part or without changes to release" do
    assert_refused("Use patch, minor or major") { bump "large" }
    assert_refused("Use patch, minor or major") { bump nil }

    write ""
    assert_refused("CHANGELOG.md has nothing under Unreleased") { bump "patch" }
  end

  private

  def bump(part) = AppVersion.new(@root).bump(part, date: Date.new(2027, 1, 2))

  def assert_refused(message, &)
    assert_no_changes -> { @root.children.sort.map(&:read) } do
      assert_equal message, assert_raises(ArgumentError, &).message
    end
  end

  def write(unreleased)
    @root.join("VERSION").write("1.9.3\n")
    @root.join("CHANGELOG.md").write([ "# Changelog", "## [Unreleased]", unreleased.presence,
      "## [1.9.3] - 2026-12-31", "- Old.",
      "[Unreleased]: #{URL}/compare/v1.9.3...main\n[1.9.3]: #{URL}/releases/tag/v1.9.3\n" ].compact.join("\n\n"))
  end
end
