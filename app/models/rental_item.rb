class RentalItem < ApplicationRecord
  enum :kind, { bike: "bike", helmet: "helmet", jacket: "jacket", toolkit: "toolkit" }, validate: true

  has_many :gear_requests, dependent: :restrict_with_error
  has_many :bike_requests, class_name: "RideRequest", foreign_key: :rental_bike_id,
                           inverse_of: :rental_bike, dependent: :restrict_with_error

  validates :name, presence: true
  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :gear, -> { where.not(kind: "bike") }

  def label
    [ name, size.presence ].compact.join(" · ")
  end

  # Units held on a ride by requests in the given statuses.
  # Pending requests hold stock in first-come-first-served order until the
  # organizer confirms, waitlists or declines them.
  def held_for(ride, statuses: RideRequest::HOLDING_STATUSES)
    if bike?
      bike_requests.where(ride: ride, status: statuses).count
    else
      gear_requests.joins(:ride_request)
                   .where(ride_requests: { ride_id: ride.id, status: statuses })
                   .count
    end
  end

  def remaining_for(ride)
    [ quantity - held_for(ride), 0 ].max
  end

  def confirmed_full_for?(ride)
    held_for(ride, statuses: %w[confirmed]) >= quantity
  end

  def availability_payload(ride)
    { id: id, kind: kind, name: name, size: size, label: label, remaining: remaining_for(ride) }
  end
end
