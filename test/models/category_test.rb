# frozen_string_literal: true

require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  test "normalizes name casing and whitespace before validation" do
    category = create_category(name: "   fancy tacos  deluxe ")
    assert_equal "Fancy Tacos Deluxe", category.name
  end

  test "default scope hides soft deleted records" do
    active = create_category(name: "Visible")
    deleted = create_category(name: "Hidden")

    deleted.soft_delete

    assert_includes Category.all, active
    refute_includes Category.all, deleted
    assert_includes Category.unscoped.deleted, deleted
  end

  test "search matches case-insensitively" do
    spicy = create_category(name: "Spicy Food")
    create_category(name: "Dessert")

    results = Category.search("spicy")
    assert_equal [ spicy.id ], results.pluck(:id)
  end

  test "slug regenerates when name changes" do
    category = create_category(name: "Original Name")
    original_slug = category.slug

    category.update!(name: "Updated Name")

    assert_not_equal original_slug, category.slug
    assert_equal "updated-name", category.slug
  end

  test "sorts names without regard to case" do
    %w[Zebra apple Mango].each { create_category.update_column(:name, it) }

    assert_equal %w[apple Mango Zebra], Category.pluck(:name)
  end
end
