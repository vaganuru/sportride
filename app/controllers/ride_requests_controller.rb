class RideRequestsController < ApplicationController
  # "My rides"
  def index
    @ride_requests = Current.user.ride_requests
                            .includes(:ride, :rental_bike, :gear_items)
                            .joins(:ride)
                            .order("rides.starts_at")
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

  def destroy
    ride_request = Current.user.ride_requests.find(params[:id])
    if ride_request.cancellable?
      ride_request.cancel!
      redirect_to ride_requests_path, notice: "Your request was cancelled.", status: :see_other
    else
      redirect_to ride_requests_path, alert: "This request can't be cancelled.", status: :see_other
    end
  end

  private
    def ride_request_params
      params.expect(ride_request: [ :bike_choice, :rental_bike_id, :notes, gear_item_ids: [] ])
    end
end
