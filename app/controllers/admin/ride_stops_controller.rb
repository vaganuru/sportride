module Admin
  # Add or remove a partner on a ride's day-by-day plan (from the ride editor).
  class RideStopsController < BaseController
    def create
      stop = RideStop.new(params.expect(ride_stop: %i[ride_id partner_id day note]))
      if stop.save
        redirect_to edit_admin_ride_path(stop.ride, anchor: "services"), notice: "#{stop.partner.name} added to day #{stop.day}."
      else
        redirect_to edit_admin_ride_path(stop.ride_id, anchor: "services"), alert: stop.errors.full_messages.to_sentence
      end
    end

    def destroy
      stop = RideStop.find(params[:id])
      stop.destroy!
      redirect_to edit_admin_ride_path(stop.ride, anchor: "services"), notice: "#{stop.partner.name} removed from the ride.", status: :see_other
    end
  end
end
