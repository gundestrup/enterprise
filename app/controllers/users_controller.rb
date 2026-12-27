class UsersController < ApplicationController
  before_action :authenticate_user!
  before_action :authorize_admin, except: :show
  before_action :set_user, except: %i[index new create]

  def index
    @users = paginate_collection(User.order(created_at: :desc))
  end

  def show
    return deny_access(t("flash.user.unauthorized")) unless current_user == @user || current_user_admin?

    @recipes = paginate_collection(Recipe.unscoped.where(user_id: @user.id)
      .includes(:category, :ingredients).with_rich_text_description.order(created_at: :desc))
  end

  def new
    @user = User.new
  end

  # Nobody else learns the password: the user chooses it through the e-mailed link.
  def create
    @user = User.new(params.expect(user: [ :email, :name ]))
    @user.password = SecureRandom.base58(24)
    @user.skip_confirmation!

    if @user.save
      @user.send_reset_password_instructions
      redirect_to users_path, notice: t("flash.user.create.notice", email: @user.email)
    else
      render_invalid :new, @user
    end
  end

  def make_admin
    @user.admin!
    redirect_to users_path, status: :see_other, notice: t("flash.user.make_admin.notice", email: @user.email)
  end

  def remove_admin
    if @user.last_admin?
      return redirect_to users_path, status: :see_other, alert: t("flash.user.cannot_remove_last_admin")
    end

    @user.standard!
    redirect_to users_path, status: :see_other, notice: t("flash.user.remove_admin.notice", email: @user.email)
  end

  # Confirmation page for deleting a user.
  def manage
    @other_users = User.where.not(id: @user.id).order(:name, :email)
    @recipes = Recipe.unscoped.where(user_id: @user.id).includes(:ingredients).order(:name)
  end

  def destroy
    service = Users::DeletionService.new(user: @user, current_user:,
      strategy: params[:strategy] || "delete_only", reassign_to_user_id: params[:reassign_to_user_id])

    flash = service.call ? { notice: service.success_message } : { alert: service.errors.to_sentence }
    redirect_to users_path, status: :see_other, **flash
  end

  private

  def set_user
    @user = User.find(params[:id])
  end
end
