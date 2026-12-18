class User < ApplicationRecord
  EXPERIENCE_LEVELS = %w[beginner intermediate advanced].freeze
  BIKE_TYPES = [ "Sport", "Sport-touring", "Naked", "Other" ].freeze
  PHONE_CHANNELS = %w[none whatsapp sms].freeze
  LOCALES = %w[en hi de].freeze
  PHONE_FORMAT = /\A\+[1-9]\d{6,14}\z/ # international format, e.g. +919876543210

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :ride_requests, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :reviews, dependent: :destroy

  enum :role, { rider: "rider", organizer: "organizer" }, default: "rider", validate: true

  # Virtual checkbox on the sign-up form; stored as a timestamp.
  attribute :consent, :boolean

  normalizes :email_address, with: ->(email) { email.strip.downcase }
  normalizes :phone, :emergency_contact_phone, with: ->(phone) { phone.gsub(/[\s\-()]/, "").presence }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email_address, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :experience_level, inclusion: { in: EXPERIENCE_LEVELS }
  validates :preferred_bike_type, inclusion: { in: BIKE_TYPES }, allow_blank: true
  validates :phone_channel, inclusion: { in: PHONE_CHANNELS }
  validates :locale, inclusion: { in: LOCALES }
  validates :phone, :emergency_contact_phone,
            format: { with: PHONE_FORMAT, message: "must be in international format, e.g. +919876543210" },
            allow_blank: true
  validates :phone, presence: { message: "is needed for WhatsApp or SMS updates" }, unless: -> { phone_channel == "none" }
  validates :emergency_contact_name, length: { maximum: 80 }

  before_validation :record_consent, on: :create
  validate :consent_given, on: :create

  scope :active, -> { where(suspended_at: nil) }
  scope :search, ->(q) {
    term = "%#{sanitize_sql_like(q.to_s.strip.downcase)}%"
    where("LOWER(name) LIKE :t OR LOWER(email_address) LIKE :t", t: term)
  }

  def first_name
    name.to_s.split.first
  end

  def suspended?
    suspended_at.present?
  end

  # Blocks sign-in and ends every open session.
  def suspend!
    transaction do
      update!(suspended_at: Time.current)
      sessions.destroy_all
    end
  end

  def reactivate!
    update!(suspended_at: nil)
  end

  private
    def record_consent
      self.consented_at ||= Time.current if consent
    end

    def consent_given
      errors.add(:consent, "must be accepted to become a member") if consented_at.blank?
    end
end
