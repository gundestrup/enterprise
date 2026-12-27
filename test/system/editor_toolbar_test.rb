# frozen_string_literal: true

require "application_system_test_case"

class EditorToolbarTest < ApplicationSystemTestCase
  setup do
    sign_in_admin
    visit new_ingredient_path
    fill_in "Name", with: "Leek"
    assert_selector "trix-toolbar"
  end

  { "bold" => "strong", "italic" => "em", "strike" => "del", "heading1" => "h1", "quote" => "blockquote",
    "code" => "pre", "bullet" => "ul li", "number" => "ol li" }.each do |button, element|
    test "formats with the #{button} button" do
      press button
      editor.send_keys "Sample"

      assert_selector "trix-editor #{element}", text: "Sample"
    end
  end

  test "adds a link" do
    editor.send_keys "Recipe"
    editor.send_keys [ modifier, "a" ]
    press "href"
    find("trix-toolbar input[type=url]").set("https://example.com")
    find("trix-toolbar input[value=Link]").click

    assert_selector "trix-editor a[href='https://example.com']", text: "Recipe"
  end

  test "indents and outdents a list" do
    press "bullet"
    editor.send_keys "One", :enter, "Two"
    find("[data-trix-action=increaseNestingLevel]").click
    assert_selector "trix-editor ul ul li", text: "Two"

    find("[data-trix-action=decreaseNestingLevel]").click
    assert_no_selector "trix-editor ul ul"
  end

  test "undoes and redoes" do
    press "bold"
    editor.send_keys "Sample"
    assert_selector "trix-editor", text: "Sample"

    find("[data-trix-action=undo]").click
    assert_no_selector "trix-editor", text: "Sample"
    find("[data-trix-action=redo]").click
    assert_selector "trix-editor", text: "Sample"
  end

  test "has a tooltip on every button" do
    all("trix-toolbar button").each { assert_predicate it[:title], :present? }
  end

  test "removes an attached picture again" do
    execute_script <<~JS
      document.querySelector("trix-editor").editor.insertFile(new File(["hello"], "leek.png", { type: "image/png" }))
    JS
    assert_selector "trix-editor figure[data-trix-attachment*='sgid']"
    find("trix-editor figure").click
    find("trix-editor [data-trix-action=remove]").click

    assert_no_selector "trix-editor figure"
  end

  private

  def editor
    find("trix-editor")
  end

  def press(attribute)
    find("trix-toolbar [data-trix-attribute=#{attribute}]").click
  end

  def modifier
    RUBY_PLATFORM.include?("darwin") ? :command : :control
  end
end
