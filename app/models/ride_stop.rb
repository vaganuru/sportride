# A partner a ride uses on a given day: the night's stay, a meal stop, a rental pickup…
class RideStop < ApplicationRecord
  belongs_to :ride
  belongs_to :partner

  validates :day, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 30 }
  validates :note, length: { maximum: 200 }
  validates :partner_id, uniqueness: { scope: %i[ride_id day] }
  validate :partner_is_approved

  scope :in_order, -> { order(:day, :id) }

  private
    def partner_is_approved
      errors.add(:partner, "must be an approved partner") if partner && !partner.approved?
    end
end
