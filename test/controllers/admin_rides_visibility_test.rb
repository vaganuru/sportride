require "test_helper"

class AdminRidesVisibilityTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:organizer) }

  test "a new ride defaults to India and rupees, and a draft says it's hidden" do
    get new_admin_ride_path
    assert_select "select[name='ride[region]'] option[selected][value='india']"
    assert_select "select[name='ride[currency]'] option[selected][value='INR']"

    ride = rides(:lakes)
    ride.update_columns(status: "draft", starts_at: 2.weeks.from_now)
    get admin_rides_path
    assert_match "Hidden from riders", response.body

    patch announce_admin_ride_path(ride)
    assert ride.reload.announced?
    get rides_path
    assert_match ride.title, response.body
  end
end
