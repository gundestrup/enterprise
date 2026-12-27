# The ingredients of a recipe. Everything is shown on the recipe page.
class MealsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_recipe
  before_action -> { authorize_owner_or_admin(@recipe) }
  before_action :set_meal, only: %i[edit update destroy]

  def edit
  end

  def create
    # Rows soft-deleted by earlier versions would block the unique index.
    Meal.unscoped.deleted.where(recipe_id: @recipe.id, ingredient_id: meal_params[:ingredient_id]).delete_all
    meal = @recipe.meals.new(meal_params)

    if meal.save
      redirect_to @recipe, notice: t("flash.meal.create.notice")
    else
      redirect_to @recipe, alert: meal.errors.full_messages.to_sentence
    end
  end

  def update
    if @meal.update(meal_params)
      redirect_to @recipe, status: :see_other, notice: t("flash.meal.update.notice")
    else
      render_invalid :edit, @meal
    end
  end

  def destroy
    # A meal is a join row with no restore screen, so remove it for real.
    @meal.permanent_delete
    redirect_to @recipe, status: :see_other, notice: t("flash.meal.destroy.notice")
  end

  private

  def set_recipe
    @recipe = Recipe.friendly.find(params[:recipe_id])
  end

  def set_meal
    @meal = @recipe.meals.find(params[:id])
  end

  def meal_params
    params.expect(meal: [ :quantity, :ingredient_id, :unit_id ])
  end
end
