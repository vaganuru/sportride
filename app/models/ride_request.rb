class RideRequest < ApplicationRecord
  HOLDING_STATUSES = %w[pending confirmed].freeze
  DECISIONS = %w[confirmed waitlisted declined].freeze
  PAYMENT_STATUSES = %w[none due paid not_required refund_due refunded released].freeze
  PAYMENT_HOLD = 24.hours # confirmed but unpaid seats go to the waitlist after this

  # The rider ticks "I agree to the cancellation policy and terms" (booking widget).
  attribute :accept_terms
  validates :accept_terms, acceptance: { accept: [ "1", true, "true" ], message: "must be accepted: please agree to the cancellation policy and terms" }, on: :create
  validates :payment_status, inclusion: { in: PAYMENT_STATUSES }, if: -> { has_attribute?(:payment_status) }
  before_create { self.slip_token ||= self.class.generate_unique_secure_token if has_attribute?(:slip_token) }

  belongs_to :user
  belongs_to :ride
  belongs_to :rental_bike, class_name: "RentalItem", optional: true, inverse_of: :bike_requests
  has_many :gear_requests, dependent: :destroy
  has_many :gear_items, through: :gear_requests, source: :rental_item
  has_one_attached :insurance_policy

  POLICY_TYPES = %w[application/pdf image/jpeg image/png image/webp].freeze
  MAX_POLICY_BYTES = 5.megabytes
  # Set when the rider fills in the insurance step on My rides.
  attribute :insurance_step, :boolean, default: false
  attribute :own_policy_covers_riding, :boolean, default: false
  # Only checked on the insurance step (My rides), never when requesting a seat.
  validates :insurance_nominee_name, :insurance_nominee_relation, presence: true,
            if: -> { insurance_step? && ride.insurance_included? }
  validates :own_insurer, :own_policy_number, presence: true, if: -> { insurance_step? && !ride.insurance_included? }
  validates :own_policy_covers_riding, acceptance: { accept: true }, if: -> { insurance_step? && !ride.insurance_included? }
  validates :insurance_nominee_name, :own_insurer, length: { maximum: 80 }
  validates :insurance_nominee_relation, :own_policy_number, length: { maximum: 60 }
  validate :insurance_policy_is_a_document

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
  validate :crew_only_for_private_rides, on: :create
  validate :rider_has_emergency_details, on: :create
  validate :stock_is_available, on: :create

  before_validation :clear_rental_bike_for_own_bike
  before_create :stamp_request

  scope :first_come_first_served, -> { order(:requested_at, :id) }
  scope :active, -> { where(status: %w[pending confirmed waitlisted]) }

  after_create_commit :broadcast_new_request_to_organizer
  after_create_commit :announce_to_admins
  after_update_commit :refresh_admin_lists
  after_create_commit :send_request_notices
  after_update_commit :broadcast_status_change
  after_update_commit :send_decision_notice, if: :saved_change_to_status?

  scope :due_for_reminder, -> {
    confirmed.where(reminder_sent_at: nil).joins(:ride)
             .where(rides: { status: "announced", starts_at: Time.current..48.hours.from_now })
  }

  # Confirmed riders on rides that started in the last month and haven't been asked yet.
  scope :due_for_review_invite, -> {
    confirmed.where(review_invited_at: nil).joins(:ride)
             .where(rides: { status: "announced", starts_at: 30.days.ago..Time.current })
  }

  # After the ride: ask for photos and a few words (once, and only if they haven't shared yet).
  def send_review_invite!
    return false unless ride.finished?

    Notifier.review_invite(user, ride) unless Review.exists?(user_id: user_id, ride_id: ride_id)
    update_column(:review_invited_at, Time.current)
    true
  end

  def can_share_story?
    confirmed? && ride.starts_at&.past? && !ride.cancelled? &&
      !Review.exists?(user_id: user_id, ride_id: ride_id)
  end

  # Insurance: riders on a ride with included group cover name a nominee; on other rides they
  # add their own policy (insurer, number, and optionally a copy) before ride day.
  def insurance_needed?
    has_attribute?(:insurance_confirmed_at) && status.in?(%w[pending confirmed]) && ride.starts_at&.future?
  end

  def insurance_ready?
    insurance_confirmed_at.present?
  end

  def save_insurance(attrs)
    assign_attributes(attrs.merge(insurance_step: true))
    self.insurance_confirmed_at = Time.current
    save
  end

  def insurance_summary
    return unless insurance_ready?

    if ride.insurance_included?
      "#{insurance_nominee_name} (#{insurance_nominee_relation})"
    else
      [ own_insurer, own_policy_number ].compact.join(" · ")
    end
  end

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
        update!(status: "confirmed", decided_at: Time.current, **payment_request_attributes)
      end
    end
  end

  # Confirmation asks for payment: the seat is held for PAYMENT_HOLD.
  def payment_request_attributes
    amount = ride.price_cents.to_i
    if amount.zero?
      { amount_cents: 0, payment_status: "not_required", payment_due_at: nil }
    else
      { amount_cents: amount, payment_status: "due", payment_due_at: PAYMENT_HOLD.from_now }
    end
  end

  def booked?
    confirmed? && payment_status.in?(%w[paid not_required])
  end

  def payment_overdue?
    confirmed? && payment_status == "due" && payment_due_at&.past?
  end

  # Admin: payment received (bank/UPI/payment link). Sends the booking slip.
  def mark_paid!(reference = nil)
    return false unless confirmed? && payment_status == "due"

    update_column(:slip_token, self.class.generate_unique_secure_token) if slip_token.blank?
    update!(payment_status: "paid", paid_at: Time.current, payment_reference: reference.to_s.strip.first(80).presence)
    Notifier.payment_received(self)
    true
  end

  def mark_refunded!(reference = nil)
    return false unless payment_status == "refund_due"

    update!(payment_status: "refunded", refunded_at: Time.current,
            payment_reference: [ payment_reference, reference.to_s.strip.first(80).presence ].compact.join(" / ").presence)
    Notifier.refund_sent(self)
    true
  end

  # What cancelling now would give back, from the policy the rider agreed to.
  # Returns { percent:, cents:, hours: } — cents 0 when nothing was paid.
  def refund_quote(at: Time.current)
    hours = ((ride.starts_at - at) / 3600.0).floor
    percent =
      if hours.positive? && ride_postponed_after_booking?
        100 # the organizer moved the ride: riders may leave with a full refund
      else
        CancellationPolicy.refund_percent_for(policy_tiers, hours)
      end
    paid = payment_status == "paid" ? amount_cents.to_i : 0
    { percent: percent, cents: (paid * percent / 100.0).round, hours: hours }
  end

  def policy_tiers
    policy_snapshot.is_a?(Hash) ? policy_snapshot["tiers"] : ride.policy.sorted_tiers
  end

  def policy_terms
    policy_snapshot.is_a?(Hash) ? policy_snapshot["terms"] : ride.policy.terms
  end

  # Rider cancels: refund per policy if paid; the seat goes to the waitlist.
  def cancel_by_rider!
    quote = refund_quote
    was_confirmed = confirmed?
    attrs = { status: "cancelled", decided_at: Time.current, cancelled_by: "rider" }
    if payment_status == "paid"
      attrs.merge!(payment_status: quote[:cents].positive? ? "refund_due" : "paid",
                   refund_percent: quote[:percent], refund_cents: quote[:cents])
    elsif payment_status == "due"
      attrs[:payment_status] = "none"
    end
    update!(attrs)
    Notifier.booking_cancelled(self)
    ride.promote_waitlist! if was_confirmed
    quote
  end

  # Organizer cancelled the whole ride: everyone who paid gets everything back.
  def cancel_by_organizer!
    attrs = { status: "cancelled", decided_at: Time.current, cancelled_by: "organizer" }
    if payment_status == "paid"
      attrs.merge!(payment_status: "refund_due", refund_percent: 100, refund_cents: amount_cents.to_i)
    elsif payment_status == "due"
      attrs[:payment_status] = "none"
    end
    update!(attrs)
  end

  # Confirmed but not paid in time: release the seat to the waitlist.
  def release_unpaid!
    return false unless payment_overdue?

    update!(status: "cancelled", decided_at: Time.current, cancelled_by: "system", payment_status: "released")
    Notifier.hold_released(self)
    ride.promote_waitlist!
    true
  end

  # Cheap to call on busy pages; also run every 10 minutes by ScheduledTasksController.
  # Returns how many seats were released.
  def self.release_expired_holds!(scope = all)
    released = 0
    scope.where(status: "confirmed", payment_status: "due").where(payment_due_at: ...Time.current)
         .includes(:ride, :user).find_each { |request| released += 1 if request.release_unpaid! }
    released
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
      return unless status.in?(DECISIONS)

      confirmed? && payment_status == "due" ? Notifier.payment_due(self) : Notifier.decision(self)
    end

    def ride_postponed_after_booking?
      ride.postponed_at.present? && requested_at.present? && requested_at < ride.postponed_at
    end

    def rider_has_emergency_details
      errors.add(:base, :emergency_details_missing) if user && !user.emergency_ready?
    end

    def crew_only_for_private_rides
      return unless ride&.private_crew_ride?
      return if ride.group_enquiry.member_for(user)

      errors.add(:base, :crew_only)
    end

    def insurance_policy_is_a_document
      return unless insurance_policy.attached?

      errors.add(:insurance_policy, :wrong_type) unless insurance_policy.content_type.in?(POLICY_TYPES)
      errors.add(:insurance_policy, :too_big) if insurance_policy.byte_size.to_i > MAX_POLICY_BYTES
    end

    def clear_rental_bike_for_own_bike
      self.rental_bike = nil if own_bike?
    end

    def stamp_request
      self.requested_at ||= Time.current
      if has_attribute?(:policy_snapshot) # (absent while older data migrations run)
        self.terms_accepted_at ||= Time.current if accept_terms.to_s.in?(%w[1 true])
        self.policy_snapshot ||= ride.policy.snapshot
      end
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

    # Organisers see a pop-up on any admin page, and the dashboard and rides list update in place.
    def announce_to_admins
      broadcast_append_to :admin_requests, target: "admin-toasts",
                          partial: "admin/ride_requests/toast", locals: { ride_request: self }
      refresh_admin_lists
    end

    def refresh_admin_lists
      broadcast_refresh_to :admin_request_lists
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
