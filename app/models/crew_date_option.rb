# A date the crew lead puts to the crew ("Which start date works?"). Every rider answers
# yes, maybe or no; the lead chooses.
class CrewDateOption < ApplicationRecord
  MAX_PER_CREW = 4

  belongs_to :group_enquiry
  has_many :crew_date_votes, dependent: :destroy
  has_many :voters, through: :crew_date_votes, source: :crew_member

  validates :starts_on, presence: true, uniqueness: { scope: :group_enquiry_id }
  validate :ahead_and_not_too_many, on: :create

  scope :in_order, -> { order(:starts_on) }

  def answer_for(member)
    member && crew_date_votes.find { |vote| vote.crew_member_id == member.id }&.answer
  end

  def voted_by?(member)
    answer_for(member).present?
  end

  # { "yes" => 3, "maybe" => 1, "no" => 0 }
  def tally
    counts = crew_date_votes.map(&:answer).tally
    CrewDateVote::ANSWERS.index_with { |answer| counts[answer].to_i }
  end

  def members_answering(answer)
    crew_date_votes.select { |vote| vote.answer == answer }.map(&:crew_member)
  end

  private
    def ahead_and_not_too_many
      errors.add(:starts_on, :in_the_past) if starts_on && starts_on < Date.current
      errors.add(:starts_on, :too_far) if starts_on && starts_on > 2.years.from_now.to_date
      errors.add(:base, :too_many_dates) if group_enquiry && group_enquiry.crew_date_options.count >= MAX_PER_CREW
    end
end
