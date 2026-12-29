# Removes the sample (demo) data from the live site before the pilot with real riders.
# Only exact sample items are matched, so real rides, partners and riders are never touched:
#   * the 8 sample rides, by their exact titles (with their seat requests, reviews and stops)
#   * sample partners and insurers (marked demo: true)
#   * the sample organizer and riders (…@sportride.test), with their bookings and notifications
#   * the sample rental gear created by the setup script, if nobody real has requested it
# Runs on the live site only; local development keeps its sample data.
class RemoveSampleData < ActiveRecord::Migration[8.0]
  SAMPLE_RIDES = [
    "Spring Lakes Loop", "Mountain Twisties Day", "Summer Coast Run", "Midsummer Night Ride",
    "Autumn Preview (draft)", "Bavarian Alps Weekend", "Manali to Leh Expedition", "Bengaluru to Coorg Weekend"
  ].freeze

  SAMPLE_GEAR = [
    [ "bike", "Sport 600 (DEMO)", nil ], [ "bike", "Sport 1000 (DEMO)", nil ],
    [ "helmet", "Full-face helmet", "M" ], [ "helmet", "Full-face helmet", "L" ],
    [ "jacket", "Rain jacket", "M" ], [ "jacket", "Rain jacket", "L" ], [ "toolkit", "Roadside toolkit", nil ]
  ].freeze

  def up
    return unless Rails.env.production?

    rides = Ride.where(title: SAMPLE_RIDES)
    say "Sample rides: #{rides.count}"
    rides.find_each(&:destroy!)

    partners = Partner.where(demo: true)
    say "Sample partners and insurers: #{partners.count}"
    partners.find_each(&:destroy!)

    users = User.where("email_address LIKE ?", "%@sportride.test")
    say "Sample accounts: #{users.count}"
    users.find_each(&:destroy!)

    SAMPLE_GEAR.each do |kind, name, size|
      RentalItem.where(kind: kind, name: name, size: size).find_each do |item|
        item.destroy || say("Kept #{name} #{size}: a real rider has requested it")
      end
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Sample data can be recreated locally with bin/rails db:seed"
  end
end
