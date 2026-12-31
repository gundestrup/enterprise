# Adds a recipe from pasted text: paste, check what was read, save.
class RecipeImportsController < ApplicationController
  before_action :authenticate_user!

  # The server fetches a page for each of these.
  rate_limit to: 10, within: 1.minute, by: -> { current_user.id }, only: :preview,
    if: -> { params[:url].present? }, with: -> { refuse_link(t("recipe_imports.link.too_many")) }

  def new
  end

  def preview
    return preview_link if params[:url].present?

    text = params[:text].to_s
    return redirect_to import_recipes_path, status: :see_other if text.blank?

    @import = RecipeImport.from_text(text, user: current_user)
    return redirect_to import_recipes_path, status: :see_other, alert: t("recipe_imports.no_recipe") unless @import

    render :review
  end

  def create
    attributes = import_params
    rows = attributes.fetch(:rows, {}).values.first(RecipeText::MAX_INGREDIENTS).map { RecipeImport::Row.new(**it.to_h.symbolize_keys) }
    @import = RecipeImport.new(user: current_user, attributes:, rows:, description: attributes[:description])

    if @import.save
      redirect_to @import.recipe, notice: imported_message
    else
      flash.now[:alert] = default_flash_message(:create, Recipe, variant: :alert)
      render :review, status: :unprocessable_content
    end
  end

  private

  def preview_link
    @import = RecipeImport.from_source(RecipePage.fetch(params[:url].to_s), user: current_user)
    @import ? render(:review) : refuse_link(t("recipe_imports.link.no_recipe"))
  rescue RecipePage::AddressRefused
    refuse_link(t("recipe_imports.link.refused"))
  rescue RecipePage::Error => error
    logger.info("Recipe page not fetched: #{error.message}")
    refuse_link(t("recipe_imports.link.failed"))
  end

  # Keeps the address in the field.
  def refuse_link(message)
    flash.now[:alert] = message
    render :new, status: :unprocessable_content
  end

  def import_params
    params.expect(recipe_import: [ *RecipeImport::ATTRIBUTES, :description,
      { rows: [ [ :use, :quantity, :unit_id, :ingredient, :line, :detail, :read_as, :create ] ] } ])
  end

  def imported_message
    message = default_flash_message(:create, Recipe)
    names = @import.new_ingredients
    return message if names.empty?

    "#{message} #{t("recipe_imports.new_ingredients", names: names.to_sentence)}"
  end
end
