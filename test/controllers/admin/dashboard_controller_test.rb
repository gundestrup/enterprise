# frozen_string_literal: true

require "test_helper"

class Admin::DashboardControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_admin }

  test "counts recent and aged soft deletes separately" do
    create_category.update_columns(deleted_at: 1.day.ago)
    2.times { create_category.update_columns(deleted_at: 31.days.ago) }

    get admin_root_path

    assert_select "a[href=?]", deleted_categories_path do
      assert_select ".tag", "1 under 30d"
      assert_select ".tag", "2 over 30d"
    end
  end
end
