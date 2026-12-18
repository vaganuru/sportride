class Review < ApplicationRecord
  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTOS = 4
  MAX_PHOTO_BYTES = 5.megabytes

  belongs_to :user
  belongs_to :ride
  has_many_attached :photos

  validates :rating, inclusion: { in: 1..5, message: "must be between 1 and 5 stars" }
  validates :body, presence: true, length: { maximum: 1000 }
  validates :user_id, uniqueness: { scope: :ride_id, message: "has already reviewed this ride" }
  validate :rider_was_on_the_ride, on: :create
  validate :photos_are_small_images

  scope :recent, -> { order(created_at: :desc) }

  # Only riders who were confirmed on a ride that has already started can review it.
  def self.allowed?(user, ride)
    return false unless user && ride.starts_at&.past?

    user.ride_requests.confirmed.exists?(ride_id: ride.id) && !exists?(user_id: user.id, ride_id: ride.id)
  end

  private
    def rider_was_on_the_ride
      return unless user && ride
      unless ride.starts_at&.past? && user.ride_requests.confirmed.exists?(ride_id: ride.id)
        errors.add(:base, "Only confirmed riders can review a ride, after it has taken place")
      end
    end

    def photos_are_small_images
      errors.add(:photos, "can be at most #{MAX_PHOTOS}") if photos.size > MAX_PHOTOS
      photos.each do |photo|
        errors.add(:photos, "must be JPEG, PNG or WebP images") unless photo.content_type.in?(PHOTO_TYPES)
        errors.add(:photos, "must each be under 5 MB") if photo.byte_size.to_i > MAX_PHOTO_BYTES
      end
    end
end
