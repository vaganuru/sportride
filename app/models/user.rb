class User < ApplicationRecord
  EXPERIENCE_LEVELS = %w[beginner intermediate advanced].freeze
  BIKE_TYPES = [ "Sport", "Sport-touring", "Naked", "Other" ].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :ride_requests, dependent: :destroy

  enum :role, { rider: "rider", organizer: "organizer" }, default: "rider", validate: true

  # Virtual checkbox on the sign-up form; stored as a timestamp.
  attribute :consent, :boolean

  normalizes :email_address, with: ->(email) { email.strip.downcase }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email_address, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :experience_level, inclusion: { in: EXPERIENCE_LEVELS }
  validates :preferred_bike_type, inclusion: { in: BIKE_TYPES }, allow_blank: true

  before_validation :record_consent, on: :create
  validate :consent_given, on: :create

  def first_name
    name.to_s.split.first
  end

  private
    def record_consent
      self.consented_at ||= Time.current if consent
    end

    def consent_given
      errors.add(:consent, "must be accepted to become a member") if consented_at.blank?
    end
end
