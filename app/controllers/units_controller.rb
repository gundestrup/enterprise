class UnitsController < ApplicationController
  include SoftDeleteActions

  before_action :authorize_admin, except: %i[index show]
  cache_publicly only: %i[index show]
  before_action :set_unit, only: %i[show edit update destroy restore]
  before_action -> { redirect_to_current_address(@unit) }, only: :show

  def index
    @units = paginate_collection(Unit.search(params[:search]))
  end

  def deleted
    @units = paginate_collection(Unit.unscoped.deleted.ordered.search(params[:search]))
  end

  def show
  end

  def new
    @unit = Unit.new
  end

  def edit
  end

  def create
    @unit = Unit.new(unit_params)

    if @unit.save
      redirect_to units_path, notice: default_flash_message(:create, Unit)
    else
      render_invalid :new, @unit
    end
  end

  def update
    if @unit.update(unit_params)
      redirect_to units_path, status: :see_other, notice: default_flash_message(:update, Unit)
    else
      render_invalid :edit, @unit
    end
  end

  def destroy
    return permanently_delete_record(@unit, to: deleted_units_path) if permanent_delete?

    if @unit.meals.exists?
      redirect_back_or_to units_path, status: :see_other, alert: t("flash.unit.destroy.alert")
    else
      @unit.soft_delete
      redirect_back_or_to units_path, status: :see_other, notice: default_flash_message(:destroy, Unit)
    end
  end

  def restore
    restore_record(@unit, to: deleted_units_path)
  end

  private

  def set_unit
    scope = action_name == "restore" || permanent_delete? ? Unit.unscoped : Unit
    @unit = scope.friendly.find(params[:id])
  end

  def unit_params
    params.expect(unit: [ :name, :description, :glasses, :drinks, :position, :system ])
  end
end
