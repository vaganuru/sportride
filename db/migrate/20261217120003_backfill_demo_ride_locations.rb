require Rails.root.join("db/demo_rides")

# Places the existing DEMO rides on the map and adds the India demo rides.
# Only runs on a database that holds the demo seed data.
class BackfillDemoRideLocations < ActiveRecord::Migration[8.0]
  class MigrationRide < ActiveRecord::Base
    self.table_name = "rides"
  end

  def up
    MigrationRide.reset_column_information
    return unless MigrationRide.exists?(title: "Spring Lakes Loop")

    DemoRides::EUROPE.each do |title, attrs|
      MigrationRide.where(title: title, origin_lat: nil).find_each { |ride| ride.update!(attrs) }
    end

    year = MigrationRide.where(title: "Spring Lakes Loop").pick(:starts_at)&.year || (Time.current.year + 1)
    DemoRides.india_attributes(year).each do |attrs|
      MigrationRide.create!(attrs) unless MigrationRide.exists?(title: attrs[:title])
    end
  end

  def down
    # Data backfill: nothing to undo structurally.
  end
end
