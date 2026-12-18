# A business that serves riders: a place to stay, a food stop, a mechanic, a rental shop,
# a fuel stop, medical help, or an insurer. Businesses apply; organizers approve them.
class Partner < ApplicationRecord
  KINDS = %w[stay food mechanic rental fuel medical insurer].freeze
  # Shown as "help along the route" when they are close to a ride's path.
  HELP_KINDS = %w[mechanic fuel medical].freeze
  STATUSES = %w[applied approved rejected].freeze
  NEAR_ROUTE_KM = 30

  has_many :ride_stops, dependent: :destroy
  has_many :rides, through: :ride_stops
  has_many :insured_rides, class_name: "Ride", foreign_key: :insurer_id, dependent: :nullify, inverse_of: :insurer

  normalizes :email, with: ->(email) { email.strip.downcase.presence }
  normalizes :phone, with: ->(phone) { phone.gsub(/[\s\-()]/, "").presence }
  normalizes :website, with: ->(url) { url.strip.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :region, inclusion: { in: Ride.regions.keys }
  validates :name, presence: true, length: { maximum: 100 }
  validates :city, presence: true, length: { maximum: 80 }
  validates :state, :contact_name, length: { maximum: 80 }
  validates :description, length: { maximum: 1000 }
  validates :price_note, :hours, length: { maximum: 120 }
  validates :phone, format: { with: User::PHONE_FORMAT }, allow_blank: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :website, format: { with: %r{\Ahttps?://\S+\z}i }, length: { maximum: 200 }, allow_blank: true
  validates :lat, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :lng, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  validate :reachable

  scope :approved, -> { where(status: "approved") }
  scope :applied, -> { where(status: "applied") }
  scope :of_kind, ->(kind) { kind.to_s.in?(KINDS) ? where(kind: kind) : all }
  scope :by_kind, -> { order(Arel.sql("CASE kind #{KINDS.each_with_index.map { |k, i| "WHEN '#{k}' THEN #{i}" }.join(' ')} END"), :city, :name) }

  after_create_commit :tell_organizers, if: -> { status == "applied" }

  def approved?
    status == "approved"
  end

  def approve!
    update!(status: "approved", approved_at: Time.current)
  end

  def reject!
    update!(status: "rejected")
  end

  def point
    [ lat.to_f, lng.to_f ] if lat && lng
  end

  def place
    [ city, state.presence ].compact.join(", ")
  end

  # Approved help points (mechanics, fuel, medical) within NEAR_ROUTE_KM of the ride's path,
  # nearest first, each with its distance in km.
  def self.help_near(ride, exclude: [])
    path = ride.route_line.presence || [ ride.start_point, ride.end_point ].compact
    return [] if path.empty?

    approved.where(kind: HELP_KINDS, region: ride.region).where.not(lat: nil).where.not(id: exclude)
            .map { |partner| [ partner, path.map { |p| Geo.km(p, partner.point) }.min ] }
            .select { |_, km| km <= NEAR_ROUTE_KM }
            .sort_by { |p, km| [ HELP_KINDS.index(p.kind), km ] }
  end

  private
    def reachable
      errors.add(:base, :contact_missing) if phone.blank? && email.blank?
    end

    def tell_organizers
      User.organizer.active.find_each { |organizer| Notifier.partner_applied(organizer, self) }
    end
end
