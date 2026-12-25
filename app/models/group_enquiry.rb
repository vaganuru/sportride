class GroupEnquiry < ApplicationRecord
  include CrewDatePoll
  STATUSES = %w[new contacted closed].freeze
  RIDING_STYLES = %w[relaxed mixed offroad].freeze
  STAYS = %w[camp homestay hotel mixed].freeze
  BUDGET_BANDS = %w[low mid high top].freeze
  # Per-rider budget bands, in the region's currency (upper limits of low/mid/high).
  BUDGET_LIMITS = { "india" => [ "₹15,000", "₹30,000", "₹60,000" ], "europe" => [ "€600", "€1,200", "€2,500" ] }.freeze
  MAX_DAYS = 15
  MAX_CREW = 60

  belongs_to :user, optional: true # the crew lead; older requests were sent without an account
  has_many :crew_members, dependent: :destroy
  has_many :crew_users, through: :crew_members, source: :user
  has_many :crew_date_options, -> { in_order }, dependent: :destroy, inverse_of: :group_enquiry
  has_many :crew_messages, -> { in_order }, dependent: :destroy, inverse_of: :group_enquiry
  has_one :ride, dependent: :nullify # the private ride created when the lead accepts a proposal
  belongs_to :ride_again_of, class_name: "GroupEnquiry", optional: true

  # Organizer proposal (Admin → Group enquiries). Checked when the organizer sends it.
  with_options on: :proposal do
    validates :proposal_destination, :proposal_route, presence: true
    validates :proposal_price_cents, numericality: { only_integer: true, greater_than: 0 }
  end
  validates :proposal_destination, :proposal_route, length: { maximum: 120 }
  validates :proposal_itinerary, :proposal_includes, length: { maximum: 4000 }
  validates :proposal_note, length: { maximum: 1000 }

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :phone, with: ->(phone) { PhoneNumber.normalize(phone) }
  normalizes :start_city, with: ->(city) { city.squish.presence }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :phone, format: { with: PhoneNumber::FORMAT, message: :phone_format }, allow_blank: true
  validates :phone, presence: true, on: %i[create request_details] # the organiser calls the crew lead about the plan
  validates :group_size, numericality: { only_integer: true, greater_than_or_equal_to: 2, less_than_or_equal_to: MAX_CREW }
  validates :preferred_month, length: { maximum: 40 }
  validate :preferred_date_is_ahead
  validates :route_idea, length: { maximum: 1000 }
  validates :region, inclusion: { in: Ride.regions.keys }
  validates :status, inclusion: { in: STATUSES }

  # New requests (older ones were sent with a shorter form, so only check these on create).
  # Checked when a request is sent and whenever the lead edits it.
  with_options on: %i[create request_details] do
    validates :preferred_date, presence: true
    validates :days, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: MAX_DAYS }
    validates :start_city, presence: true
    validates :riding_style, inclusion: { in: RIDING_STYLES }
  end
  validates :start_city, length: { maximum: 80 }
  validates :pillions, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CREW }
  validates :rental_bikes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :rentals_fit_the_group
  validates :budget_band, inclusion: { in: BUDGET_BANDS }, allow_blank: true
  validates :stay, inclusion: { in: STAYS }, allow_blank: true
  validates :start_lat, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :start_lng, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true

  scope :recent, -> { order(created_at: :desc) }
  scope :open, -> { where(status: %w[new contacted]) }

  before_create { self.crew_token ||= SecureRandom.urlsafe_base64(12) }
  after_create :add_lead_to_crew
  after_create_commit :tell_organizers
  after_create_commit :invite_previous_crew, if: :ride_again_of

  def self.budget_label(band, region)
    limits = BUDGET_LIMITS.fetch(region.to_s, BUDGET_LIMITS["india"])
    case band.to_s
    when "low"  then I18n.t("crew.budget.under", amount: limits[0])
    when "mid"  then I18n.t("crew.budget.between", from: limits[0], to: limits[1])
    when "high" then I18n.t("crew.budget.between", from: limits[1], to: limits[2])
    when "top"  then I18n.t("crew.budget.over", amount: limits[2])
    end
  end

  def budget_label
    self.class.budget_label(budget_band, region)
  end

  def end_date
    preferred_date + (days - 1).days if preferred_date && days
  end

  def lead
    crew_members.find_by(role: "lead")
  end

  def lead?(user)
    user.present? && user_id == user.id
  end

  def member_for(user)
    user && crew_members.find_by(user: user)
  end

  # Lead and organizers see safety details (emergency contact, blood group).
  def sees_private_details?(user)
    user.present? && (lead?(user) || user.organizer?)
  end

  PROGRESS = %w[sent reviewing proposal accepted booked].freeze

  # Where the request is, Meetup-style: Sent → Organizer reviewing → Proposal ready → Accepted → Booked.
  def progress
    return "booked" if ride && ride.ride_requests.where(status: "confirmed").exists?
    return "accepted" if accepted_at
    return "proposal" if proposed_at
    return "reviewing" if status == "contacted"

    "sent"
  end

  # The request can be changed until the crew accepts a plan (after that, talk to the team).
  def editable?
    accepted_at.nil? && status != "closed"
  end

  def proposed?
    proposed_at.present?
  end

  def currency
    region == "europe" ? "EUR" : "INR"
  end

  def proposal_price
    proposal_price_cents && proposal_price_cents / 100
  end

  def proposal_price=(value)
    self.proposal_price_cents = value.present? ? (value.to_s.delete(",").to_d * 100).to_i : nil
  end

  def proposal_itinerary_items = proposal_itinerary.to_s.lines.map(&:strip).reject(&:blank?)
  def proposal_include_items = proposal_includes.to_s.lines.map(&:strip).reject(&:blank?)

  # Organizer sends (or revises) the plan and price; the crew is told.
  def send_proposal!(attrs)
    assign_attributes(attrs)
    self.proposed_at = Time.current
    self.status = "contacted" if status == "new"
    return false unless save(context: :proposal)

    crew_users.each { |rider| Notifier.crew_proposal(rider, self) }
    true
  end

  # The crew lead accepts: the proposal becomes a private ride the crew books like any other.
  def accept_proposal!
    raise ArgumentError, "no proposal" unless proposed?
    return ride if accepted_at && ride

    transaction do
      starts = (preferred_date || Date.current + 1.month).in_time_zone.change(hour: 7)
      new_ride = create_ride!(
        title: I18n.with_locale(:en) { I18n.t("crew.title", name: user&.first_name || name.to_s.split.first) } + ": #{proposal_route}",
        origin: start_city.presence || "To be confirmed", destination: proposal_destination,
        starts_at: starts, season: starts.month.between?(6, 9) ? "summer" : "spring",
        capacity: group_size, price_cents: proposal_price_cents, region: region, currency: currency,
        status: "announced", route_description: proposal_route, itinerary: proposal_itinerary,
        inclusions: proposal_includes, origin_lat: start_lat, origin_lng: start_lng
      )
      update!(accepted_at: Time.current)
      crew_users.each { |rider| Notifier.crew_ride_ready(rider, self, new_ride) }
      new_ride
    end
  end

  # Ride again: copy the plan into a new request (new dates come from the form).
  def ride_again_attributes
    slice(:group_size, :pillions, :rental_bikes, :days, :flexible_dates, :start_city, :start_lat, :start_lng,
          :region, :riding_style, :budget_band, :stay, :route_idea)
  end

  def open_for_joining?
    status != "closed" && crew_members.count < MAX_CREW
  end

  private
    def preferred_date_is_ahead
      return if preferred_date.blank? || !preferred_date_changed?

      if preferred_date < Date.current
        errors.add(:preferred_date, :in_the_past)
      elsif preferred_date > 2.years.from_now.to_date
        errors.add(:preferred_date, :too_far)
      end
    end

    def rentals_fit_the_group
      return if rental_bikes.blank? || group_size.blank?

      errors.add(:rental_bikes, :more_than_riders) if rental_bikes > group_size
    end

    def add_lead_to_crew
      crew_members.create!(user: user, role: "lead") if user
    end

    def invite_previous_crew
      ride_again_of.crew_users.where.not(id: user_id).find_each { |rider| Notifier.crew_ride_again(rider, self) }
    end

    def tell_organizers
      User.organizer.active.find_each { |organizer| Notifier.group_enquiry(organizer, self) }
    end
end
