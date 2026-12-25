# One rider's answer for one offered date: yes, maybe or no.
class CrewDateVote < ApplicationRecord
  ANSWERS = %w[yes maybe no].freeze

  belongs_to :crew_date_option
  belongs_to :crew_member

  validates :crew_member_id, uniqueness: { scope: :crew_date_option_id }
  validates :answer, inclusion: { in: ANSWERS }
end
