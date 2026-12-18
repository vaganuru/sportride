class ProfilesController < ApplicationController
  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    if @user.update(profile_params)
      cookies.permanent[:locale] = { value: @user.locale, same_site: :lax }
      redirect_to edit_profile_path(locale: @user.locale), notice: t("profiles.saved", locale: @user.locale)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def profile_params
      params.expect(user: %i[name preferred_bike_type phone phone_channel email_notifications locale
                             emergency_contact_name emergency_contact_phone])
    end
end
