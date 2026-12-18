# A date the crew lead puts to a vote ("Which start date works?").
class CrewDateOption < ApplicationRecord
  MAX_PER_CREW = 4

  belongs_to :group_enquiry
  has_many :crew_date_votes, dependent: :destroy
  has_many :voters, through: :crew_date_votes, source: :crew_member

  validates :starts_on, presence: true, uniqueness: { scope: :group_enquiry_id }
  validate :ahead_and_not_too_many, on: :create

  scope :in_order, -> { order(:starts_on) }

  def voted_by?(member)
    member && crew_date_votes.any? { |vote| vote.crew_member_id == member.id }
  end

  private
    def ahead_and_not_too_many
      errors.add(:starts_on, :in_the_past) if starts_on && starts_on < Date.current
      errors.add(:starts_on, :too_far) if starts_on && starts_on > 2.years.from_now.to_date
      errors.add(:base, :too_many_dates) if group_enquiry && group_enquiry.crew_date_options.count >= MAX_PER_CREW
    end
end
