# Restore and permanent delete for controllers of SoftDeletable models. Both
# return to the list they came from; +to+ is for requests without a referrer.
module SoftDeleteActions
  extend ActiveSupport::Concern

  private

  def restore_record(record, to:)
    if record.restore
      redirect_back_or_to to, status: :see_other, notice: default_flash_message(:restore, record.class)
    else
      redirect_back_or_to to, status: :see_other, alert: default_flash_message(:restore, record.class, variant: :alert)
    end
  end

  def permanently_delete_record(record, to:)
    if record.permanent_delete
      redirect_back_or_to to, status: :see_other, notice: default_flash_message(:permanent_delete, record.class)
    else
      redirect_back_or_to to, status: :see_other, alert: record.errors.full_messages.to_sentence
    end
  end
end
