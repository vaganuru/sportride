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
  PHONE_FORMAT = PhoneNumber::FORMAT # +91 and 10 digits for India, e.g. +919876543210

  has_secure_password

  # Link in the sign-up email. It stops working once used (email_verified_at changes) or after 2 days.
  generates_token_for :email_verification, expires_in: 2.days do
    [ email_address, email_verified_at ]
  end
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
  normalizes :phone, :emergency_contact_phone, with: ->(phone) { PhoneNumber.normalize(phone) }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email_address, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8, maximum: 72 }, allow_nil: true
  # New sign-ups choose a strong password: letters, numbers and a special character
  # (the same rules the sign-up form checks while you type).
  attr_accessor :check_password_strength
  validate :password_strength, if: -> { check_password_strength && password.present? }
  validates :experience_level, inclusion: { in: EXPERIENCE_LEVELS }
  validates :preferred_bike_type, inclusion: { in: BIKE_TYPES }, allow_blank: true
  # "My bike isn't in the list": save the bike as typed instead of rejecting an unknown make.
  attribute :bike_not_listed, :boolean, default: false
  validate :bike_model_is_recognised
  before_validation :tidy_bike_model
  validates :phone_channel, inclusion: { in: PHONE_CHANNELS }
  validates :locale, inclusion: { in: LOCALES }
  validates :phone, :emergency_contact_phone,
            format: { with: PHONE_FORMAT, message: :phone_format },
            allow_blank: true
  validates :phone, presence: { message: "is needed for WhatsApp or SMS updates" }, unless: -> { phone_channel == "none" }
  validates :emergency_contact_name, length: { maximum: 80 }

  # Emergency medical details (blood group, allergies, conditions and medicines).
  BLOOD_GROUPS = %w[A+ A- B+ B- AB+ AB- O+ O- unknown].freeze
  attribute :medical_consent, :boolean
  validates :blood_group, inclusion: { in: BLOOD_GROUPS }, allow_blank: true, if: -> { has_attribute?(:blood_group) }
  validates :allergies, length: { maximum: 300 }, if: -> { has_attribute?(:allergies) }
  validates :medical_conditions, length: { maximum: 1000 }, if: -> { has_attribute?(:medical_conditions) }
  before_validation :record_medical_consent, if: -> { has_attribute?(:medical_consent_at) }
  validate :medical_details_need_consent, if: -> { has_attribute?(:medical_consent_at) }
  validates :emergency_contact_relation, length: { maximum: 40 }, if: -> { has_attribute?(:emergency_contact_relation) }
  validate :emergency_contact_is_someone_else

  before_validation :record_consent, on: :create
  validate :consent_given, on: :create

  scope :active, -> { where(suspended_at: nil) }
  scope :search, ->(q) {
    term = "%#{sanitize_sql_like(q.to_s.strip.downcase)}%"
    where("LOWER(name) LIKE :t OR LOWER(email_address) LIKE :t", t: term)
  }

  # Enough to ride: blood group (or "don't know"), an emergency contact, and consent to use them.
  def emergency_ready?
    return true unless has_attribute?(:blood_group)

    blood_group.present? && emergency_contact_name.present? && emergency_contact_phone.present? &&
      emergency_contact_relation.present? && medical_consent_at.present?
  end

  def first_name
    name.to_s.split.first
  end

  def email_verified?
    email_verified_at.present?
  end

  # New members confirm their email before they can sign in. This only applies once
  # email sending is set up (RESEND_API_KEY); without it nobody could ever activate.
  def self.email_verification_required?
    NotificationChannels.email_configured?
  end

  def needs_email_verification?
    !email_verified? && self.class.email_verification_required?
  end

  def self.password_problems(password)
    text = password.to_s
    problems = []
    problems << "be at least 8 characters" if text.length < 8
    problems << "include a letter" unless text.match?(/[[:alpha:]]/)
    problems << "include a number" unless text.match?(/\d/)
    problems << "include a special character, like ! @ # $" unless text.match?(/[^[:alnum:]\s]/)
    problems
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
    def password_strength
      problems = self.class.password_problems(password)
      errors.add(:password, "must #{problems.to_sentence}") if problems.any?
    end


    # "What do you ride?": "RE 350" is saved as "Royal Enfield 350".
    def tidy_bike_model
      return unless has_attribute?(:bike_model)
      # Only when the bike itself is new or changed: an admin changing a role must not be blocked by a
      # bike saved earlier (before this check existed, or as "not in the list").
      return @bike_model_unknown = false unless new_record? || will_save_change_to_bike_model?

      self.bike_model = bike_model.to_s.squish.presence
      return @bike_model_unknown = false if bike_model.blank?

      normalized = BikeCatalog.normalize(bike_model)
      @bike_model_unknown = normalized.nil? && !(bike_not_listed && BikeCatalog.acceptable_as_typed?(bike_model))
      self.bike_model = normalized if normalized
    end

    def bike_model_is_recognised
      return unless @bike_model_unknown

      suggestion = BikeCatalog.suggestion(bike_model)
      errors.add(:bike_model, suggestion ? :unknown_bike_suggest : :unknown_bike, suggestion: suggestion)
    end
    # Ticking the box records consent. Unticking it later withdraws consent and clears the medical details;
    # details given without ticking it are not saved (the form says why).
    def record_medical_consent
      return if medical_consent.nil?

      if medical_consent
        self.medical_consent_at ||= Time.current
      elsif medical_consent_at.present?
        # Withdrawing consent: forget the medical details.
        self.medical_consent_at = nil
        self.blood_group = self.allergies = self.medical_conditions = nil
      end
    end

    def emergency_contact_is_someone_else
      return if emergency_contact_phone.blank? || phone.blank?

      errors.add(:emergency_contact_phone, :own_number) if emergency_contact_phone == phone
    end

    def medical_details_need_consent
      given = blood_group.present? || allergies.present? || medical_conditions.present?
      errors.add(:medical_consent, :required_for_medical) if given && medical_consent_at.blank?
    end

    def record_consent
      self.consented_at ||= Time.current if consent
    end

    def consent_given
      errors.add(:consent, "must be accepted to become a member") if consented_at.blank?
    end
end
