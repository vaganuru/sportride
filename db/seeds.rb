require_relative "demo_services"
# DEMONSTRATION DATA — FICTIONAL SAMPLE DATA ONLY.
# Every rider, ride, route, price and inventory number below is invented.
# No real booking, rental stock or insurance arrangement is represented.
require_relative "demo_rides"

puts "Seeding ThumpNation DEMO DATA..."

Notification.suppressing_turbo_broadcasts do
RideRequest.suppressing_turbo_broadcasts do
  ActiveRecord::Base.transaction do
    Notification.delete_all
    Review.destroy_all
    GearRequest.delete_all
    RideRequest.delete_all
    Session.delete_all
    User.delete_all
    Ride.delete_all
    RentalItem.delete_all

    # Sample accounts. The code is public, so on the live site their password comes from DEMO_PASSWORD
    # (set on Render), never from this file.
    password = Rails.env.production? ? ENV.fetch("DEMO_PASSWORD") { SecureRandom.base58(24) } : "demo-password"

    organizer = User.create!(
      name: "Demo Organizer", email_address: "organizer@sportride.test", password: password,
      role: "organizer", experience_level: "advanced", preferred_bike_type: "Sport-touring", consent: true
    )

    riders = [
      [ "Alex Sample", "alex@sportride.test", "intermediate", "Sport" ],
      [ "Sam Example", "sam@sportride.test", "advanced", "Sport" ],
      [ "Robin Testrider", "robin@sportride.test", "beginner", "Naked" ]
    ].map do |name, email, level, bike|
      User.create!(name: name, email_address: email, password: password,
                   experience_level: level, preferred_bike_type: bike, consent: true,
                   blood_group: "O+", medical_consent: true, emergency_contact_name: "Sample Contact",
                   emergency_contact_relation: "Sibling", emergency_contact_phone: "+919800000000")
    end

    bikes = [
      RentalItem.create!(kind: "bike", name: "Sport 600 (DEMO)", quantity: 2),
      RentalItem.create!(kind: "bike", name: "Sport 1000 (DEMO)", quantity: 1)
    ]
    helmet_m = RentalItem.create!(kind: "helmet", name: "Full-face helmet", size: "M", quantity: 3)
    RentalItem.create!(kind: "helmet", name: "Full-face helmet", size: "L", quantity: 2)
    jacket_m = RentalItem.create!(kind: "jacket", name: "Rain jacket", size: "M", quantity: 2)
    RentalItem.create!(kind: "jacket", name: "Rain jacket", size: "L", quantity: 1)
    toolkit = RentalItem.create!(kind: "toolkit", name: "Roadside toolkit", quantity: 2)

    year = Time.current.year + 1
    rides = [
      { title: "Spring Lakes Loop", origin: "Northgate Depot", destination: "Lakeview Pass",
        starts_at: Time.zone.local(year, 4, 18, 8, 30), season: "spring", capacity: 8, price: 45,
        route_description: "Half-day loop on quiet lakeside roads with two regroup points. (Sample route)" },
      { title: "Mountain Twisties Day", origin: "Eastfield Square", destination: "Highcrest Summit",
        starts_at: Time.zone.local(year, 5, 23, 7, 45), season: "spring", capacity: 6, price: 65,
        route_description: "Full-day mountain ride for confident riders. (Sample route)" },
      { title: "Summer Coast Run", origin: "Harbor Lot", destination: "Sunset Point",
        starts_at: Time.zone.local(year, 7, 11, 9, 0), season: "summer", capacity: 10, price: 55,
        route_description: "Relaxed coastal pace with a long lunch stop. (Sample route)" },
      { title: "Midsummer Night Ride", origin: "Northgate Depot", destination: "Old Mill Viewpoint",
        starts_at: Time.zone.local(year, 6, 20, 19, 0), season: "summer", capacity: 2, price: 30,
        route_description: "Short evening ride. Tiny group to demo the waitlist. (Sample route)" }
    ].map { |attrs| Ride.create!(attrs.merge(status: "announced").merge(DemoRides::EUROPE.fetch(attrs[:title], {}))) }

    Ride.create!(title: "Autumn Preview (draft)", origin: "Harbor Lot", destination: "Pine Ridge",
                 starts_at: Time.zone.local(year, 9, 12, 9, 0), season: "summer", capacity: 8, price: 50,
                 status: "draft", route_description: "Not yet announced. (Sample route)",
                 **DemoRides::EUROPE.fetch("Autumn Preview (draft)"))

    DemoRides.india_attributes(year).each { |attrs| Ride.create!(attrs) }
    DemoServices.create!

    # Sample requests to show every status in the demo.
    alex, sam, robin = riders
    RideRequest.create!(user: alex, ride: rides[0], bike_choice: "own_bike", gear_items: [ toolkit ])
      .confirm!
    RideRequest.create!(user: sam, ride: rides[0], bike_choice: "rental", rental_bike: bikes[0],
                        gear_items: [ helmet_m, jacket_m ], notes: "Sample note: first group ride.")
    RideRequest.create!(user: robin, ride: rides[1], bike_choice: "rental", rental_bike: bikes[1])
    RideRequest.create!(user: alex, ride: rides[3], bike_choice: "own_bike").confirm!
    RideRequest.create!(user: sam, ride: rides[3], bike_choice: "own_bike").confirm!
    RideRequest.create!(user: robin, ride: rides[3], bike_choice: "own_bike") # ride full -> waitlisted

    DemoRides.create_past_ride!
    Notification.delete_all # demo starts with a clean inbox

    shown = Rails.env.production? ? "(DEMO_PASSWORD)" : password
    puts "  organizer: #{organizer.email_address} / #{shown}"
    puts "  riders:    #{riders.map(&:email_address).join(', ')} / #{shown}"
  end
end
end

puts "Done."
