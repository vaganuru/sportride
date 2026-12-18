class AddCheckInAndReminderToRideRequests < ActiveRecord::Migration[8.0]
  def change
    add_column :ride_requests, :checked_in_at, :datetime
    add_column :ride_requests, :reminder_sent_at, :datetime
  end
end
