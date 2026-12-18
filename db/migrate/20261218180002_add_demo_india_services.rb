require_relative "../demo_services"

# Demo only: sample stays, food stops, mechanics, rentals, fuel, medical help and an insurer
# for the India demo rides. Runs only on a database that holds the demo rides.
class AddDemoIndiaServices < ActiveRecord::Migration[8.1]
  def up
    [ Partner, RideStop, Ride ].each(&:reset_column_information)
    return unless Ride.exists?(title: "Manali to Leh Expedition")

    DemoServices.create! # sample partners are created approved, so no "new application" notices go out
  end

  def down
    Partner.where(demo: true).destroy_all
  end
end
