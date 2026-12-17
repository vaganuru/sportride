require "test_helper"

class RideRequestTest < ActiveSupport::TestCase
  setup do
    @ride = rides(:lakes)        # capacity 2
    @bike = rental_items(:sport_bike) # quantity 1
    @helmet = rental_items(:helmet_m) # quantity 1
  end

  test "new requests are pending and stamped for first come first served" do
    request = RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "own_bike")
    assert request.pending?
    assert_not_nil request.requested_at
  end

  test "rental requests need a bike" do
    request = RideRequest.new(user: users(:alex), ride: @ride, bike_choice: "rental")
    assert_not request.valid?
    assert request.errors[:rental_bike].any?
  end

  test "cannot request a draft ride" do
    request = RideRequest.new(user: users(:alex), ride: rides(:draft), bike_choice: "own_bike")
    assert_not request.valid?
  end

  test "one request per rider per ride" do
    RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "own_bike")
    duplicate = RideRequest.new(user: users(:alex), ride: @ride, bike_choice: "own_bike")
    assert_not duplicate.valid?
  end

  test "pending requests hold limited stock first come first served" do
    RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "rental", rental_bike: @bike)
    assert_equal 0, @bike.remaining_for(@ride)

    late = RideRequest.new(user: users(:sam), ride: @ride, bike_choice: "rental", rental_bike: @bike)
    assert_not late.valid?
    assert_match "no longer available", late.errors.full_messages.to_sentence
  end

  test "gear is reserved per ride" do
    RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "own_bike", gear_items: [ @helmet ])
    assert_equal 0, @helmet.remaining_for(@ride)
  end

  test "confirming is blocked when seats are gone" do
    @ride.update!(capacity: 1)
    first = RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "own_bike")
    assert first.confirm!

    second = RideRequest.create!(user: users(:sam), ride: @ride, bike_choice: "own_bike")
    assert second.waitlisted?, "a request on a full ride goes to the waitlist"
    assert_not second.confirm!
    assert_includes second.errors.full_messages, "No seats left on this ride"
  end

  test "cancelling frees stock" do
    request = RideRequest.create!(user: users(:alex), ride: @ride, bike_choice: "rental", rental_bike: @bike)
    request.cancel!
    assert_equal 1, @bike.remaining_for(@ride)
  end
end
