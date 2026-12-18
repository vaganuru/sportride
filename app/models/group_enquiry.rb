class GroupEnquiry < ApplicationRecord
  STATUSES = %w[new contacted closed].freeze
  RIDING_STYLES = %w[relaxed mixed offroad].freeze
  STAYS = %w[camp homestay hotel mixed].freeze
  BUDGET_BANDS = %w[low mid high top].freeze
  # Per-rider budget bands, in the region's currency (upper limits of low/mid/high).
  BUDGET_LIMITS = { "india" => [ "₹15,000", "₹30,000", "₹60,000" ], "europe" => [ "€600", "€1,200", "€2,500" ] }.freeze
  MAX_DAYS = 15
  MAX_CREW = 60

  belongs_to :user, optional: true # the crew lead; older requests were sent without an account
  has_many :crew_members, dependent: :destroy
  has_many :crew_users, through: :crew_members, source: :user

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :phone, with: ->(phone) { phone.gsub(/[\s\-()]/, "").presence }
  normalizes :start_city, with: ->(city) { city.squish.presence }

  validates :name, presence: true, length: { maximum: 80 }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :phone, format: { with: User::PHONE_FORMAT, message: "must be in international format, e.g. +919876543210" }, allow_blank: true
  validates :group_size, numericality: { only_integer: true, greater_than_or_equal_to: 2, less_than_or_equal_to: MAX_CREW }
  validates :preferred_month, length: { maximum: 40 }
  validate :preferred_date_is_ahead
  validates :route_idea, length: { maximum: 1000 }
  validates :region, inclusion: { in: Ride.regions.keys }
  validates :status, inclusion: { in: STATUSES }

  # New requests (older ones were sent with a shorter form, so only check these on create).
  with_options on: :create do
    validates :preferred_date, presence: true
    validates :days, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: MAX_DAYS }
    validates :start_city, presence: true
    validates :riding_style, inclusion: { in: RIDING_STYLES }
  end
  validates :start_city, length: { maximum: 80 }
  validates :pillions, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CREW }
  validates :rental_bikes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :rentals_fit_the_group
  validates :budget_band, inclusion: { in: BUDGET_BANDS }, allow_blank: true
  validates :stay, inclusion: { in: STAYS }, allow_blank: true
  validates :start_lat, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :start_lng, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true

  scope :recent, -> { order(created_at: :desc) }
  scope :open, -> { where(status: %w[new contacted]) }

  before_create { self.crew_token ||= SecureRandom.urlsafe_base64(12) }
  after_create :add_lead_to_crew
  after_create_commit :tell_organizers

  def self.budget_label(band, region)
    limits = BUDGET_LIMITS.fetch(region.to_s, BUDGET_LIMITS["india"])
    case band.to_s
    when "low"  then I18n.t("crew.budget.under", amount: limits[0])
    when "mid"  then I18n.t("crew.budget.between", from: limits[0], to: limits[1])
    when "high" then I18n.t("crew.budget.between", from: limits[1], to: limits[2])
    when "top"  then I18n.t("crew.budget.over", amount: limits[2])
    end
  end

  def budget_label
    self.class.budget_label(budget_band, region)
  end

  def end_date
    preferred_date + (days - 1).days if preferred_date && days
  end

  def lead
    crew_members.find_by(role: "lead")
  end

  def lead?(user)
    user.present? && user_id == user.id
  end

  def member_for(user)
    user && crew_members.find_by(user: user)
  end

  # Lead and organizers see safety details (emergency contact, blood group).
  def sees_private_details?(user)
    user.present? && (lead?(user) || user.organizer?)
  end

  def open_for_joining?
    status != "closed" && crew_members.count < MAX_CREW
  end

  private
    def preferred_date_is_ahead
      return if preferred_date.blank? || !preferred_date_changed?

      if preferred_date < Date.current
        errors.add(:preferred_date, :in_the_past)
      elsif preferred_date > 2.years.from_now.to_date
        errors.add(:preferred_date, :too_far)
      end
    end

    def rentals_fit_the_group
      return if rental_bikes.blank? || group_size.blank?

      errors.add(:rental_bikes, :more_than_riders) if rental_bikes > group_size
    end

    def add_lead_to_crew
      crew_members.create!(user: user, role: "lead") if user
    end

    def tell_organizers
      User.organizer.active.find_each { |organizer| Notifier.group_enquiry(organizer, self) }
    end
end
