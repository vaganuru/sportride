# Crew discussion: members and organizers post; everyone on the page sees it live.
class CrewMessagesController < ApplicationController
  include CrewAccess
  before_action :set_crew
  before_action :require_member

  rate_limit to: 20, within: 1.minute, only: :create, with: -> { head :too_many_requests }

  def create
    channel = params.dig(:crew_message, :channel).presence_in(CrewMessage::CHANNELS) || "crew"
    message = @enquiry.crew_messages.build(user: Current.user, body: params.dig(:crew_message, :body), channel: channel)
    anchor = channel == "team" ? "team" : "discussion"
    if message.save
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("#{channel}-message-form", partial: "crew_messages/form",
                                                    locals: { enquiry: @enquiry, channel: channel })
        end
        format.html { back_to_crew(anchor) }
      end
    else
      back_to_crew(anchor, alert: message.errors.full_messages.to_sentence)
    end
  end
end
