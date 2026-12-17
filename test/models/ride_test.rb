require "test_helper"

class RideTest < ActiveSupport::TestCase
  test "route line runs start, waypoints, finish" do
    ride = rides(:lakes)
    assert_equal [ [ 48.1374, 11.5755 ], [ 47.999, 11.341 ], [ 47.712, 11.758 ] ], ride.route_line
    assert_operator ride.route_km, :>, 50
    assert_operator ride.route_km, :<, 120
  end

  test "distance from a point to the start" do
    munich_centre = [ 48.14, 11.58 ]
    assert_equal 0, rides(:lakes).distance_km_from(*munich_centre)
    assert_operator rides(:leh).distance_km_from(*munich_centre), :>, 5000
  end

  test "rides without a start point are not on the map" do
    ride = rides(:draft)
    assert_not ride.mapped?
    assert_nil ride.distance_km_from(48.1, 11.6)
    assert_nil ride.route_km
  end

  test "route points must be coordinates" do
    ride = rides(:lakes)
    ride.route_points_json = "[[47.5, 11.2]]"
    assert ride.valid?

    ride.route_points_json = "[[95, 11.2]]"
    assert_not ride.valid?

    ride.route_points_json = "not json"
    assert_not ride.valid?
  end

  test "currency must be EUR or INR" do
    ride = rides(:leh)
    assert ride.india?
    ride.currency = "USD"
    assert_not ride.valid?
  end
end
