# frozen_string_literal: true

module Users
  # Service object to handle user deletion with recipe management
  #
  # Strategies:
  # - reassign: Transfer all recipes to another user, then delete
  # - delete_recipes: Permanently delete all recipes, then delete user
  # - delete_only: Delete user (only works if no recipes exist)
  #
  # Example:
  #   Users::DeletionService.new(
  #     user: user_to_delete,
  #     current_user: admin_user,
  #     strategy: 'reassign',
  #     reassign_to_user_id: other_user.id
  #   ).call
  class DeletionService
    attr_reader :user, :current_user, :strategy, :reassign_to_user_id, :errors, :recipes_count

    def initialize(user:, current_user:, strategy: "delete_only", reassign_to_user_id: nil)
      @user = user
      @current_user = current_user
      @strategy = strategy
      @reassign_to_user_id = reassign_to_user_id
      @errors = []
      @recipes_count = Recipe.unscoped.where(user_id: user.id).count
    end

    def call
      return false unless valid?

      ActiveRecord::Base.transaction do
        case strategy
        when "reassign"
          reassign_recipes_and_delete
        when "delete_recipes"
          delete_recipes_and_user
        when "delete_only"
          delete_user_only
        else
          @errors << I18n.t("services.users.deletion_service.invalid_strategy", strategy: strategy)
          raise ActiveRecord::Rollback
        end
      end

      errors.empty?
    end

    def success_message
      case strategy
      when "reassign"
        I18n.t("services.users.deletion_service.reassigned", email: user.email, recipes: recipes_text, target: reassign_to_user.email)
      when "delete_recipes"
        I18n.t("services.users.deletion_service.recipes_deleted", email: user.email, recipes: recipes_text)
      else
        I18n.t("services.users.deletion_service.deleted", email: user.email)
      end
    end

    private

    def recipes_text
      I18n.t("services.users.deletion_service.recipes", count: recipes_count)
    end

    def valid?
      validate_current_user_is_admin
      validate_not_deleting_self
      validate_not_last_admin
      validate_strategy_requirements

      errors.empty?
    end

    def validate_current_user_is_admin
      @errors << I18n.t("services.users.deletion_service.admin_only") unless current_user&.admin?
    end

    def validate_not_deleting_self
      @errors << I18n.t("services.users.deletion_service.own_account") if user == current_user
    end

    def validate_not_last_admin
      if user.last_admin?
        @errors << I18n.t("services.users.deletion_service.last_admin")
      end
    end

    def validate_strategy_requirements
      case strategy
      when "delete_only"
        @errors << I18n.t("services.users.deletion_service.has_recipes") if recipes_count.positive?
      when "reassign"
        validate_reassignment_target # also without recipes: the message names the target
      end
    end

    def validate_reassignment_target
      if reassign_to_user_id.blank?
        @errors << I18n.t("services.users.deletion_service.target_required")
        return
      end

      unless reassign_to_user
        @errors << I18n.t("services.users.deletion_service.target_missing")
        return
      end

      if reassign_to_user == user
        @errors << I18n.t("services.users.deletion_service.target_same")
      end
    end

    def reassign_to_user
      @reassign_to_user ||= User.find_by(id: reassign_to_user_id)
    end

    def reassign_recipes_and_delete
      # Update all recipes (active + soft-deleted) to new owner
      # Saved one by one: update_all would skip the recipe counter caches.
      Recipe.unscoped.where(user_id: user.id).find_each do |recipe|
        recipe.user = reassign_to_user
        recipe.save!(validate: false)
      end

      # Delete the user
      user.destroy!
    end

    def delete_recipes_and_user
      # Permanently destroy all recipes (cascades to associations)
      Recipe.unscoped.where(user_id: user.id).find_each(&:permanent_delete)

      # Delete the user
      user.destroy!
    end

    def delete_user_only
      # Simple deletion (will fail if recipes exist due to restrict_with_error)
      user.destroy!
    rescue ActiveRecord::RecordNotDestroyed
      @errors << I18n.t("services.users.deletion_service.not_deleted", reason: user.errors.full_messages.to_sentence)
      raise ActiveRecord::Rollback
    end
  end
end
