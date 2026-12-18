class RideRequest < ApplicationRecord
  HOLDING_STATUSES = %w[pending confirmed].freeze
  DECISIONS = %w[confirmed waitlisted declined].freeze

  belongs_to :user
  belongs_to :ride
  belongs_to :rental_bike, class_name: "RentalItem", optional: true, inverse_of: :bike_requests
  has_many :gear_requests, dependent: :destroy
  has_many :gear_items, through: :gear_requests, source: :rental_item

  enum :status, {
    pending: "pending", confirmed: "confirmed", waitlisted: "waitlisted",
    declined: "declined", cancelled: "cancelled"
  }, default: "pending", validate: true
  enum :bike_choice, { own_bike: "own_bike", rental: "rental" }, default: "own_bike", validate: true

  validates :user_id, uniqueness: { scope: :ride_id, message: "has already requested a place on this ride" }
  validates :rental_bike, presence: { message: "must be chosen for a rental request" }, if: :rental?
  validates :notes, length: { maximum: 500 }
  validate :rental_bike_is_a_bike
  validate :gear_items_are_gear
  validate :ride_is_bookable, on: :create
  validate :stock_is_available, on: :create

  before_validation :clear_rental_bike_for_own_bike
  before_create :stamp_request

  scope :first_come_first_served, -> { order(:requested_at, :id) }
  scope :active, -> { where(status: %w[pending confirmed waitlisted]) }

  after_create_commit :broadcast_new_request_to_organizer
  after_create_commit :send_request_notices
  after_update_commit :broadcast_status_change
  after_update_commit :send_decision_notice, if: :saved_change_to_status?

  scope :due_for_reminder, -> {
    confirmed.where(reminder_sent_at: nil).joins(:ride)
             .where(rides: { status: "announced", starts_at: Time.current..48.hours.from_now })
  }

  def checked_in?
    checked_in_at.present?
  end

  def toggle_check_in!
    update!(checked_in_at: checked_in? ? nil : Time.current)
  end

  def send_reminder!
    Notifier.reminder(user, ride)
    update_column(:reminder_sent_at, Time.current)
  end

  # Organizer decision: confirmed / waitlisted / declined. Returns true/false.
  def decide!(decision)
    case decision.to_s
    when "confirmed" then confirm!
    when "waitlisted", "declined"
      update!(status: decision, decided_at: Time.current)
    else
      errors.add(:status, "is not a valid decision")
      false
    end
  end

  def confirm!
    ride.with_lock do
      blocker = confirmation_blocker
      if blocker
        errors.add(:base, blocker)
        false
      else
        update!(status: "confirmed", decided_at: Time.current)
      end
    end
  end

  def cancel!
    update!(status: "cancelled", decided_at: Time.current)
  end

  def cancellable?
    pending? || waitlisted? || confirmed?
  end

  def confirmation_blocker
    return "This request is already confirmed" if confirmed?
    return "This ride is no longer open" unless ride.announced?
    return "No seats left on this ride" if ride.confirmed_count >= ride.capacity

    short = [ rental_bike, *gear_items ].compact.find { |item| item.confirmed_full_for?(ride) }
    "#{short.label} is fully allocated for this ride" if short
  end

  private
    def send_request_notices
      Notifier.request_received(self)
      User.organizer.active.find_each { |organizer| Notifier.new_request(organizer, self) }
    end

    def send_decision_notice
      Notifier.decision(self) if status.in?(DECISIONS)
    end

    def clear_rental_bike_for_own_bike
      self.rental_bike = nil if own_bike?
    end

    def stamp_request
      self.requested_at ||= Time.current
      # Full ride: the request is accepted onto the waitlist instead.
      self.status = "waitlisted" if pending? && ride.full?
    end

    def rental_bike_is_a_bike
      errors.add(:rental_bike, "must be a motorcycle") if rental_bike && !rental_bike.bike?
    end

    def gear_items_are_gear
      errors.add(:base, "Gear requests can only include helmets, jackets or toolkits") if gear_items.any?(&:bike?)
    end

    def ride_is_bookable
      errors.add(:ride, "is not open for requests") unless ride&.bookable?
    end

    def stock_is_available
      return unless ride

      [ rental_bike, *gear_items ].compact.each do |item|
        if item.remaining_for(ride).zero?
          errors.add(:base, "#{item.label} is no longer available for this ride. Choose another option.")
        end
      end
    end

    def broadcast_new_request_to_organizer
      broadcast_prepend_to [ ride, :requests ],
                           target: "ride_requests",
                           partial: "admin/ride_requests/ride_request",
                           locals: { ride_request: self }
    end

    def broadcast_status_change
      broadcast_replace_to [ user, :ride_requests ],
                           partial: "ride_requests/ride_request",
                           locals: { ride_request: self }
      broadcast_replace_to [ ride, :requests ],
                           target: ActionView::RecordIdentifier.dom_id(self, :admin),
                           partial: "admin/ride_requests/ride_request",
                           locals: { ride_request: self }
    end
end
