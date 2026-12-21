# Sign-up confirmation: "check your email" page, resend, and the link in the email.
class EmailVerificationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_email_verification_path, alert: t("verify.too_many") }

  def new
    @email = session[:verify_email]
  end

  def create
    email = User.normalize_value_for(:email_address, params[:email_address].to_s)
    user = User.find_by(email_address: email)
    AccountEmail.send_verification(user) if user && !user.email_verified? && !user.suspended?
    session[:verify_email] = email
    # Same answer whether or not the account exists, so the page can't be used to look up members.
    redirect_to new_email_verification_path, notice: t("verify.sent_again")
  end

  def show
    user = User.find_by_token_for(:email_verification, params[:token])
    return redirect_to(new_session_path, alert: t("verify.expired")) unless user

    user.update!(email_verified_at: Time.current)
    session.delete(:verify_email)
    resume_session
    start_new_session_for(user) unless Current.user == user
    redirect_to rides_path, notice: t("verify.done", name: user.first_name)
  end
end
