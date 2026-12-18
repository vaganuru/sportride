module Admin
  # Ride-day list for the ride leader: who is confirmed, their bike, phone and
  # emergency contact, and a one-tap check-in.
  class CheckInsController < BaseController
    before_action :set_ride

    def index
      @ride_requests = @ride.ride_requests.confirmed.includes(:user, :rental_bike, :gear_items)
                            .joins(:user).order("users.name")
    end

    def update
      ride_request = @ride.ride_requests.confirmed.find(params[:id])
      ride_request.toggle_check_in!
      redirect_to admin_ride_check_ins_path(@ride), status: :see_other,
                  notice: "#{ride_request.user.name}: #{ride_request.checked_in? ? 'checked in' : 'check-in undone'}."
    end

    private
      def set_ride
        @ride = Ride.find(params[:ride_id])
      end
  end
end
