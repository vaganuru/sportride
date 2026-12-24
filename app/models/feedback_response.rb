# What a tester thinks after trying ThumpNation. The feature questions follow the Kano method:
# each feature is asked twice ("if the app has it" / "if it doesn't"), and the pair of answers
# sorts it into wow, better-is-better, must-have, doesn't-matter or rather-not.
class FeedbackResponse < ApplicationRecord
  belongs_to :user, optional: true

  FEATURES = %w[route_map upi_payment emergency_once offline rental_gear private_rides
                insurance stories whatsapp_help own_language].freeze
  KANO_ANSWERS = %w[like expect neutral live_with dislike].freeze
  TASKS = %w[sign_up request_seat understand_status cancel].freeze
  TASK_ANSWERS = %w[easy some_trouble with_help could_not].freeze
  EXPERIENCES = %w[not_yet under_2 two_to_5 over_5].freeze
  GROUP_RIDES = %w[never few many organiser].freeze
  DEVICES = %w[phone computer both].freeze
  WOULD_BOOK = %w[yes maybe no].freeze

  # Standard Kano evaluation table: row = answer when the feature is there, column = when it isn't.
  # A = wow (attractive), O = better is better (performance), M = must-have, I = doesn't matter,
  # R = rather not (reverse), Q = contradictory answer.
  KANO_TABLE = [
    %w[Q A A A O],
    %w[R I I I M],
    %w[R I I I M],
    %w[R I I I M],
    %w[R R R R Q]
  ].freeze
  GROUPS = %w[A O M I R Q].freeze

  validates :experience, inclusion: { in: EXPERIENCES }
  validates :group_rides, inclusion: { in: GROUP_RIDES }
  validates :device, inclusion: { in: DEVICES }
  validates :would_book, inclusion: { in: WOULD_BOOK }
  validates :favourite, inclusion: { in: FEATURES }
  validates :ease, inclusion: { in: 1..5 }
  validates :recommend, inclusion: { in: 0..10 }
  validates :bike, length: { maximum: 60 }
  validates :comment_confusing, :comment_missing, :comment_other, length: { maximum: 2000 }
  validate :every_task_and_feature_answered

  before_validation :tidy

  def kano_group(feature)
    with = KANO_ANSWERS.index(kano_with[feature])
    without = KANO_ANSWERS.index(kano_without[feature])
    KANO_TABLE[with][without] if with && without
  end

  # Per feature: counts per group, the winning group, and the Better / Worse scores.
  def self.kano_results(scope = all)
    responses = scope.to_a
    FEATURES.map do |feature|
      counts = GROUPS.index_with(0)
      responses.each { |response| (group = response.kano_group(feature)) && counts[group] += 1 }
      base = counts.values_at("A", "O", "M", "I").sum
      result = counts.values.sum.zero? ? nil : %w[A O M I R].max_by { |g| [ counts[g], -%w[M O A I R].index(g) ] }
      { feature: feature, counts: counts, total: counts.values.sum, result: result,
        better: base.zero? ? 0.0 : ((counts["A"] + counts["O"]).to_f / base).round(2),
        worse: base.zero? ? 0.0 : (-(counts["O"] + counts["M"]).to_f / base).round(2) }
    end
  end

  private
    def tidy
      self.bike = bike.to_s.squish.presence
      self.tasks = (tasks || {}).to_h.slice(*TASKS).select { |_, v| v.in?(TASK_ANSWERS) }
      self.kano_with = (kano_with || {}).to_h.slice(*FEATURES).select { |_, v| v.in?(KANO_ANSWERS) }
      self.kano_without = (kano_without || {}).to_h.slice(*FEATURES).select { |_, v| v.in?(KANO_ANSWERS) }
      self.never_use = Array(never_use).map(&:to_s) & FEATURES
      %i[comment_confusing comment_missing comment_other].each { |field| self[field] = self[field].to_s.strip.presence }
    end

    def every_task_and_feature_answered
      errors.add(:tasks, :blank) unless tasks.keys.sort == TASKS.sort
      errors.add(:kano_with, :blank) unless kano_with.keys.sort == FEATURES.sort
      errors.add(:kano_without, :blank) unless kano_without.keys.sort == FEATURES.sort
    end
end
