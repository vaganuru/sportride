class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_session_url, alert: "Too many attempts. Try again later." }

  def new
  end

  def create
    return redirect_to(new_session_path, alert: t("captcha.failed")) unless captcha_passed?

    user = User.authenticate_by(params.permit(:email_address, :password))
    if user&.suspended?
      redirect_to new_session_path, alert: "This account is suspended. Please contact the ThumpNation team."
    elsif user&.needs_email_verification?
      session[:verify_email] = user.email_address
      redirect_to new_email_verification_path, alert: t("verify.not_verified")
    elsif user
      start_new_session_for user
      redirect_to after_authentication_url, notice: "Welcome back, #{user.first_name}!"
    else
      redirect_to new_session_path, alert: "Email or password is incorrect."
    end
  end

  def destroy
    terminate_session
    redirect_to root_path, notice: "You've signed out.", status: :see_other
  end
end
