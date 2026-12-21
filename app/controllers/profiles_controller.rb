class ProfilesController < ApplicationController
  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    if @user.update(profile_params)
      cookies.permanent[:locale] = { value: @user.locale, same_site: :lax }
      back = safe_return_path
      if back && @user.emergency_ready?
        redirect_to back, notice: t("profiles.saved", locale: @user.locale)
      else
        redirect_to edit_profile_path(locale: @user.locale), notice: t("profiles.saved", locale: @user.locale)
      end
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    # Only paths inside this app (e.g. back to the ride you were booking).
    def safe_return_path
      path = params[:return_to].to_s
      path if path.start_with?("/") && !path.start_with?("//")
    end

    def profile_params
      params.expect(user: %i[name bike_model bike_not_listed phone phone_channel email_notifications locale
                             emergency_contact_name emergency_contact_phone emergency_contact_relation
                             blood_group allergies medical_conditions medical_consent])
    end
end
