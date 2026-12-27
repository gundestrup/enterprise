class CategoriesController < ApplicationController
  include SoftDeleteActions

  before_action :authorize_admin, except: %i[index show]
  cache_publicly only: %i[index show]
  before_action :set_category, only: %i[show edit update destroy restore]
  before_action -> { redirect_to_current_address(@category) }, only: :show

  def index
    @categories = paginate_collection(Category.search(params[:search]))
  end

  def deleted
    @categories = paginate_collection(Category.unscoped.deleted.ordered.search(params[:search]))
  end

  def show
    @recipes = paginate_collection(@category.recipes.includes(:ingredients, :user)
      .with_rich_text_description.order(created_at: :desc))
  end

  def new
    @category = Category.new
  end

  def edit
  end

  def create
    @category = Category.new(category_params)

    if @category.save
      redirect_to categories_path, notice: default_flash_message(:create, Category)
    else
      render_invalid :new, @category
    end
  end

  def update
    if @category.update(category_params)
      redirect_to @category, status: :see_other, notice: default_flash_message(:update, Category)
    else
      render_invalid :edit, @category
    end
  end

  def destroy
    return permanently_delete_record(@category, to: deleted_categories_path) if permanent_delete?

    if @category.recipes.any?
      redirect_back_or_to categories_path, status: :see_other, alert: t("flash.category.destroy.alert")
    else
      @category.soft_delete
      redirect_back_or_to categories_path, status: :see_other, notice: default_flash_message(:destroy, Category)
    end
  end

  def restore
    restore_record(@category, to: deleted_categories_path)
  end

  private

  def set_category
    scope = action_name == "restore" || permanent_delete? ? Category.unscoped : Category
    @category = scope.friendly.find(params[:id])
  end

  def category_params
    params.expect(category: [ :name, :description ])
  end
end
