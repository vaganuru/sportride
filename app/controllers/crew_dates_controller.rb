# Date poll: the lead offers start dates, every rider answers yes / maybe / no for each,
# and the lead chooses. Also the lead's "answer by" date.
class CrewDatesController < ApplicationController
  include CrewAccess
  before_action :set_crew
  before_action :require_lead, only: %i[create destroy choose deadline]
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
    option = @enquiry.crew_date_options.find(params[:id])
    @enquiry.update_columns(date_chosen_at: nil) if option == @enquiry.chosen_option
    option.destroy!
    back_to_crew("dates")
  end

  # Yes / maybe / no. Sending the same answer again clears it.
  def vote
    option = @enquiry.crew_date_options.find(params[:id])
    return back_to_crew("dates") unless @me

    answer = params[:answer].presence_in(CrewDateVote::ANSWERS) || "yes"
    vote = option.crew_date_votes.find_by(crew_member: @me)
    before = vote&.answer
    if vote && vote.answer == answer
      vote.destroy!
      after = nil
    elsif vote
      vote.update!(answer: answer)
      after = answer
    else
      option.crew_date_votes.create!(crew_member: @me, answer: answer)
      after = answer
    end
    @enquiry.rider_answer_changed!(@me, option.reload, before, after || "none")
    back_to_crew("dates", notice: after ? t("crew.answers.saved", date: l(option.starts_on), answer: t("crew.answers.#{after}_long")) : nil)
  end

  # Needs at least 2 riders saying yes. If the lead said no for this date, they decide first:
  # add another date, choose anyway (organise but not ride), or hand over the lead.
  def choose
    option = @enquiry.crew_date_options.includes(crew_date_votes: :crew_member).find(params[:id])
    if option.tally["yes"] < CrewDatePoll::MIN_RIDERS
      return back_to_crew("dates", alert: t("crew.answers.too_few", date: l(option.starts_on)))
    end

    lead_member = @enquiry.lead
    if lead_member && option.answer_for(lead_member) == "no" && params[:anyway] != "1" && @enquiry.lead?(Current.user)
      return redirect_to(crew_path(@enquiry.crew_token, lead_no: option.id, anchor: "dates"), status: :see_other)
    end

    @enquiry.choose_date!(option, by: Current.user)
    back_to_crew("dates", notice: t("crew.answers.chosen_notice", date: l(option.starts_on)))
  end

  def deadline
    date = Date.iso8601(params[:answer_by].to_s) rescue nil
    latest = @enquiry.crew_date_options.map(&:starts_on).min || 2.years.from_now.to_date
    if params[:answer_by].blank?
      @enquiry.update_columns(answer_by: nil, answer_reminder_sent_at: nil)
      back_to_crew("dates")
    elsif date && date >= Date.current && date <= latest
      @enquiry.update_columns(answer_by: date, answer_reminder_sent_at: nil)
      back_to_crew("dates", notice: t("crew.answers.answer_by_set", date: l(date)))
    else
      back_to_crew("dates", alert: t("crew.answers.answer_by_invalid"))
    end
  end
end
