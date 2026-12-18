module Admin
  # One printable page for the ride leader and support vehicle: every confirmed rider's phone,
  # emergency contact, blood group, allergies, conditions and insurance.
  class EmergencySheetsController < BaseController
    def show
      @ride = Ride.find(params[:ride_id])
      @ride_requests = @ride.ride_requests.confirmed.includes(:user, :rental_bike).joins(:user).order("users.name")
      @help = @ride.help_along_route.select { |partner, _| partner.kind == "medical" }
    end
  end
end
