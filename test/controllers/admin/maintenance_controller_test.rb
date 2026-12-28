# frozen_string_literal: true

require "test_helper"

class Admin::MaintenanceControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "cleanup removes only records deleted over 30 days ago" do
    old, recent = create_category, create_category
    old.update_columns(deleted_at: 31.days.ago)
    recent.update_columns(deleted_at: 1.day.ago)

    post admin_cleanup_path

    assert_redirected_with admin_root_path, notice: "Old deleted records and unconfirmed accounts have been removed."
    assert_not Category.unscoped.exists?(old.id)
    assert Category.unscoped.exists?(recent.id)
  end

  test "truncate empties the log files" do
    log = Rails.configuration.x.log_dir.join("example-#{Process.pid}.log")
    log.dirname.mkpath
    log.write("line\n")

    get admin_root_path
    assert_select "form[action=?]", admin_truncate_logs_path
    assert_select "td", log.basename.to_s

    post admin_truncate_logs_path

    assert_redirected_with admin_root_path, notice: "Log files have been truncated successfully."
    assert_equal 0, log.size
  ensure
    log&.delete
  end

  # In production the app logs to standard output.
  test "offers nothing to truncate where there are no log files" do
    log_dir = Rails.configuration.x.log_dir
    Rails.configuration.x.log_dir = Rails.root.join("tmp/no_logs_here")

    get admin_root_path

    assert_response :success
    assert_select "form[action=?]", admin_truncate_logs_path, false
  ensure
    Rails.configuration.x.log_dir = log_dir
  end

  test "update counters repairs a wrong count" do
    category = create_recipe.category
    category.update_columns(recipes_active_count: 9)

    post admin_update_counters_path

    assert_redirected_with admin_root_path, notice: "Counter caches have been updated successfully."
    assert_equal 1, category.reload.recipes_active_count
  end

  test "regenerate slugs repairs a wrong slug" do
    category = create_category(name: "Soups")
    category.update_columns(slug: "wrong")

    post admin_regenerate_slugs_path

    assert_redirected_with admin_root_path, notice: "Slugs have been regenerated successfully for all models."
    assert_equal "soups", category.reload.slug
  end

  test "run all does cleanup, counters and slugs" do
    old = create_category
    old.update_columns(deleted_at: 31.days.ago)
    category = create_category(name: "Soups")
    category.update_columns(slug: "wrong", recipes_active_count: 9)
    create_recipe(category:)
    category.update_columns(recipes_active_count: 9)

    post admin_run_all_tasks_path

    assert_redirected_to admin_root_path
    assert_not Category.unscoped.exists?(old.id)
    assert_equal [ "soups", 1 ], category.reload.values_at(:slug, :recipes_active_count)
  end

  test "says so when a task fails" do
    create_category(name: "Soups").update_columns(slug: "wrong")
    # A real database error, undone with the test's transaction.
    ActiveRecord::Base.connection.execute(<<~SQL)
      CREATE TRIGGER refuse_slugs BEFORE UPDATE ON categories BEGIN SELECT RAISE(ABORT, 'refused'); END
    SQL

    post admin_regenerate_slugs_path

    assert_redirected_with admin_root_path, alert: I18n.t("flash.admin.failed")
  end
end
