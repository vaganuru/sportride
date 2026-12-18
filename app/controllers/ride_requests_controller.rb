class RideRequestsController < ApplicationController
  # "My rides"
  def index
    RideRequest.release_expired_holds!(Current.user.ride_requests)
    @ride_requests = Current.user.ride_requests
                            .includes(:ride, :rental_bike, :gear_items)
                            .joins(:ride)
                            .order("rides.starts_at")
    @crews = Current.user.crews.includes(:user, :crew_members).order(:preferred_date)
  end

  def create
    @ride = Ride.published.find(params[:ride_id])
    @ride_request = Current.user.ride_requests.build(ride_request_params.merge(ride: @ride))

    if @ride_request.save
      notice = if @ride_request.waitlisted?
        "This ride is full, so your request is on the waitlist."
      else
        "Request sent! It stays pending until the organizer confirms it."
      end
      redirect_to ride_requests_path, notice: notice
    else
      @my_request = nil
      @reviews = @ride.reviews.recent.includes(:user, photos_attachments: :blob)
      @can_review = false
      flash.now[:alert] = @ride_request.errors.full_messages.to_sentence
      render "rides/show", status: :unprocessable_entity
    end
  end

  # Shows what cancelling now would refund, under the policy the rider agreed to.
  def cancel
    @ride_request = Current.user.ride_requests.find(params[:id])
    return redirect_to(ride_requests_path, alert: t("bookings.cannot_cancel")) unless @ride_request.cancellable?

    @quote = @ride_request.refund_quote
  end

  def destroy
    ride_request = Current.user.ride_requests.find(params[:id])
    if ride_request.cancellable?
      quote = ride_request.cancel_by_rider!
      notice = quote[:cents].positive? ? t("bookings.cancelled_with_refund", refund: helpers.money(quote[:cents], ride_request.ride.currency)) : t("bookings.cancelled")
      redirect_to ride_requests_path, notice: notice, status: :see_other
    else
      redirect_to ride_requests_path, alert: t("bookings.cannot_cancel"), status: :see_other
    end
  end

  private
    def ride_request_params
      params.expect(ride_request: [ :bike_choice, :rental_bike_id, :notes, :accept_terms, gear_item_ids: [] ])
            .with_defaults(accept_terms: "0") # unticked box = not accepted
    end
end
