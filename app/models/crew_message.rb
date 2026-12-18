# Crew discussion ("who's bringing the tool kit?"). New messages appear live for everyone on the page.
class CrewMessage < ApplicationRecord
  belongs_to :group_enquiry
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }
  validates :body, presence: true, length: { maximum: 1000 }

  scope :in_order, -> { order(:created_at, :id) }

  after_create_commit -> { broadcast_append_to [ group_enquiry, :messages ], target: "crew-messages",
                                               partial: "crew_messages/message", locals: { message: self } }
end
