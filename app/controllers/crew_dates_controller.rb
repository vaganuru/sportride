# Date poll: the lead offers start dates, the crew ticks the ones they can make,
# and the lead picks the winner.
class CrewDatesController < ApplicationController
  include CrewAccess
  before_action :set_crew
  before_action :require_lead, only: %i[create destroy choose]
  before_action :require_member, only: :vote

  def create
    option = @enquiry.crew_date_options.build(starts_on: params.dig(:crew_date_option, :starts_on))
    if option.save
      back_to_crew("dates", notice: t("crew.poll.added", date: l(option.starts_on)))
    else
      back_to_crew("dates", alert: option.errors.full_messages.to_sentence)
    end
  end

  def destroy
    @enquiry.crew_date_options.find(params[:id]).destroy!
    back_to_crew("dates")
  end

  def vote
    option = @enquiry.crew_date_options.find(params[:id])
    return back_to_crew("dates") unless @me

    vote = option.crew_date_votes.find_by(crew_member: @me)
    vote ? vote.destroy! : option.crew_date_votes.create!(crew_member: @me)
    back_to_crew("dates")
  end

  def choose
    option = @enquiry.crew_date_options.find(params[:id])
    @enquiry.update_columns(preferred_date: option.starts_on, updated_at: Time.current)
    back_to_crew("dates", notice: t("crew.poll.chosen", date: l(option.starts_on)))
  end
end
