# Crew discussion: members and organizers post; everyone on the page sees it live.
class CrewMessagesController < ApplicationController
  include CrewAccess
  before_action :set_crew
  before_action :require_member

  rate_limit to: 20, within: 1.minute, only: :create, with: -> { head :too_many_requests }

  def create
    message = @enquiry.crew_messages.build(user: Current.user, body: params.dig(:crew_message, :body))
    if message.save
      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.replace("crew-message-form", partial: "crew_messages/form", locals: { enquiry: @enquiry }) }
        format.html { back_to_crew("discussion") }
      end
    else
      back_to_crew("discussion", alert: message.errors.full_messages.to_sentence)
    end
  end
end
