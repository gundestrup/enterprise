# frozen_string_literal: true

require "test_helper"

class UnitTest < ActiveSupport::TestCase
  test "tidies spaces and compares names without case" do
    assert_equal "table spoon", Unit.create!(name: "  table   spoon ").name
    assert_not Unit.new(name: "Table Spoon").valid?
  end

  test "rejects markup in a name" do
    assert_not Unit.new(name: "<b>g</b>").valid?
  end

  test "search matches name or description" do
    gram = Unit.create!(name: "gram", description: "Weight")
    Unit.create!(name: "litre", description: "Volume")

    assert_equal [ gram ], Unit.search("WEIGH").to_a
    assert_empty Unit.search("%")
  end

  test "ignores case for every letter, as the Danish names need" do
    unit = Unit.create!(name: "Æske", description: "Øl og Å")

    assert_not Unit.new(name: "æske").valid?
    assert_equal [ unit ], Unit.search("æSKE").to_a
    assert_equal [ unit ], Unit.search("øL OG å").to_a
  end

  test "search treats percent and underscore as text" do
    half = Unit.create!(name: "half", description: "50% of a cup_size")

    assert_equal [ half ], Unit.search("50%").to_a
    assert_equal [ half ], Unit.search("cup_size").to_a
    assert_empty Unit.search("5%0")
  end
end
