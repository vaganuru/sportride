class Ride < ApplicationRecord
  has_many :ride_requests, dependent: :destroy

  enum :status, { draft: "draft", announced: "announced", cancelled: "cancelled" },
       default: "draft", validate: true
  enum :season, { spring: "spring", summer: "summer" }, validate: true

  validates :title, :origin, :destination, :starts_at, presence: true
  validates :capacity, numericality: { only_integer: true, greater_than: 0 }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :upcoming, -> { where(starts_at: Time.current..).order(:starts_at) }
  scope :published, -> { where(status: %w[announced cancelled]) }

  # Form field in euros; stored as integer cents.
  def price
    price_cents && price_cents / 100.0
  end

  def price=(value)
    self.price_cents = value.blank? ? nil : (BigDecimal(value.to_s) * 100).round
  rescue ArgumentError
    self.price_cents = nil
  end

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
end
