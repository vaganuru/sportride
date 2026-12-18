module Admin
  class RemindersController < BaseController
    # POST /admin/rides/:ride_id/reminder → remind this ride's confirmed riders now (demo button)
    # POST /admin/reminders              → send every reminder that is due (next 48 hours)
    def create
      if params[:ride_id]
        ride = Ride.find(params[:ride_id])
        requests = ride.ride_requests.confirmed.includes(:user)
        requests.each(&:send_reminder!)
        redirect_to admin_ride_check_ins_path(ride), status: :see_other,
                    notice: "Reminder sent to #{helpers.pluralize(requests.size, 'confirmed rider')}."
      else
        requests = RideRequest.due_for_reminder.includes(:user, :ride).to_a
        requests.each(&:send_reminder!)
        redirect_to admin_root_path, status: :see_other,
                    notice: "#{helpers.pluralize(requests.size, 'reminder')} sent for rides in the next 48 hours."
      end
    end
  end
end
