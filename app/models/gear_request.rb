class GearRequest < ApplicationRecord
  belongs_to :ride_request
  belongs_to :rental_item

  validates :rental_item_id, uniqueness: { scope: :ride_request_id }
  validate :rental_item_is_gear

  private
    def rental_item_is_gear
      errors.add(:rental_item, "must be a helmet, jacket or toolkit") if rental_item&.bike?
    end
end
