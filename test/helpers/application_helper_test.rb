# frozen_string_literal: true

require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  include LucideRails::RailsHelper
  test "action_button without a method is a labelled link" do
    link = fragment(action_button(:edit, "/items/1/edit")).at("a")

    assert_equal "/items/1/edit", link["href"]
    assert_equal "Edit this item", link["aria-label"]
  end

  test "action_button takes its own label and tooltip" do
    link = fragment(action_button(:edit, "/items/1/edit", variant: :headline, label: "Rename", tooltip: "Rename it")).at("a")

    assert_equal "Rename", link.text.strip
    assert_equal "Rename it", link["aria-label"]
  end

  test "action_button with a method renders a form with confirm data" do
    html = action_button(:delete, "/items/1", method: :delete, confirm: "Sure?", data: { turbo_frame: "_top" })
    form = Nokogiri::HTML5.fragment(html).at("form")

    assert_equal "/items/1", form["action"]
    assert_equal "delete", form.at("input[name=_method]")["value"]
    assert_equal "Sure?", form["data-turbo-confirm"]
    assert_equal "_top", form["data-turbo-frame"]
    assert_equal "Delete this item", form.at("button[type=submit]")["aria-label"]
  end

  test "action_button rejects an unknown action or variant" do
    assert_raises(ArgumentError) { action_button(:not_a_real_action, "/items") }
    assert_raises(ArgumentError) { action_button(:edit, "/items", variant: :bogus) }
  end

  private

  def fragment(html)
    Nokogiri::HTML5.fragment(html)
  end
end
