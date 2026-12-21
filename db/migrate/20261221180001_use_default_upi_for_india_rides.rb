# Rides in India are paid by UPI to the default UPI ID (Ride::DEFAULT_UPI_ID), with no payment gateway.
class UseDefaultUpiForIndiaRides < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE rides SET payment_upi_id = NULL, payment_link = NULL WHERE currency = 'INR'"
  end

  def down; end
end
