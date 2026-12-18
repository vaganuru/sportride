class Ride < ApplicationRecord
  CURRENCIES = %w[EUR INR].freeze

  has_many :ride_requests, dependent: :destroy
  has_many :reviews, dependent: :destroy
  has_one_attached :cover_photo

  COVER_TYPES = %w[image/jpeg image/png image/webp].freeze
  validates :inclusions, length: { maximum: 2000 }
  validate :cover_photo_is_a_small_image

  enum :status, { draft: "draft", announced: "announced", cancelled: "cancelled" },
       default: "draft", validate: true
  enum :season, { spring: "spring", summer: "summer" }, validate: true
  enum :region, { india: "india", europe: "europe" }, default: "europe", validate: true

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

  # "What's included": one item per line.
  def inclusion_items
    inclusions.to_s.lines.map(&:strip).reject(&:blank?)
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
    def cover_photo_is_a_small_image
      return unless cover_photo.attached?

      errors.add(:cover_photo, "must be a JPEG, PNG or WebP image") unless cover_photo.content_type.in?(COVER_TYPES)
      errors.add(:cover_photo, "must be under 5 MB") if cover_photo.byte_size.to_i > 5.megabytes
    end

    def tell_riders_about_changes
      if saved_change_to_status? && cancelled?
        riders_to_notify.find_each { |rider| Notifier.ride_cancelled(rider, self) }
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
