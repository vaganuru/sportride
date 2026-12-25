# Messages on a crew page. Two channels:
#   crew → the crew's own chat ("who's bringing the tool kit?")
#   team → the conversation between the crew and the ThumpNation organisers (questions about the plan,
#          the price, changes to the request). Organisers see and answer it from the admin console.
# New messages appear live for everyone on the page, and the other side is notified.
class CrewMessage < ApplicationRecord
  CHANNELS = %w[crew team].freeze

  belongs_to :group_enquiry
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }
  validates :body, presence: true, length: { maximum: 2000 }
  validates :channel, inclusion: { in: CHANNELS }

  scope :in_order, -> { order(:created_at, :id) }
  scope :crew_chat, -> { where(channel: "crew") }
  scope :team, -> { where(channel: "team") }

  after_create_commit :broadcast_message
  after_create_commit :tell_the_other_side, if: :team?

  def team?
    channel == "team"
  end

  def from_team?
    user.organizer?
  end

  private
    def broadcast_message
      if team?
        broadcast_append_to [ group_enquiry, :team_messages ], target: "team-messages",
                            partial: "crew_messages/message", locals: { message: self }
      else
        broadcast_append_to [ group_enquiry, :messages ], target: "crew-messages",
                            partial: "crew_messages/message", locals: { message: self }
      end
    end

    # Organiser wrote → the lead and every crew member hear about it.
    # A rider wrote → every organiser hears about it, with a pop-up in the admin console.
    def tell_the_other_side
      if from_team?
        riders = [ group_enquiry.user, *group_enquiry.crew_members.includes(:user).map(&:user) ].compact.uniq
        riders.reject { |rider| rider == user }.each { |rider| Notifier.crew_team_reply(rider, self) }
      else
        User.where(role: "organizer").find_each { |organizer| Notifier.crew_team_message(organizer, self) }
        broadcast_append_to :admin_requests, target: "admin-toasts",
                            partial: "admin/group_enquiries/message_toast", locals: { message: self }
      end
    end
end
