module Admin
  class DashboardController < BaseController
    def show
      @stats = {
        riders: User.rider.count,
        organizers: User.organizer.count,
        suspended: User.where.not(suspended_at: nil).count,
        upcoming_rides: Ride.announced.upcoming.count,
        draft_rides: Ride.draft.count,
        pending: RideRequest.pending.count,
        waitlisted: RideRequest.waitlisted.count,
        confirmed: RideRequest.confirmed.joins(:ride).merge(Ride.upcoming).count
      }
      @rides_by_region = Ride.announced.upcoming.group(:region).count
      @waiting = RideRequest.pending.includes(:user, :ride).first_come_first_served.limit(8)
      @map_rides = Ride.where(status: %w[announced draft]).upcoming.to_a
      @new_members = User.order(created_at: :desc).limit(5)
    end
  end
end
