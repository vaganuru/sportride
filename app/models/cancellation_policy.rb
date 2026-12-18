# Refund tiers by how long before the ride starts the rider cancels, e.g.
#   48+ hours → 100 %, 24–48 h → 75 %, 12–24 h → 50 %, under 12 h → 0 %.
class CancellationPolicy < ApplicationRecord
  has_many :rides, dependent: :nullify

  STARTER_TIERS = [
    { "hours_before" => 48, "refund_percent" => 100 },
    { "hours_before" => 24, "refund_percent" => 75 },
    { "hours_before" => 12, "refund_percent" => 50 },
    { "hours_before" => 0, "refund_percent" => 0 }
  ].freeze

  validates :name, presence: true, length: { maximum: 80 }
  validates :terms, length: { maximum: 5000 }
  validate :tiers_make_sense

  before_save :sort_tiers
  after_save :keep_one_default, if: -> { saved_change_to_default? && default? }

  def self.starter_attributes
    {
      name: "Standard", default: true, tiers: STARTER_TIERS.map(&:dup),
      terms: <<~TERMS.strip
        Your seat is confirmed only after the organizer confirms it and your payment is received.
        Pay within 24 hours of confirmation, or the seat is offered to the next rider on the waitlist.
        Refunds follow the cancellation table above, counted from the ride's start time.
        If the organizer cancels the ride, you get a full refund. If the organizer postpones it, you can keep your seat or cancel with a full refund.
        Bring a valid driving licence, your bike's papers and insurance (if riding your own bike), and a helmet.
        Follow the ride leader's instructions and local traffic laws at all times.
      TERMS
    }
  end

  def self.default_policy
    find_by(default: true) || first || create!(starter_attributes)
  end

  # Percentage refunded if cancelled `hours` before the start.
  def self.refund_percent_for(tiers, hours)
    tier = Array(tiers).sort_by { |t| -t["hours_before"].to_i }.find { |t| hours >= t["hours_before"].to_i }
    tier ? tier["refund_percent"].to_i : 0
  end

  def refund_percent_for(hours)
    self.class.refund_percent_for(tiers, hours)
  end

  # What a rider agrees to, frozen on their request so later edits don't change their deal.
  def snapshot
    { "name" => name, "tiers" => sorted_tiers, "terms" => terms.to_s }
  end

  def sorted_tiers
    Array(tiers).map { |t| { "hours_before" => t["hours_before"].to_i, "refund_percent" => t["refund_percent"].to_i } }
                .sort_by { |t| -t["hours_before"] }
  end

  # Admin form: one line per tier, "48 100" = 48 hours or more before → 100 %.
  def tiers_text
    sorted_tiers.map { |t| "#{t['hours_before']} #{t['refund_percent']}" }.join("\n")
  end

  def tiers_text=(text)
    self.tiers = text.to_s.lines.filter_map do |line|
      hours, percent = line.scan(/\d+/).map(&:to_i)
      { "hours_before" => hours, "refund_percent" => percent } if hours && percent
    end
  end

  private
    def sort_tiers
      self.tiers = sorted_tiers
    end

    def tiers_make_sense
      list = Array(tiers)
      return errors.add(:tiers, "need at least one line") if list.empty?
      return errors.add(:tiers, "need a 0-hour line (what happens at the last minute)") unless list.any? { |t| t["hours_before"].to_i.zero? }
      if list.any? { |t| t["refund_percent"].to_i.negative? || t["refund_percent"].to_i > 100 || t["hours_before"].to_i.negative? }
        errors.add(:tiers, "must use hours of 0 or more and refunds between 0 and 100 %")
      end
      hours = list.map { |t| t["hours_before"].to_i }
      errors.add(:tiers, "can't repeat the same hours twice") if hours.uniq.size != hours.size
    end

    def keep_one_default
      self.class.where.not(id: id).update_all(default: false)
    end
end
