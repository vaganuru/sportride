module Admin
  class UsersController < BaseController
    before_action :set_user, only: %i[show update suspend reactivate]
    before_action :protect_self, only: %i[update suspend]

    def index
      @query = params[:q].to_s.strip
      @role = params[:role].presence_in(User.roles.keys)
      users = User.order(:name)
      users = users.search(@query) if @query.present?
      users = users.where(role: @role) if @role
      @users = users.limit(200)
    end

    def show
      @ride_requests = @user.ride_requests.includes(:ride).joins(:ride).order("rides.starts_at DESC")
    end

    # Role change only (rider <-> organizer).
    def update
      if @user.update(role: params.expect(user: [ :role ])[:role])
        redirect_to admin_user_path(@user), notice: "#{@user.name} is now #{@user.role.humanize.downcase}.", status: :see_other
      else
        redirect_to admin_user_path(@user), alert: @user.errors.full_messages.to_sentence, status: :see_other
      end
    end

    def suspend
      @user.suspend!
      redirect_to admin_user_path(@user), notice: "#{@user.name} is suspended and signed out.", status: :see_other
    end

    def reactivate
      @user.reactivate!
      redirect_to admin_user_path(@user), notice: "#{@user.name} can sign in again.", status: :see_other
    end

    private
      def set_user
        @user = User.find(params[:id])
      end

      def protect_self
        return unless @user == Current.user

        redirect_to admin_user_path(@user), alert: "You can't change your own role or suspend yourself.", status: :see_other
      end
  end
end
