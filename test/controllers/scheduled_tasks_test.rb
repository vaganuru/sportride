require "test_helper"

class ScheduledTasksTest < ActionDispatch::IntegrationTest
  setup { ScheduledTasksController.class_variable_set(:@@last_run_at, nil) }

  test "runs the due jobs once, then skips calls that come too soon" do
    post scheduled_tasks_path
    assert_response :success
    assert_match "ok:", response.body
    post scheduled_tasks_path
    assert_match "skipped", response.body
  end

  test "rides in India are paid by UPI, never through a payment link" do
    ride = rides(:lakes)
    ride.update_columns(currency: "INR", payment_link: "https://pay.example.test/x", payment_upi_id: nil)
    assert_nil ride.payment_link
    assert_equal Ride::DEFAULT_UPI_ID, ride.payment_upi_id
    assert_match "upi://pay?", ride.upi_pay_url(150_000)
  end
end
