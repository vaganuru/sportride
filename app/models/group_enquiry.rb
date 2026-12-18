class GroupEnquiry < ApplicationRecord
  STATUSES = %w[new contacted closed].freeze

  belongs_to :user, optional: true

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :phone, with: ->(phone) { phone.gsub(/[\s\-()]/, "").presence }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :phone, format: { with: User::PHONE_FORMAT, message: "must be in international format, e.g. +919876543210" }, allow_blank: true
  validates :group_size, numericality: { only_integer: true, greater_than_or_equal_to: 2, less_than_or_equal_to: 60 }
  validates :preferred_month, length: { maximum: 40 }
  validate :preferred_date_is_ahead
  validates :route_idea, length: { maximum: 1000 }
  validates :region, inclusion: { in: Ride.regions.keys }
  validates :status, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc) }
  scope :open, -> { where(status: %w[new contacted]) }

  after_create_commit :tell_organizers

  private
    def preferred_date_is_ahead
      return if preferred_date.blank?

      if preferred_date < Date.current
        errors.add(:preferred_date, :in_the_past)
      elsif preferred_date > 2.years.from_now.to_date
        errors.add(:preferred_date, :too_far)
      end
    end

    def tell_organizers
      User.organizer.active.find_each { |organizer| Notifier.group_enquiry(organizer, self) }
    end
end
