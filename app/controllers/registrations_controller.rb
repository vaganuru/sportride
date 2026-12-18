class RegistrationsController < ApplicationController
  allow_unauthenticated_access

  def new
    @user = User.new
  end

  def create
    @user = User.new(registration_params)
    @user.errors.add(:base, t("captcha.failed")) unless captcha_passed?
    if @user.errors.empty? && @user.save
      start_new_session_for @user
      redirect_to after_authentication_url,
                  notice: "Welcome to ThumpNation, #{@user.first_name}! Your membership is active."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    # Minimal data only (see charter: avoid over-collecting personal data).
    def registration_params
      params.expect(user: %i[name email_address password password_confirmation
                             experience_level bike_model consent])
    end
end
