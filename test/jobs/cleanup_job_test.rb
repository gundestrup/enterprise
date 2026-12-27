# frozen_string_literal: true

require "test_helper"

class CleanupJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @admin = create_user(role: :admin, confirmed_at: Time.current)
    ActionMailer::Base.deliveries.clear
  end

  test "removes aged soft deletes and mails each admin" do
    category, other = create_category, create_category
    [ category, other ].each { it.update_columns(deleted_at: 31.days.ago) }

    perform_enqueued_jobs { CleanupJob.perform_now }

    assert_not Category.unscoped.exists?(category.id)
    assert_mail_to_admin "Cleanup Job Completed Successfully"
    assert_match(/Total[^<]*<\/strong>\s*2\b/, ActionMailer::Base.deliveries.last.body.to_s)
  end

  test "a failed cleanup mails each admin and raises" do
    with_failing_cleanup do
      perform_enqueued_jobs do
        assert_raises(ActiveRecord::StatementInvalid) { CleanupJob.perform_now }
      end
    end

    assert_mail_to_admin "Cleanup Job Failed"
    assert_match "disk full", ActionMailer::Base.deliveries.last.body.to_s
  end

  private

  def assert_mail_to_admin(subject)
    mail = ActionMailer::Base.deliveries.sole
    assert_equal [ @admin.email ], mail.to
    assert_equal subject, mail.subject
  end

  # Minitest 6 has no built-in stub.
  def with_failing_cleanup
    original = Admin::Cleanup.method(:call)
    Admin::Cleanup.define_singleton_method(:call) { raise ActiveRecord::StatementInvalid, "disk full" }
    yield
  ensure
    Admin::Cleanup.define_singleton_method(:call, original)
  end
end
