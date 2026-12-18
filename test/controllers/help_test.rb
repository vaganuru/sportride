require "test_helper"

class HelpTest < ActionDispatch::IntegrationTest
  test "the FAQ answers common questions in every language" do
    get help_path
    assert_response :success
    assert_match "When and how do I pay?", response.body
    assert_match "Membership is free, for lifetime", response.body
    get help_path(locale: "te")
    assert_response :success
    assert_match "తరచూ అడిగే ప్రశ్నలు", response.body
  end

  test "WhatsApp help opens a chat about the ride and booking when a support number is set" do
    get ride_path(rides(:leh))
    assert_select "a[href^='https://wa.me/']", count: 0 # hidden until SUPPORT_WHATSAPP is set
    assert_select "a[href='#{help_path}']"

    ENV["SUPPORT_WHATSAPP"] = "+91 98765 43210"
    sign_in_as users(:alex)
    post ride_ride_requests_path(rides(:leh)), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    request = RideRequest.find_by!(user: users(:alex), ride: rides(:leh))
    number = "%23#{request.id.to_s.rjust(6, '0')}"

    get ride_path(rides(:leh))
    assert_select "a[href^='https://wa.me/919876543210?text='][href*='Manali'][href*='#{number}']"
    get ride_requests_path
    assert_select "a[href^='https://wa.me/919876543210'][href*='#{number}']"
  ensure
    ENV.delete("SUPPORT_WHATSAPP")
  end
end
