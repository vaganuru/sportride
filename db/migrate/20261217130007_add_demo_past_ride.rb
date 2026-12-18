require_relative "../demo_rides"

# Demo only: a finished ride with reviews, so the reviews feature has something to show.
# Runs only on a database that holds the demo data.
class AddDemoPastRide < ActiveRecord::Migration[8.0]
  def up
    [ User, Ride, RideRequest, Review ].each(&:reset_column_information)
    return unless User.exists?(email_address: "alex@sportride.test")
    return if Ride.exists?(title: DemoRides::PAST_RIDE_TITLE)

    DemoRides.create_past_ride!
  end

  def down
    Ride.where(title: DemoRides::PAST_RIDE_TITLE).destroy_all
  end
end
