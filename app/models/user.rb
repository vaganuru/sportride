class User < ApplicationRecord
  EXPERIENCE_LEVELS = %w[beginner intermediate advanced].freeze
  BIKE_TYPES = [ "Sport", "Sport-touring", "Naked", "Other" ].freeze
  PHONE_CHANNELS = %w[none whatsapp sms].freeze
  # code => name shown in the language menu (in its own language)
  LANGUAGES = { "en" => "English", "hi" => "हिन्दी", "te" => "తెలుగు", "ta" => "தமிழ்", "kn" => "ಕನ್ನಡ",
                "mr" => "मराठी", "de" => "Deutsch", "it" => "Italiano", "fr" => "Français",
                "es" => "Español" }.freeze
  LOCALES = LANGUAGES.keys.freeze
  # The language menu offers Indian languages for India and European ones for Europe.
  REGION_LOCALES = { "india" => %w[en hi te ta kn mr], "europe" => %w[en de it fr es] }.freeze

  # "india" / "europe" for a region-specific language, nil for English (used in both).
  def self.region_for_locale(code)
    REGION_LOCALES.find { |region, codes| code.to_s != "en" && codes.include?(code.to_s) }&.first
  end
  PHONE_FORMAT = /\A\+[1-9]\d{6,14}\z/ # international format, e.g. +919876543210

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :ride_requests, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :reviews, dependent: :destroy
  has_many :group_enquiries, dependent: :nullify
  has_many :crew_members, dependent: :destroy
  has_many :crews, through: :crew_members, source: :group_enquiry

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
  validate :bike_model_is_recognised
  before_validation :tidy_bike_model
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

    # "What do you ride?": "RE 350" is saved as "Royal Enfield 350".
    def tidy_bike_model
      return unless has_attribute?(:bike_model)

      self.bike_model = bike_model.to_s.squish.presence
      @bike_model_unknown = bike_model.present? && (normalized = BikeCatalog.normalize(bike_model)).nil?
      self.bike_model = normalized if normalized
    end

    def bike_model_is_recognised
      errors.add(:bike_model, :unknown_bike) if @bike_model_unknown
    end
    def record_consent
      self.consented_at ||= Time.current if consent
    end

    def consent_given
      errors.add(:consent, "must be accepted to become a member") if consented_at.blank?
    end
end
