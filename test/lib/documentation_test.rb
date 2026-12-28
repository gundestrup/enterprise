# frozen_string_literal: true

require "test_helper"

# Nobody remembers every page after an update, so the versions and the gem list are compared.
class DocumentationTest < ActiveSupport::TestCase
  # On the page because their texts are used, but another gem brings them.
  INDIRECT_GEMS = %w[rails-i18n].freeze

  test "the dependencies page lists the gems of the Gemfile" do
    listed = read("docs/DEPENDENCIES.md").scan(/^\| `([^`]+)` \|/).flatten

    assert_equal (Bundler.definition.dependencies.map(&:name) + INDIRECT_GEMS).sort, listed.sort
    assert_empty INDIRECT_GEMS - Bundler.locked_gems.specs.map(&:name)
  end

  test "the Ruby version is the same everywhere" do
    ruby = read(".ruby-version").strip

    assert_versions ruby, /Ruby[ |]+(\d+\.\d+\.\d+)/,
      "README.md", "AGENTS.md", "docs/DEPENDENCIES.md", "docs/INSTALLATION.md"
    assert_versions ruby, /^ruby "(.+)"/, "Gemfile"
    assert_versions ruby, /RUBY_VERSION=(\S+)/, "Dockerfile"
    assert_versions ruby, /image: ruby:(\S+)/, ".github/workflows/ci.yml"
    assert_versions ruby[/\d+\.\d+/], %r{badge/ruby-([\d.]+)}, "README.md"
  end

  test "the Rails version is the same everywhere" do
    rails = Rails.version[/\d+\.\d+/]

    assert_versions rails, /Rails (\d+\.\d+)/, "README.md", "AGENTS.md"
    assert_versions rails, %r{badge/rails-([\d.]+)}, "README.md"
  end

  private

  def read(path) = Rails.root.join(path).read

  # Every mention, and at least one: a reworded page must not end the check unnoticed.
  def assert_versions(expected, pattern, *paths)
    paths.each { assert_equal [ expected ], read(it).scan(pattern).flatten.uniq, "in #{it}" }
  end
end
