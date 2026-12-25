require "test_helper"

class AdminLiveRequestsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  test "organisers are subscribed to live request pop-ups and the lists refresh in place" do
    sign_in_as users(:organizer)
    get admin_rides_path
    assert_select "turbo-cable-stream-source", minimum: 2
    assert_select "#admin-toasts[data-turbo-permanent]"
    assert_select "meta[name='turbo-refresh-method'][content='morph']"
  end

  test "riders don't get the organiser stream" do
    sign_in_as users(:alex)
    get rides_path
    assert_select "#admin-toasts", 0
  end

  test "a new seat request pops up for organisers without reloading" do
    ride = rides(:leh)
    sign_in_as users(:alex)
    streams = capture_turbo_stream_broadcasts(:admin_requests) do
      post ride_ride_requests_path(ride), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    end
    assert_equal 1, streams.size
    assert_equal "append", streams.first["action"]
    assert_equal "admin-toasts", streams.first["target"]
    assert_match "New seat request", streams.first.to_html
    assert_match ride.title, streams.first.to_html
  end
end
