class CrewDateVote < ApplicationRecord
  belongs_to :crew_date_option
  belongs_to :crew_member

  validates :crew_member_id, uniqueness: { scope: :crew_date_option_id }
end
