class Notification < ApplicationRecord
  KINDS = %w[request_received new_request confirmed waitlisted declined ride_changed ride_cancelled ride_postponed reminder review_invite group_enquiry payment_due payment_received hold_released booking_cancelled refund_sent crew_joined partner_applied crew_proposal crew_ride_ready crew_ride_again crew_team_message crew_team_reply crew_date_chosen crew_date_nudge crew_rider_changed crew_lead_handed crew_answer_reminder].freeze

  belongs_to :user

  validates :kind, inclusion: { in: KINDS }
  validates :title, presence: true

  scope :unread, -> { where(read_at: nil) }
  scope :recent, -> { order(created_at: :desc) }

  after_create_commit :deliver_outside_the_app
  after_create_commit :refresh_bell
  after_update_commit :refresh_bell, if: :saved_change_to_read_at?

  def read?
    read_at.present?
  end

  def mark_read!
    update!(read_at: Time.current) unless read?
  end

  private
    def deliver_outside_the_app
      NotificationDeliveryJob.perform_later(self)
    end

    def refresh_bell
      broadcast_replace_to [ user, :notifications ],
                           target: "notification_bell",
                           partial: "notifications/bell",
                           locals: { user: user }
    end
end
