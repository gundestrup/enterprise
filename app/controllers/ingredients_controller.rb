class IngredientsController < ApplicationController
  include SoftDeleteActions

  ITEMS_PER_PAGE = 10

  before_action :authorize_admin, except: %i[index show similar]
  cache_publicly only: %i[index show]
  before_action :set_ingredient, only: %i[show edit update destroy restore approve]
  before_action -> { redirect_to_current_address(@ingredient) }, only: :show

  def index
    @ingredients = paginate_collection(Ingredient.alphabetical, per_page: ITEMS_PER_PAGE)
  end

  def deleted
    @ingredients = paginate_collection(Ingredient.unscoped.deleted.alphabetical, per_page: ITEMS_PER_PAGE)
  end

  # Those that users added while importing a recipe.
  def pending
    @ingredients = paginate_collection(Ingredient.pending.includes(:recipes), per_page: ITEMS_PER_PAGE)
  end

  # "Did you mean", for the ingredient boxes. The names are public, as the list is.
  def similar
    render json: IngredientSuggestions.for(params[:name].to_s)
  end

  def show
  end

  def new
    @ingredient = Ingredient.new
  end

  def edit
  end

  def create
    @ingredient = Ingredient.new(ingredient_params)

    if @ingredient.save
      redirect_to @ingredient, notice: default_flash_message(:create, Ingredient)
    else
      render_invalid :new, @ingredient
    end
  end

  def update
    if @ingredient.update(ingredient_params)
      redirect_to @ingredient, status: :see_other, notice: default_flash_message(:update, Ingredient)
    else
      render_invalid :edit, @ingredient
    end
  end

  def approve
    @ingredient.update_columns(approved: true, updated_at: Time.current)
    redirect_back_or_to pending_ingredients_path, status: :see_other, notice: t("flash.ingredient.approve.notice")
  end

  def destroy
    return permanently_delete_record(@ingredient, to: deleted_ingredients_path) if permanent_delete?

    if @ingredient.recipes.any?
      redirect_back_or_to @ingredient, status: :see_other, alert: t("flash.ingredient.destroy.alert")
    else
      @ingredient.soft_delete
      redirect_after_delete @ingredient, fallback: ingredients_path, notice: default_flash_message(:destroy, Ingredient)
    end
  end

  def restore
    restore_record(@ingredient, to: deleted_ingredients_path)
  end

  private

  def set_ingredient
    scope = action_name == "restore" || permanent_delete? ? Ingredient.unscoped : Ingredient
    @ingredient = scope.friendly.find(params[:id])
  end

  def ingredient_params
    params.expect(ingredient: [ :name, :description, :weight, :basic ])
  end
end
