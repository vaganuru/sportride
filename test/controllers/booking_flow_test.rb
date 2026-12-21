require "test_helper"

# Terms → confirm → pay within 24 h → booking slip; cancellations, refunds, waitlist, postpone.
class BookingFlowTest < ActionDispatch::IntegrationTest
  setup do
    @ride = rides(:leh) # ₹45,000, 4 months away, capacity 10
    @ride.update!(payment_link: "https://rzp.io/l/thump-leh", payment_upi_id: "thumpnation@okaxis",
                  itinerary: "Day 1: Manali to Jispa\nDay 2: Jispa to Sarchu", exclusions: "Fuel\nLunch",
                  inclusions: "Ride leader\nBackup mechanic")
  end

  def request_seat(user, ride = @ride)
    RideRequest.create!(user: user, ride: ride, bike_choice: "own_bike", accept_terms: "1")
  end

  test "riders must accept the cancellation policy and terms" do
    sign_in_as users(:alex)
    get ride_path(@ride)
    assert_select "#cancellation-policy table tbody tr", count: 4
    assert_match "48 hours or more before the start", response.body
    assert_match "Day 2: Jispa to Sarchu", response.body
    assert_match "Lunch", response.body

    assert_no_difference "RideRequest.count" do
      post ride_ride_requests_path(@ride), params: { ride_request: { bike_choice: "own_bike" } }
    end
    assert_response :unprocessable_entity

    post ride_ride_requests_path(@ride), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    request = users(:alex).ride_requests.last
    assert request.terms_accepted_at
    assert_equal [ 48, 24, 12, 0 ], request.policy_snapshot["tiers"].map { |t| t["hours_before"] }
  end

  test "confirmation asks for payment within 24 hours; admin marks paid and the slip is sent" do
    request = request_seat(users(:alex))
    request.confirm!
    assert_equal "due", request.payment_status
    assert_equal 4_500_000, request.amount_cents
    assert_in_delta 24.hours.from_now, request.payment_due_at, 5
    body = users(:alex).notifications.recent.first.body
    assert_match "UPI ID: thumpnation@okaxis", body
    assert_no_match "rzp.io", body, "rides in India are paid by UPI only, no payment gateway link"

    sign_in_as users(:alex)
    get ride_requests_path
    assert_select "a[href='https://rzp.io/l/thump-leh']", count: 0
    assert_select "a[href^='upi://pay?']"
    assert_select "svg[aria-label='UPI QR code']"

    delete session_path
    sign_in_as users(:organizer)
    patch mark_paid_admin_ride_ride_request_path(@ride, request), params: { reference: "UPI123" }
    request.reload
    assert_equal "paid", request.payment_status
    assert_equal "payment_received", users(:alex).notifications.recent.first.kind

    get booking_slip_path(request.slip_token)
    assert_response :success
    assert_match "Booking slip", response.body
    assert_match "Day 1: Manali to Jispa", response.body
    assert_match "UPI123", response.body
    assert_match "Fuel", response.body
  end

  test "unpaid seats are released after 24 hours and the waitlist moves up" do
    @ride.update!(capacity: 1)
    first = request_seat(users(:alex))
    first.confirm!
    second = request_seat(users(:sam))
    assert second.waitlisted?

    travel 25.hours do
      RideRequest.release_expired_holds!
    end
    assert_equal "released", first.reload.payment_status
    assert first.cancelled?
    assert second.reload.confirmed?
    assert_equal "due", second.payment_status
    assert users(:alex).notifications.exists?(kind: "hold_released")
  end

  test "rider cancels and the refund follows the policy they agreed to" do
    request = request_seat(users(:alex))
    request.confirm!
    request.mark_paid!("pay_1")

    sign_in_as users(:alex)
    get cancel_ride_request_path(request)
    assert_match "₹45,000 back (100%)", response.body

    delete ride_request_path(request)
    request.reload
    assert request.cancelled?
    assert_equal "refund_due", request.payment_status
    assert_equal 4_500_000, request.refund_cents
  end

  test "late cancellation follows the tiers" do
    request = request_seat(users(:alex))
    request.confirm!
    request.mark_paid!
    @ride.update_column(:starts_at, 30.hours.from_now) # between 24 and 48 hours → 75 %
    quote = request.reload.refund_quote
    assert_equal 75, quote[:percent]
    assert_equal 3_375_000, quote[:cents]

    @ride.update_column(:starts_at, 6.hours.from_now) # under 12 hours → nothing back
    assert_equal 0, request.reload.refund_quote[:percent]
  end

  test "organizer postpones: riders may then cancel with a full refund" do
    request = request_seat(users(:alex))
    request.confirm!
    request.mark_paid!

    sign_in_as users(:organizer)
    new_start = @ride.starts_at + 1.month
    post postpone_admin_ride_path(@ride), params: { new_starts_at: new_start.strftime("%Y-%m-%dT%H:%M"), reason: "Pass closed" }
    @ride.reload
    assert @ride.postponed_from
    assert users(:alex).notifications.exists?(kind: "ride_postponed")

    @ride.update_column(:starts_at, 6.hours.from_now) # even last-minute, a postponed ride refunds fully
    assert_equal 100, request.reload.refund_quote[:percent]
  end

  test "organizer cancels the ride: paid riders are due a full refund and told why" do
    request = request_seat(users(:alex))
    request.confirm!
    request.mark_paid!

    sign_in_as users(:organizer)
    post cancel_ride_admin_ride_path(@ride), params: { reason: "Not enough riders" }
    assert @ride.reload.cancelled?
    request.reload
    assert request.cancelled?
    assert_equal "refund_due", request.payment_status
    assert_equal 100, request.refund_percent
    assert_match "Not enough riders", users(:alex).notifications.where(kind: "ride_cancelled").last.body

    patch mark_refunded_admin_ride_ride_request_path(@ride, request), params: { reference: "RF9" }
    assert_equal "refunded", request.reload.payment_status
  end

  test "admins edit cancellation policies" do
    sign_in_as users(:organizer)
    get admin_cancellation_policies_path
    assert_response :success
    post admin_cancellation_policies_path, params: { cancellation_policy: { name: "Himalaya", tiers_text: "168 100\n72 50\n0 0", terms: "Strict" } }
    policy = CancellationPolicy.find_by!(name: "Himalaya")
    assert_equal [ 168, 72, 0 ], policy.tiers.map { |t| t["hours_before"] }

    post admin_cancellation_policies_path, params: { cancellation_policy: { name: "Broken", tiers_text: "48 100" } }
    assert_response :unprocessable_entity # needs a 0-hour line
  end

  test "free rides need no payment" do
    @ride.update!(price: 0)
    request = request_seat(users(:alex))
    request.confirm!
    assert_equal "not_required", request.payment_status
    assert request.booked?
  end
end
