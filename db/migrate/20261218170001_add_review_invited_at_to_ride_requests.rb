class AddReviewInvitedAtToRideRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :ride_requests, :review_invited_at, :datetime
  end
end
