require "test_helper"

class ServicesTest < ActionDispatch::IntegrationTest
  setup do
    @stay = Partner.create!(kind: "stay", name: "Riverside Camp Jispa", city: "Jispa", lat: 32.64, lng: 77.19,
                            email: "camp@example.com", status: "approved", price_note: "From ₹2,500/night")
    @mechanic = Partner.create!(kind: "mechanic", name: "Keylong Bike Point", city: "Keylong", lat: 32.57, lng: 77.03,
                                email: "bike@example.com", status: "approved")
    @far = Partner.create!(kind: "mechanic", name: "Hyderabad Moto Garage", city: "Hyderabad", lat: 17.4, lng: 78.48,
                           email: "hyd@example.com", status: "approved")
    @insurer = Partner.create!(kind: "insurer", name: "Sample Insurer", city: "Mumbai", email: "ins@example.com", status: "approved")
    @ride = rides(:leh)
    @ride.ride_stops.create!(partner: @stay, day: 1, note: "Night 1")
    @ride.update!(insurance_mode: "included", insurer: @insurer, insurance_sum_insured: "500000",
                  insurance_covers: "Accidental death: ₹5,00,000")
  end

  def confirmed_on(ride, user)
    RideRequest.new(user: user, ride: ride, bike_choice: "own_bike", status: "confirmed",
                    decided_at: Time.current).tap { |r| r.save!(validate: false) }
  end

  test "the ride page shows insurance, day-by-day services and help near the route" do
    get ride_path(@ride)
    assert_response :success
    assert_match "Group accident cover included", response.body
    assert_match "Sample Insurer", response.body
    assert_match "₹5,00,000", response.body
    assert_match "Day 1", response.body
    assert_match "Riverside Camp Jispa", response.body
    assert_match "Keylong Bike Point", response.body # within 30 km of the route
    assert_no_match "Hyderabad Moto Garage", response.body
    assert_match(/data-map-services-value="[^"]*Riverside Camp Jispa/, response.body) # on the map too
  end

  test "businesses apply, organizers approve, then riders see them" do
    get partners_path(from: "Keylong", to: "Jispa")
    assert_response :success
    assert_match "Keylong Bike Point", response.body

    get new_partner_path
    assert_response :success
    post partners_path, params: { partner: { kind: "food", name: "Marhi Dhaba", city: "Marhi", phone: "", email: "" } }
    assert_response :unprocessable_entity # needs a phone or email

    post partners_path, params: { partner: { kind: "food", name: "Marhi Dhaba", city: "Marhi", state: "Himachal Pradesh",
                                             lat: 32.6, lng: 77.1, phone: "+91 98000 00000", description: "Parathas and chai" } }
    assert_redirected_to partners_path
    dhaba = Partner.find_by!(name: "Marhi Dhaba")
    assert_equal "applied", dhaba.status
    assert users(:organizer).notifications.exists?(kind: "partner_applied")
    get partners_path(kind: "food", from: "Keylong", to: "Jispa")
    assert_no_match "Marhi Dhaba", response.body

    sign_in_as users(:organizer)
    get admin_partners_path(status: "applied")
    assert_match "Marhi Dhaba", response.body
    patch approve_admin_partner_path(dhaba)
    assert dhaba.reload.approved?

    get partners_path(kind: "food", from: "Keylong", to: "Jispa")
    assert_match "Marhi Dhaba", response.body
  end

  test "organizers add services and insurance to a ride" do
    sign_in_as users(:organizer)
    get edit_admin_ride_path(@ride)
    assert_response :success
    assert_select "select[name='ride[insurance_mode]']"

    post admin_ride_stops_path, params: { ride_stop: { ride_id: @ride.id, partner_id: @mechanic.id, day: 2, note: "Service stop" } }
    assert_redirected_to edit_admin_ride_path(@ride, anchor: "services")
    stop = @ride.ride_stops.find_by!(partner: @mechanic)
    delete admin_ride_stop_path(stop)
    assert_not RideStop.exists?(stop.id)

    patch admin_ride_path(@ride), params: { ride: { insurance_mode: "bring_own", insurance_covers: "At least ₹5,00,000" } }
    assert_equal "bring_own", @ride.reload.insurance_mode
  end

  test "requesting a seat on a ride with included cover doesn't ask for insurance yet" do
    sign_in_as users(:alex)
    post ride_ride_requests_path(@ride), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    assert_redirected_to ride_requests_path
    request = RideRequest.find_by!(user: users(:alex), ride: @ride)
    assert_not request.insurance_ready?
    get ride_requests_path
    assert_select "a[href='#{edit_ride_request_insurance_path(request)}']" # asked afterwards, on My rides
  end

  test "riders name a nominee for included cover, or add their own policy" do
    request = confirmed_on(@ride, users(:alex))
    sign_in_as users(:alex)
    get ride_requests_path
    assert_select "a[href='#{edit_ride_request_insurance_path(request)}']"

    patch ride_request_insurance_path(request), params: { ride_request: { insurance_nominee_name: "" } }
    assert_response :unprocessable_entity
    patch ride_request_insurance_path(request), params: { ride_request: { insurance_nominee_name: "Priya Rider", insurance_nominee_relation: "Sister" } }
    assert_redirected_to ride_requests_path
    assert request.reload.insurance_ready?
    assert_equal "Priya Rider (Sister)", request.insurance_summary

    @ride.update!(insurance_mode: "bring_own")
    patch ride_request_insurance_path(request), params: { ride_request: { own_insurer: "Sample General", own_policy_number: "PA-123" } }
    assert_response :unprocessable_entity # must confirm the policy covers motorcycle riding
    patch ride_request_insurance_path(request), params: { ride_request: {
      own_insurer: "Sample General", own_policy_number: "PA-123", own_policy_covers_riding: "1",
      insurance_policy: Rack::Test::UploadedFile.new(Rails.root.join("public/icon-192.png"), "image/png") } }
    assert_redirected_to ride_requests_path
    assert request.reload.insurance_policy.attached?

    sign_in_as users(:organizer)
    get admin_ride_ride_requests_path(@ride)
    assert_match "PA-123", response.body
  end

  test "services page lists only what is along the rider's way" do
    get partners_path
    assert_response :success
    assert_select "input[name=from][required]"
    assert_select "input[name=to][required]"
    assert_no_match "Keylong Bike Point", response.body # nothing dumped before a route is given

    get partners_path(from: "Keylong", to: "Jispa")
    assert_match "Keylong Bike Point", response.body
    assert_match "Riverside Camp Jispa", response.body
    assert_no_match "Hyderabad Moto Garage", response.body # far from the way
    assert_match "Sample Insurer", response.body          # insurance covers the whole trip
    assert response.body.index("Keylong Bike Point") < response.body.index("Riverside Camp Jispa") # in order from the start

    get partners_path(from: "Keylong", to: "Jispa", kind: "stay")
    assert_match "Riverside Camp Jispa", response.body
    assert_no_match "Keylong Bike Point", response.body

    get partners_path(from: "Keylong", to: "Atlantis")
    assert_match "Atlantis", response.body
    assert_no_match "Riverside Camp Jispa", response.body
  end

  test "riders get town suggestions and old names still work" do
    get partners_path
    assert_select "[data-controller=city-picker][data-city-picker-url-value='/places']"
    assert_select "input[name=from][role=combobox][data-city-picker-target=input]"
    get places_search_path(q: "Kada")
    assert_equal "Kadapa", response.parsed_body.first["name"]
    assert_equal "Andhra Pradesh", response.parsed_body.first["state"]
    get places_search_path(q: "bangalore")
    assert response.parsed_body.first["exact"]

    get partners_path(from: "hyderabad", to: "Bangalore")
    assert_response :success
    assert_match "from Hyderabad to Bengaluru", response.body
  end

  test "half-typed towns are not guessed: the rider is asked to choose from the list" do
    get partners_path(from: "HY", to: "BN")
    assert_response :success
    assert_select "#from-server-check", text: "Pick your town from the list."
    assert_select "#to-server-check"
    assert_no_match "Keylong Bike Point", response.body
    assert_no_match "services within", response.body
  end
end
