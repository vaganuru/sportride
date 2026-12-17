require "test_helper"

class MapsAndAdminTest < ActionDispatch::IntegrationTest
  test "rides list renders the map data and filters by region" do
    get rides_path
    assert_response :success
    assert_select "[data-controller='map'][data-map-rides-value]"

    get rides_path(region: "india")
    assert_match "Manali to Leh", response.body
    assert_no_match "Spring Lakes Loop", response.body
  end

  test "rides near me sorts by distance to the start" do
    get rides_path(lat: 32.2, lng: 77.2) # near Manali
    assert_response :success
    assert_operator response.body.index("Manali to Leh"), :<, response.body.index("Spring Lakes Loop")
    assert_match "km from you", response.body
  end

  test "ride page shows the route map" do
    get ride_path(rides(:lakes))
    assert_select "[data-controller='map'][data-map-detail-value='true']"
  end

  test "organizer saves a ride with map points" do
    sign_in_as users(:organizer)
    post admin_rides_path, params: { ride: {
      title: "Spiti Loop", origin: "Shimla", destination: "Kaza", starts_at: 2.months.from_now,
      season: "summer", capacity: 8, price: "12000", currency: "INR", region: "india", status: "draft",
      origin_lat: "31.1048", origin_lng: "77.1734", destination_lat: "32.2276", destination_lng: "78.0711",
      route_points_json: "[[31.5, 77.8]]"
    } }
    ride = Ride.find_by!(title: "Spiti Loop")
    assert ride.india?
    assert_equal 1_200_000, ride.price_cents
    assert_equal 3, ride.route_line.size
  end

  test "admin dashboard and users pages load for organizers only" do
    sign_in_as users(:organizer)
    get admin_root_path
    assert_response :success
    assert_match "Waiting for a decision", response.body
    get admin_users_path(q: "alex")
    assert_match "Alex Rider", response.body
    assert_no_match "Sam Rider", response.body

    delete session_path
    sign_in_as users(:alex)
    get admin_users_path
    assert_response :forbidden
  end

  test "admin sign-in lives at /admin" do
    get admin_root_path
    assert_response :success
    assert_match "Admin sign in", response.body

    post admin_session_path, params: { email_address: users(:alex).email_address, password: "password123" }
    assert_redirected_to admin_root_path
    follow_redirect!
    assert_match "Admin sign in", response.body

    post admin_session_path, params: { email_address: users(:organizer).email_address, password: "password123" }
    assert_redirected_to admin_root_url
    follow_redirect!
    assert_match "Waiting for a decision", response.body
  end

  test "suspended riders are signed out and cannot sign in" do
    sign_in_as users(:organizer)
    patch suspend_admin_user_path(users(:alex))
    assert users(:alex).reload.suspended?

    delete session_path
    sign_in_as users(:alex)
    assert_redirected_to new_session_path
    follow_redirect!
    assert_match "suspended", response.body

    sign_in_as users(:organizer)
    patch reactivate_admin_user_path(users(:alex))
    assert_not users(:alex).reload.suspended?
  end

  test "admins cannot suspend or demote themselves" do
    sign_in_as users(:organizer)
    patch suspend_admin_user_path(users(:organizer))
    assert_not users(:organizer).reload.suspended?

    patch admin_user_path(users(:organizer)), params: { user: { role: "rider" } }
    assert users(:organizer).reload.organizer?
  end

  test "organizer changes a rider's role" do
    sign_in_as users(:organizer)
    patch admin_user_path(users(:sam)), params: { user: { role: "organizer" } }
    assert users(:sam).reload.organizer?
  end
end
