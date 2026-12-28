# A rider in a private-ride crew. The crew lead is added when the request is sent;
# others join from the invite link and answer the joining questions once.
class CrewMember < ApplicationRecord
  ROLES = %w[lead member].freeze
  BLOOD_GROUPS = User::BLOOD_GROUPS

  belongs_to :group_enquiry
  belongs_to :user

  # Set by the form when the rider answers the joining questions.
  attribute :answering, :boolean, default: false
  # Joining after the lead chose a date: "I can make it on 31 Dec" must be ticked.
  attribute :confirms_date, :boolean, default: false

  normalizes :emergency_phone, with: ->(phone) { PhoneNumber.normalize(phone) }
  normalizes :emergency_name, with: ->(name) { name.squish.presence }

  validates :role, inclusion: { in: ROLES }
  validates :confirms_date, acceptance: { accept: true }, on: :create,
                            if: -> { answering? && group_enquiry&.chosen_option.present? }
  validates :user_id, uniqueness: { scope: :group_enquiry_id }

  with_options if: :answering? do
    validates :bike_model, presence: true, unless: -> { pillion? || needs_rental? }
    validates :experience, inclusion: { in: User::EXPERIENCE_LEVELS }, unless: :pillion?
    validates :emergency_name, presence: true
    validates :emergency_phone, presence: true
    validates :blood_group, inclusion: { in: BLOOD_GROUPS }
  end
  validates :bike_model, length: { maximum: 60 }
  validates :emergency_name, length: { maximum: 80 }
  validates :emergency_phone, format: { with: PhoneNumber::FORMAT, message: :phone_format }, allow_blank: true
  validate :emergency_contact_is_someone_else
  # "My bike isn't in the list": save the bike as typed instead of rejecting an unknown make.
  attribute :bike_not_listed, :boolean, default: false
  validate :bike_model_is_recognised

  before_validation :tidy_bike_model
  before_save { self.details_given_at ||= Time.current if answering? }
  after_create_commit :tell_the_lead, if: -> { role == "member" }

  scope :leads_first, -> { order(Arel.sql("CASE role WHEN 'lead' THEN 0 ELSE 1 END"), :created_at) }

  def lead?
    role == "lead"
  end

  def details_given?
    details_given_at.present?
  end

  # Start the joining questions from what the rider's profile already says.
  def prefill_from_profile
    self.bike_model ||= user.bike_model if user.has_attribute?(:bike_model)
    self.experience ||= user.experience_level
    self.emergency_name ||= user.emergency_contact_name.presence
    self.emergency_phone ||= user.emergency_contact_phone.presence
    self.blood_group ||= user.blood_group.presence if user.has_attribute?(:blood_group)
    self
  end

  private
    def tidy_bike_model
      # Only when the bike itself is new or changed: an admin changing a role must not be blocked by a
      # bike saved earlier (before this check existed, or as "not in the list").
      return @bike_model_unknown = false unless new_record? || will_save_change_to_bike_model?
      self.bike_model = bike_model.to_s.squish.presence
      return if bike_model.blank?

      normalized = BikeCatalog.normalize(bike_model)
      @bike_model_unknown = normalized.nil? && !(bike_not_listed && BikeCatalog.acceptable_as_typed?(bike_model))
      self.bike_model = normalized if normalized
    end

    def bike_model_is_recognised
      return unless @bike_model_unknown

      suggestion = BikeCatalog.suggestion(bike_model)
      errors.add(:bike_model, suggestion ? :unknown_bike_suggest : :unknown_bike, suggestion: suggestion)
    end

    def emergency_contact_is_someone_else
      return if emergency_phone.blank? || user.phone.blank?

      errors.add(:emergency_phone, :own_number) if emergency_phone == user.phone
    end

    def tell_the_lead
      lead = group_enquiry.user
      Notifier.crew_joined(lead, self) if lead && lead != user
    end
end
