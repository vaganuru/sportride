# DEMO DATA — FICTIONAL SAMPLE RIDES. Shared by db/seeds.rb and the backfill migration.
# Places are real so the map makes sense; dates, prices, capacities and bookings are invented.
module DemoRides
  # Map data for the original Europe demo rides, keyed by title.
  EUROPE = {
    "Spring Lakes Loop" => {
      origin: "Munich", destination: "Tegernsee", region: "europe", currency: "EUR",
      origin_lat: 48.1374, origin_lng: 11.5755, destination_lat: 47.7120, destination_lng: 11.7580,
      route_points: [ [ 47.9990, 11.3410 ], [ 47.6370, 11.3670 ] ]
    },
    "Mountain Twisties Day" => {
      origin: "Innsbruck", destination: "Stelvio Pass", region: "europe", currency: "EUR",
      origin_lat: 47.2692, origin_lng: 11.4041, destination_lat: 46.5285, destination_lng: 10.4530,
      route_points: [ [ 47.1400, 10.5660 ], [ 46.8900, 10.5010 ] ]
    },
    "Summer Coast Run" => {
      origin: "Kiel", destination: "Sankt Peter-Ording", region: "europe", currency: "EUR",
      origin_lat: 54.3233, origin_lng: 10.1394, destination_lat: 54.3030, destination_lng: 8.6430,
      route_points: [ [ 54.4770, 9.0510 ] ]
    },
    "Midsummer Night Ride" => {
      origin: "Munich", destination: "Andechs", region: "europe", currency: "EUR",
      origin_lat: 48.1374, origin_lng: 11.5755, destination_lat: 47.9750, destination_lng: 11.1830,
      route_points: []
    },
    "Autumn Preview (draft)" => {
      origin: "Garmisch-Partenkirchen", destination: "Reutte", region: "europe", currency: "EUR",
      origin_lat: 47.4917, origin_lng: 11.0955, destination_lat: 47.4850, destination_lng: 10.7180,
      route_points: [ [ 47.4400, 10.9900 ] ]
    }
  }.freeze

  # New India demo rides (prices in INR, stored as paise).
  INDIA = [
    { title: "Manali to Leh Expedition", origin: "Manali", destination: "Leh",
      starts_at_month_day: [ 7, 5, 6, 0 ], season: "summer", capacity: 10, price_cents: 4_500_000,
      region: "india", currency: "INR", status: "announced",
      route_description: "Seven-day Himalayan expedition over Rohtang Pass, Baralacha La and Tanglang La. " \
                         "High altitude: acclimatisation days included. (Sample route)",
      origin_lat: 32.2432, origin_lng: 77.1892, destination_lat: 34.1526, destination_lng: 77.5771,
      route_points: [ [ 32.3722, 77.2478 ], [ 32.5719, 77.0280 ], [ 32.8800, 77.6300 ], [ 33.5070, 77.7690 ] ] },
    { title: "Bengaluru to Coorg Weekend", origin: "Bengaluru", destination: "Madikeri (Coorg)",
      starts_at_month_day: [ 3, 13, 6, 30 ], season: "spring", capacity: 12, price_cents: 650_000,
      region: "india", currency: "INR", status: "announced",
      route_description: "Two-day ride via Mysuru to the coffee hills of Coorg; homestay not included. (Sample route)",
      origin_lat: 12.9716, origin_lng: 77.5946, destination_lat: 12.4244, destination_lng: 75.7382,
      route_points: [ [ 12.2958, 76.6394 ] ] }
  ].freeze

  def self.india_attributes(year)
    INDIA.map do |ride|
      month, day, hour, minute = ride[:starts_at_month_day]
      ride.except(:starts_at_month_day).merge(starts_at: Time.zone.local(year, month, day, hour, minute))
    end
  end
end
