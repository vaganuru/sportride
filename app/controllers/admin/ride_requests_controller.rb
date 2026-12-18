module Admin
  class RideRequestsController < BaseController
    before_action :set_ride

    def index
      RideRequest.release_expired_holds!(@ride.ride_requests)
      @ride_requests = @ride.ride_requests
                            .includes(:user, :rental_bike, :gear_items)
                            .first_come_first_served
    end

    # PATCH with decision=confirmed|waitlisted|declined
    def update
      ride_request = @ride.ride_requests.find(params[:id])
      if ride_request.decide!(params.expect(:decision))
        redirect_to admin_ride_ride_requests_path(@ride),
                    notice: "#{ride_request.user.name}: #{ride_request.status}.", status: :see_other
      else
        redirect_to admin_ride_ride_requests_path(@ride),
                    alert: ride_request.errors.full_messages.to_sentence, status: :see_other
      end
    end

    # Payment received outside the app (payment link, UPI, bank). Sends the booking slip.
    def mark_paid
      ride_request = @ride.ride_requests.find(params[:id])
      if ride_request.mark_paid!(params[:reference])
        redirect_to admin_ride_ride_requests_path(@ride), status: :see_other,
                    notice: "#{ride_request.user.name}: payment recorded, booking slip sent."
      else
        redirect_to admin_ride_ride_requests_path(@ride), status: :see_other, alert: "This booking isn't waiting for a payment."
      end
    end

    def mark_refunded
      ride_request = @ride.ride_requests.find(params[:id])
      if ride_request.mark_refunded!(params[:reference])
        redirect_to admin_ride_ride_requests_path(@ride), status: :see_other, notice: "#{ride_request.user.name}: refund recorded."
      else
        redirect_to admin_ride_ride_requests_path(@ride), status: :see_other, alert: "No refund is due on this booking."
      end
    end

    private
      def set_ride
        @ride = Ride.find(params[:ride_id])
      end
  end
end
