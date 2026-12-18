class AddBookingFieldsToRideRequests < ActiveRecord::Migration[8.0]
  def change
    add_column :ride_requests, :terms_accepted_at, :datetime
    add_column :ride_requests, :policy_snapshot, :json       # the rules the rider agreed to
    add_column :ride_requests, :amount_cents, :integer        # price at confirmation
    add_column :ride_requests, :payment_status, :string, null: false, default: "none"
    # none (not asked yet) / due / paid / not_required / refund_due / refunded / released
    add_column :ride_requests, :payment_due_at, :datetime
    add_column :ride_requests, :paid_at, :datetime
    add_column :ride_requests, :payment_reference, :string
    add_column :ride_requests, :cancelled_by, :string        # rider / organizer / system
    add_column :ride_requests, :refund_percent, :integer
    add_column :ride_requests, :refund_cents, :integer
    add_column :ride_requests, :refunded_at, :datetime
    add_column :ride_requests, :slip_token, :string
    add_index :ride_requests, :payment_status
    add_index :ride_requests, :slip_token, unique: true
  end
end
