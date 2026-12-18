require "test_helper"

class RideDayTest < ActionDispatch::IntegrationTest
  setup do
    @request_alex = RideRequest.create!(user: users(:alex), ride: rides(:leh), bike_choice: "own_bike")
    @request_alex.confirm!
    users(:alex).update!(emergency_contact_name: "Priya", emergency_contact_phone: "+919812345678")
  end

  test "organizers check riders in on ride day and see emergency contacts" do
    sign_in_as users(:organizer)
    get admin_ride_check_ins_path(rides(:leh))
    assert_response :success
    assert_match "Alex Rider", response.body
    assert_match "+919812345678", response.body

    patch admin_ride_check_in_path(rides(:leh), @request_alex)
    assert @request_alex.reload.checked_in?
    patch admin_ride_check_in_path(rides(:leh), @request_alex)
    assert_not @request_alex.reload.checked_in?
  end

  test "riders cannot open the ride-day list" do
    sign_in_as users(:alex)
    get admin_ride_check_ins_path(rides(:leh))
    assert_response :forbidden
  end

  test "organizer can send a reminder now" do
    sign_in_as users(:organizer)
    post admin_ride_reminder_path(rides(:leh))
    assert users(:alex).notifications.exists?(kind: "reminder")
    assert @request_alex.reload.reminder_sent_at
  end

  test "due reminders go out once for rides in the next 48 hours" do
    rides(:leh).update_column(:starts_at, 1.day.from_now)
    assert_includes RideRequest.due_for_reminder, @request_alex

    sign_in_as users(:organizer)
    post admin_reminders_path
    assert_equal 1, users(:alex).notifications.where(kind: "reminder").count
    assert_empty RideRequest.due_for_reminder
  end
end
