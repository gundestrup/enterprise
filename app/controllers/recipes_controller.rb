class RecipesController < ApplicationController
  include SoftDeleteActions

  before_action :authenticate_user!, except: %i[index show search]
  cache_publicly only: %i[index show]
  before_action :authorize_admin, if: -> { action_name == "deleted" || permanent_delete? }
  before_action :set_recipe, only: %i[show edit update destroy restore]
  before_action -> { redirect_to_current_address(@recipe) }, only: :show
  before_action -> { authorize_owner_or_admin(@recipe) }, only: %i[edit update destroy restore]

  def index
    @recipes = paginate_collection(Recipe.includes(:category).order(created_at: :desc))
  end

  def deleted
    @recipes = paginate_collection(Recipe.unscoped.deleted.includes(:category, :user).order(created_at: :desc))
  end

  def search
    # Emptying the field while typing stays on the page.
    return redirect_to recipes_path if params[:term].blank? && !turbo_frame_request?

    @pagy, @recipes = pagy(:offset, Recipe.search(params[:term]).includes(:category).order(created_at: :desc), limit: 12)
    @did_you_mean = RecipeSpelling.correct(params[:term]) if @pagy.count.zero?

    found = { recipes: { id: @recipes.map(&:id) } }
    @ingredients_pagy, @ingredients = pagy(:offset, Ingredient.joins(:recipes).where(found).distinct,
      limit: 10, page_key: "ingredients_page")
    @categories_pagy, @categories = pagy(:offset, Category.joins(:recipes).where(found).distinct,
      limit: 10, page_key: "categories_page")
  end

  def show
  end

  def new
    @recipe = Recipe.new
  end

  def edit
  end

  def create
    @recipe = current_user.recipes.new(recipe_params)

    if @recipe.save
      redirect_to @recipe, notice: default_flash_message(:create, Recipe)
    else
      render_invalid :new, @recipe
    end
  end

  def update
    if @recipe.update(recipe_params)
      redirect_to @recipe, status: :see_other, notice: default_flash_message(:update, Recipe)
    else
      render_invalid :edit, @recipe
    end
  end

  def restore
    restore_record(@recipe, to: user_path(@recipe.user))
  end

  def destroy
    return permanently_delete_record(@recipe, to: deleted_recipes_path) if permanent_delete?

    @recipe.destroy
    redirect_after_delete @recipe, fallback: recipes_path, notice: default_flash_message(:destroy, Recipe)
  end

  private

  def set_recipe
    scope = action_name == "restore" || permanent_delete? ? Recipe.unscoped : Recipe
    @recipe = scope.friendly.find(params[:id])
  end

  def recipe_params
    params.expect(recipe: [ :name, :description, :category_id, :kj, :fe, :kcal, :time_prep, :time_work, :servings, :freezeable ])
  end
end
