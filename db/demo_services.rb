# Sample ride services for the India demo rides (demo only: every business here is invented,
# marked "(sample)", and has no real phone number).
module DemoServices
  CONTACT = "sample@example.com".freeze

  PARTNERS = [
    # Manali → Leh
    { key: :manali_rental, kind: "rental", name: "Manali Bike Rentals (sample)", city: "Manali", state: "Himachal Pradesh",
      lat: 32.2450, lng: 77.1890, price_note: "Royal Enfield Himalayan 450 from ₹1,800/day", hours: "06:00–20:00",
      description: "Himalayan-ready bikes with luggage racks, serviced before every trip. Helmet and riding jacket on request." },
    { key: :manali_mechanic, kind: "mechanic", name: "Manali Moto Works (sample)", city: "Manali", state: "Himachal Pradesh",
      lat: 32.2397, lng: 77.1887, hours: "08:00–20:00",
      description: "Royal Enfield and KTM specialists. Chains, brakes, tyres and pre-ride checks." },
    { key: :marhi_food, kind: "food", name: "Marhi Dhaba Stop (sample)", city: "Marhi", state: "Himachal Pradesh",
      lat: 32.3437, lng: 77.2190, price_note: "Meal from ₹200", hours: "06:00–18:00",
      description: "Hot parathas, Maggi and chai before the Rohtang climb. Toilets and bike parking." },
    { key: :tandi_fuel, kind: "fuel", name: "Tandi Fuel Stop (sample)", city: "Tandi", state: "Himachal Pradesh",
      lat: 32.5500, lng: 77.0360, hours: "07:00–19:00",
      description: "Last fuel for about 365 km. Fill up and carry a spare can." },
    { key: :keylong_mechanic, kind: "mechanic", name: "Keylong Bike Point (sample)", city: "Keylong", state: "Himachal Pradesh",
      lat: 32.5714, lng: 77.0330, hours: "08:00–19:00",
      description: "Puncture repair, cables, clutch plates and common spares." },
    { key: :keylong_medical, kind: "medical", name: "Keylong Health Centre (sample)", city: "Keylong", state: "Himachal Pradesh",
      lat: 32.5710, lng: 77.0310, hours: "Open 24 hours",
      description: "First aid, oxygen and altitude sickness care. Nearest medical help before Sarchu." },
    { key: :jispa_stay, kind: "stay", name: "Riverside Camp Jispa (sample)", city: "Jispa", state: "Himachal Pradesh",
      lat: 32.6413, lng: 77.1872, price_note: "From ₹2,500/night, twin share",
      description: "Riverside cottages with hot water, dinner and covered bike parking." },
    { key: :sarchu_stay, kind: "stay", name: "Sarchu Highland Tents (sample)", city: "Sarchu", state: "Himachal Pradesh",
      lat: 32.9060, lng: 77.5840, price_note: "From ₹2,200/night, twin share",
      description: "Insulated tents at 4,290 m with dinner, breakfast and oxygen cylinders on site." },
    { key: :pang_food, kind: "food", name: "Pang Tea Tent (sample)", city: "Pang", state: "Ladakh",
      lat: 33.1426, lng: 77.7700, price_note: "Meal from ₹180", hours: "07:00–17:00",
      description: "Thukpa, rice and dal and hot tea on the More Plains. Basic first aid kit." },
    { key: :leh_stay, kind: "stay", name: "Old Town Homestay, Leh (sample)", city: "Leh", state: "Ladakh",
      lat: 34.1642, lng: 77.5848, price_note: "From ₹2,000/night",
      description: "Family homestay with courtyard bike parking, home-cooked dinner and a rest day for acclimatisation." },
    { key: :leh_mechanic, kind: "mechanic", name: "Leh Enfield Garage (sample)", city: "Leh", state: "Ladakh",
      lat: 34.1600, lng: 77.5800, hours: "09:00–19:00",
      description: "Full service after the ride, tyre changes and carburettor tuning for altitude." },
    { key: :leh_medical, kind: "medical", name: "Leh Medical Centre (sample)", city: "Leh", state: "Ladakh",
      lat: 34.1550, lng: 77.5770, hours: "Open 24 hours",
      description: "Emergency care and altitude sickness treatment." },
    # Bengaluru → Coorg
    { key: :blr_rental, kind: "rental", name: "Bengaluru Ride Rentals (sample)", city: "Bengaluru", state: "Karnataka",
      lat: 12.9700, lng: 77.6000, price_note: "Classic 350 from ₹1,200/day", hours: "07:00–21:00",
      description: "Classic 350 and Hunter 350 for weekend rides, with saddle bags." },
    { key: :maddur_food, kind: "food", name: "Maddur Vada Corner (sample)", city: "Maddur", state: "Karnataka",
      lat: 12.5847, lng: 77.0457, price_note: "Breakfast from ₹120", hours: "06:00–14:00",
      description: "Maddur vada, idli and filter coffee: the classic first stop on the Mysuru road." },
    { key: :mysuru_food, kind: "food", name: "Mysuru Highway Dosa Point (sample)", city: "Mysuru", state: "Karnataka",
      lat: 12.3000, lng: 76.6500, price_note: "Meal from ₹180", hours: "07:00–22:00",
      description: "Mysore masala dosa and thali, shaded parking for 20 bikes." },
    { key: :mysuru_mechanic, kind: "mechanic", name: "Mysuru Bike Care (sample)", city: "Mysuru", state: "Karnataka",
      lat: 12.3050, lng: 76.6550, hours: "09:00–20:00",
      description: "Quick fixes, chain lube and tyre pressure checks on the way to Coorg." },
    { key: :hunsur_fuel, kind: "fuel", name: "Hunsur Fuel Stop (sample)", city: "Hunsur", state: "Karnataka",
      lat: 12.3090, lng: 76.2900, hours: "Open 24 hours",
      description: "Fuel, air and clean toilets before the ghat section." },
    { key: :kushalnagar_mechanic, kind: "mechanic", name: "Kushalnagar Moto Service (sample)", city: "Kushalnagar", state: "Karnataka",
      lat: 12.4570, lng: 75.9590, hours: "09:00–19:00",
      description: "Last workshop before Madikeri. Brakes and puncture repair." },
    { key: :madikeri_stay, kind: "stay", name: "Coffee Estate Homestay, Madikeri (sample)", city: "Madikeri", state: "Karnataka",
      lat: 12.4300, lng: 75.7400, price_note: "From ₹3,000/night, twin share",
      description: "Homestay on a working coffee estate. Coorgi dinner, bonfire and covered bike parking." },
    { key: :madikeri_medical, kind: "medical", name: "Madikeri Health Centre (sample)", city: "Madikeri", state: "Karnataka",
      lat: 12.4210, lng: 75.7390, hours: "Open 24 hours",
      description: "Emergency care and X-ray in town." },
    # Hyderabad (directory only, for riders starting there)
    { key: :hyd_rental, kind: "rental", name: "Hyderabad Bike Rentals (sample)", city: "Hyderabad", state: "Telangana",
      lat: 17.3850, lng: 78.4867, price_note: "Himalayan 450 from ₹1,600/day", hours: "08:00–21:00",
      description: "Touring bikes for rides out of Hyderabad, with top boxes on request." },
    { key: :hyd_mechanic, kind: "mechanic", name: "Hyderabad Moto Garage (sample)", city: "Hyderabad", state: "Telangana",
      lat: 17.4000, lng: 78.4800, hours: "09:00–20:00",
      description: "Pre-trip service packages and touring accessories." },
    # Insurer (stands in for a licensed insurer partner)
    { key: :insurer, kind: "insurer", name: "Sample Insurer: Group Rider Accident Cover (sample)", city: "Mumbai", state: "Maharashtra",
      price_note: "Included in the ride price",
      description: "Demo only. Stands in for a licensed insurance company. Group personal accident cover for every rider on a ThumpNation ride." }
  ].freeze

  STOPS = {
    "Manali to Leh Expedition" => [
      [ :manali_rental, 1, "Rental bikes ready at 05:30" ], [ :marhi_food, 1, "Breakfast before the Rohtang climb" ],
      [ :tandi_fuel, 1, "Fill up: last fuel for about 365 km" ], [ :jispa_stay, 1, "Night 1" ],
      [ :sarchu_stay, 2, "Night 2, high altitude: take it easy" ], [ :pang_food, 3, "Lunch on the More Plains" ],
      [ :leh_stay, 3, "Nights 3–6" ], [ :leh_mechanic, 6, "Free post-ride check" ]
    ],
    "Bengaluru to Coorg Weekend" => [
      [ :blr_rental, 1, "Rental bikes ready at 06:00" ], [ :maddur_food, 1, "Breakfast" ],
      [ :mysuru_food, 1, "Lunch" ], [ :madikeri_stay, 1, "Night 1" ]
    ]
  }.freeze

  INSURANCE = {
    "Manali to Leh Expedition" => {
      insurance_mode: "included", insurance_sum_insured_cents: 50_000_000,
      insurance_covers: "Accidental death: ₹5,00,000\nPermanent disability: up to ₹5,00,000\n" \
                        "Hospital costs after an accident: up to ₹1,00,000\nEmergency evacuation from high passes: up to ₹50,000"
    },
    "Bengaluru to Coorg Weekend" => {
      insurance_mode: "bring_own",
      insurance_covers: "Personal accident cover of at least ₹5,00,000\nMust cover riding a motorcycle (check the policy's adventure and motorcycle exclusions)\n" \
                        "Hospital costs after an accident"
    }
  }.freeze

  def self.create!
    partners = PARTNERS.to_h do |attrs|
      partner = Partner.find_or_create_by!(name: attrs[:name]) do |p|
        p.assign_attributes(attrs.except(:key).merge(region: "india", email: CONTACT, status: "approved",
                                                     demo: true, approved_at: Time.current))
      end
      [ attrs[:key], partner ]
    end

    STOPS.each do |title, stops|
      ride = Ride.find_by(title: title) or next
      stops.each do |key, day, note|
        ride.ride_stops.find_or_create_by!(partner: partners.fetch(key), day: day) { |stop| stop.note = note }
      end
    end

    INSURANCE.each do |title, attrs|
      ride = Ride.find_by(title: title) or next
      attrs = attrs.merge(insurer_id: partners.fetch(:insurer).id) if attrs[:insurance_mode] == "included"
      ride.update_columns(attrs)
    end
  end
end
