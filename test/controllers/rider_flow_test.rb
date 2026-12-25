require "test_helper"

class RiderFlowTest < ActionDispatch::IntegrationTest
  test "visitor can browse rides" do
    get rides_path
    assert_response :success
    assert_match "Spring Lakes Loop", response.body
    assert_no_match "Draft Ride", response.body
  end

  test "visitor can become a member" do
    assert_difference "User.count", 1 do
      post registration_path, params: { user: {
        name: "Jo New", email_address: "jo@example.test", password: "Ride2027!go",
        password_confirmation: "Ride2027!go", experience_level: "beginner", consent: "1"
      } }
    end
    assert_redirected_to root_url
  end

  test "registration without consent is rejected" do
    assert_no_difference "User.count" do
      post registration_path, params: { user: {
        name: "Jo New", email_address: "jo@example.test", password: "Ride2027!go",
        password_confirmation: "Ride2027!go", experience_level: "beginner", consent: "0"
      } }
    end
    assert_response :unprocessable_entity
  end

  test "member requests a ride with a rental bike and helmet" do
    sign_in_as users(:alex)
    ride = rides(:lakes)

    get availability_ride_path(ride), as: :json
    assert_equal 2, response.parsed_body["seats_left"]

    assert_difference "RideRequest.count", 1 do
      post ride_ride_requests_path(ride), params: { ride_request: { accept_terms: "1",
        bike_choice: "rental", rental_bike_id: rental_items(:sport_bike).id,
        gear_item_ids: [ "", rental_items(:helmet_m).id ]
      } }
    end
    assert_redirected_to ride_requests_path

    request = users(:alex).ride_requests.last
    assert request.pending?
    assert_equal [ rental_items(:helmet_m) ], request.gear_items.to_a
  end

  test "requesting requires sign in" do
    post ride_ride_requests_path(rides(:lakes)), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    assert_redirected_to new_session_path
  end

  test "riders cannot open the organizer area" do
    sign_in_as users(:alex)
    get admin_rides_path
    assert_response :forbidden
    assert_match "Admin sign in", response.body
  end
end
