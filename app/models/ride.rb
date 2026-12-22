class Ride < ApplicationRecord
  CURRENCIES = %w[EUR INR].freeze

  has_many :ride_requests, dependent: :destroy
  has_many :reviews, dependent: :destroy
  has_one_attached :cover_photo
  belongs_to :cancellation_policy, optional: true
  has_many :ride_stops, -> { in_order }, dependent: :destroy, inverse_of: :ride
  has_many :partners, through: :ride_stops
  belongs_to :insurer, class_name: "Partner", optional: true, inverse_of: :insured_rides
  belongs_to :group_enquiry, optional: true # set for a private crew ride

  INSURANCE_MODES = %w[included bring_own].freeze
  with_options if: -> { has_attribute?(:insurance_mode) } do
    validates :insurance_mode, inclusion: { in: INSURANCE_MODES }
    validates :insurance_sum_insured_cents, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :insurance_covers, length: { maximum: 2000 }
    validate :insurer_is_an_insurer
  end

  COVER_TYPES = %w[image/jpeg image/png image/webp].freeze
  # (Guarded so older data migrations, which run before these columns exist, still work.)
  with_options if: -> { has_attribute?(:payment_link) } do
    validates :inclusions, :exclusions, :itinerary, length: { maximum: 4000 }
    validates :payment_link, format: { with: %r{\Ahttps://\S+\z}, message: "must start with https://" }, allow_blank: true
    validates :payment_upi_id, format: { with: /\A[\w.\-]{2,256}@[a-zA-Z]{2,64}\z/, message: "must look like name@bank" }, allow_blank: true
  end
  validate :cover_photo_is_a_small_image

  enum :status, { draft: "draft", announced: "announced", cancelled: "cancelled" },
       default: "draft", validate: true
  enum :season, { spring: "spring", summer: "summer" }, validate: true
  enum :region, { india: "india", europe: "europe" }, default: "india", validate: true

  validates :title, :origin, :destination, :starts_at, presence: true
  validates :capacity, numericality: { only_integer: true, greater_than: 0 }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :currency, inclusion: { in: CURRENCIES }
  validates :origin_lat, :destination_lat, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :origin_lng, :destination_lng, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  validate :route_points_are_coordinates

  scope :upcoming, -> { where(starts_at: Time.current..).order(:starts_at) }
  scope :past, -> { where(starts_at: ...Time.current).order(starts_at: :desc) }

  after_update_commit :tell_riders_about_changes
  scope :published, -> { where(status: %w[announced cancelled]) }
  # Public lists leave out private crew rides (those are reached from the crew page).
  scope :listed, -> { where(group_enquiry_id: nil) }

  def private_crew_ride?
    has_attribute?(:group_enquiry_id) && group_enquiry_id.present?
  end

  # Form field in whole currency units; stored as integer cents/paise.
  def price
    price_cents && price_cents / 100.0
  end

  def price=(value)
    self.price_cents = value.blank? ? nil : (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError
    self.price_cents = nil
  end

  # Hidden form field for the map picker: JSON array of [lat, lng] waypoints.
  def route_points_json
    Array(route_points).to_json
  end

  def route_points_json=(value)
    parsed = value.present? ? JSON.parse(value) : []
    self.route_points = parsed.is_a?(Array) ? parsed : []
  rescue JSON::ParserError
    self.route_points = :invalid
  end

  # --- map ---------------------------------------------------------------
  def start_point
    [ origin_lat.to_f, origin_lng.to_f ] if origin_lat.present? && origin_lng.present?
  end

  def end_point
    [ destination_lat.to_f, destination_lng.to_f ] if destination_lat.present? && destination_lng.present?
  end

  def mapped?
    start_point.present?
  end

  def route_line
    [ start_point, *Array(route_points).map { |p| p.map(&:to_f) }, end_point ].compact
  end

  # Sum of straight segments between start, waypoints and end (an estimate, not road distance).
  def route_km
    line = route_line
    line.size >= 2 ? Geo.path_km(line).round : nil
  end

  def distance_km_from(lat, lng)
    Geo.km([ lat, lng ], start_point).round if mapped?
  end

  # "What's included" / "Not included" / itinerary: one item per line.
  def inclusion_items = lines_of(inclusions)
  def exclusion_items = lines_of(exclusions)
  def itinerary_items = lines_of(itinerary)
  def insurance_cover_items = lines_of(insurance_covers)

  # Admin form works in whole rupees/euros.
  def insurance_sum_insured
    insurance_sum_insured_cents && insurance_sum_insured_cents / 100
  end

  def insurance_sum_insured=(value)
    self.insurance_sum_insured_cents = value.present? ? (value.to_s.delete(",").to_d * 100).to_i : nil
  end

  def insurance_included?
    has_attribute?(:insurance_mode) && insurance_mode == "included"
  end

  # Stops grouped by day: { 1 => [stop, …], 2 => […] }
  def stops_by_day
    ride_stops.includes(:partner).select { |stop| stop.partner.approved? }.group_by(&:day)
  end

  def help_along_route
    Partner.help_near(self, exclude: ride_stops.map(&:partner_id))
  end

  # Rides have a start time; the itinerary (one line per day) tells us how long they last.
  def ends_at
    starts_at && starts_at + [ itinerary_items.size, 1 ].max.days
  end

  def finished?
    ends_at.present? && ends_at.past? && !cancelled?
  end

  def policy
    cancellation_policy || CancellationPolicy.default_policy
  end

  # Rides in India are paid by UPI only (no payment gateway). Set PAYMENT_UPI_ID on Render to change it.
  DEFAULT_UPI_ID = ENV.fetch("PAYMENT_UPI_ID", "9346185196@axisbank").freeze

  def payment_upi_id
    self[:payment_upi_id].presence || (currency == "INR" ? DEFAULT_UPI_ID : nil)
  end

  # Payment links (gateways) are only used for rides outside India.
  def payment_link
    currency == "INR" ? nil : self[:payment_link]
  end

  # Why riders can't see this ride on the Rides page, or nil when they can.
  def hidden_reason
    return "Draft: set the status to Announced to publish it" if draft?
    return "Private crew ride: only the crew can see it" if group_enquiry_id.present?
    return "The start date has passed" if starts_at.present? && starts_at < Time.current
    nil
  end

  def payment_details?
    payment_link.present? || payment_upi_id.present?
  end

  # UPI deep link (opens GPay/PhonePe/Paytm on phones) for the amount due.
  def upi_pay_url(amount_cents)
    return if payment_upi_id.blank?

    query = { pa: payment_upi_id, pn: "ThumpNation", am: format("%.2f", amount_cents / 100.0), cu: "INR", tn: title.first(40) }
    "upi://pay?#{query.to_query}"
  end

  # Offer freed seats to the waitlist, first come first served. Each gets a payment hold.
  def promote_waitlist!
    return unless announced? && starts_at&.future?

    ride_requests.waitlisted.first_come_first_served.each do |waiting|
      break if confirmed_count >= capacity
      waiting.confirm!
    end
  end

  # Organizer cancels the ride: riders are told (with the reason) and paid riders get a full refund.
  def cancel_ride!(reason)
    update!(status: "cancelled", change_reason: reason.to_s.strip.first(500).presence)
    ride_requests.active.find_each(&:cancel_by_organizer!)
  end

  # Organizer moves the ride: riders keep their seat or cancel with a full refund.
  def postpone!(new_start, reason)
    return false unless new_start && new_start > Time.current

    update(postponed_from: postponed_from || starts_at, postponed_at: Time.current,
           starts_at: new_start, change_reason: reason.to_s.strip.first(500).presence)
  end

  def average_rating
    reviews.average(:rating)&.to_f&.round(1)
  end

  # Riders who hold or wait for a place (used for change notices and reminders).
  def riders_to_notify
    User.where(id: ride_requests.where(status: %w[pending confirmed waitlisted]).select(:user_id))
  end

  # --- seats -------------------------------------------------------------
  def confirmed_count
    ride_requests.confirmed.count
  end

  def pending_count
    ride_requests.pending.count
  end

  def seats_left
    [ capacity - confirmed_count, 0 ].max
  end

  def full?
    seats_left.zero?
  end

  def bookable?
    announced? && starts_at.present? && starts_at.future?
  end

  # Data for the React booking widget.
  def availability_payload
    {
      bookable: bookable?,
      seats_left: seats_left,
      capacity: capacity,
      pending_requests: pending_count,
      bikes: RentalItem.bike.order(:name).map { |item| item.availability_payload(self) },
      gear: RentalItem.gear.order(:kind, :name, :size).map { |item| item.availability_payload(self) }
    }
  end

  private
    def insurer_is_an_insurer
      errors.add(:insurer, "must be an approved insurer partner") if insurer && !(insurer.kind == "insurer" && insurer.approved?)
    end

    def cover_photo_is_a_small_image
      return unless cover_photo.attached?

      errors.add(:cover_photo, "must be a JPEG, PNG or WebP image") unless cover_photo.content_type.in?(COVER_TYPES)
      errors.add(:cover_photo, "must be under 5 MB") if cover_photo.byte_size.to_i > 5.megabytes
    end

    def lines_of(text)
      text.to_s.lines.map(&:strip).reject(&:blank?)
    end

    def tell_riders_about_changes
      if saved_change_to_status? && cancelled?
        riders_to_notify.find_each { |rider| Notifier.ride_cancelled(rider, self) }
      elsif has_attribute?(:postponed_at) && saved_change_to_postponed_at? && postponed_at && announced?
        riders_to_notify.find_each { |rider| Notifier.ride_postponed(rider, self) }
      elsif saved_change_to_starts_at? && announced? && starts_at&.future?
        riders_to_notify.find_each { |rider| Notifier.ride_changed(rider, self) }
      end
    end

    def route_points_are_coordinates
      points = route_points
      valid = points.nil? || (points.is_a?(Array) && points.size <= 50 &&
                              points.all? { |p| p.is_a?(Array) && p.size == 2 && Geo.valid_point?(*p) })
      errors.add(:route_points, "must be a list of up to 50 map points") unless valid
    end
end
