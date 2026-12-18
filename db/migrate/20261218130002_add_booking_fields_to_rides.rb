class AddBookingFieldsToRides < ActiveRecord::Migration[8.0]
  def change
    add_reference :rides, :cancellation_policy, foreign_key: true # nil = the default policy
    add_column :rides, :payment_link, :string       # Razorpay/Cashfree payment link or UPI pay link
    add_column :rides, :payment_upi_id, :string     # e.g. thumpnation@okaxis
    add_column :rides, :itinerary, :text            # one line per day/stop
    add_column :rides, :exclusions, :text           # what is NOT included, one per line
    add_column :rides, :postponed_from, :datetime   # original start, when the organizer postpones
    add_column :rides, :postponed_at, :datetime     # when it was postponed (riders booked before may leave with a full refund)
    add_column :rides, :change_reason, :text        # why it was postponed or cancelled
  end
end
