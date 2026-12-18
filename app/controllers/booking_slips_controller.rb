# The one-page booking slip: route, itinerary, what's included and not, payment, policy, terms.
# Opened from the link in the WhatsApp/email message, so it works by its secret token alone.
class BookingSlipsController < ApplicationController
  allow_unauthenticated_access
  layout "slip"

  def show
    @ride_request = RideRequest.includes(:ride, :user, :rental_bike, :gear_items)
                               .find_by!(slip_token: params[:token].to_s)
    raise ActiveRecord::RecordNotFound unless @ride_request.confirmed? || @ride_request.cancelled?

    @ride = @ride_request.ride
    I18n.locale = @ride_request.user.locale if params[:locale].blank? && @ride_request.user.locale.in?(User::LOCALES)
    response.headers["X-Robots-Tag"] = "noindex"
  end
end
