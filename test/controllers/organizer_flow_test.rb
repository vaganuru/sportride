require "test_helper"

class OrganizerFlowTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:organizer) }

  test "organizer creates a ride" do
    assert_difference "Ride.count", 1 do
      post admin_rides_path, params: { ride: {
        title: "Test Ride", origin: "A", destination: "B", starts_at: 1.month.from_now,
        season: "summer", capacity: 6, price: "39.50", status: "announced"
      } }
    end
    assert_equal 3950, Ride.last.price_cents
  end

  test "organizer confirms a request" do
    request = RideRequest.create!(user: users(:alex), ride: rides(:lakes), bike_choice: "own_bike")

    get admin_ride_ride_requests_path(rides(:lakes))
    assert_response :success
    assert_match "Alex Rider", response.body

    patch admin_ride_ride_request_path(rides(:lakes), request), params: { decision: "confirmed" }
    assert_redirected_to admin_ride_ride_requests_path(rides(:lakes))
    assert request.reload.confirmed?
  end
end
