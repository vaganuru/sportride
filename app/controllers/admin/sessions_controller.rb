module Admin
  class SessionsController < ApplicationController
    allow_unauthenticated_access only: :create
    rate_limit to: 10, within: 3.minutes, only: :create,
               with: -> { redirect_to admin_root_path, alert: "Too many attempts. Try again later." }

    def create
      return redirect_to(admin_root_path, alert: t("captcha.failed")) unless captcha_passed?

      user = User.authenticate_by(params.permit(:email_address, :password))

      if user.nil?
        redirect_to admin_root_path, alert: "Email or password is incorrect."
      elsif user.suspended?
        redirect_to admin_root_path, alert: "This account is suspended."
      elsif !user.organizer?
        redirect_to admin_root_path, alert: "That account doesn't have admin access."
      else
        start_new_session_for user
        target = session.delete(:return_to_after_authenticating)
        target = admin_root_url unless target.to_s.start_with?(admin_root_url)
        redirect_to target, notice: "Welcome to the admin console, #{user.first_name}."
      end
    end
  end
end
