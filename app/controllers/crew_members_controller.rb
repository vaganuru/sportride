# Joining a crew (from the invite link), changing your answers, leaving,
# and the crew lead removing someone.
class CrewMembersController < ApplicationController
  before_action :set_enquiry
  before_action :set_membership, only: %i[edit update destroy]

  def new
    return redirect_to(edit_crew_membership_path(@enquiry.crew_token)) if @enquiry.member_for(Current.user)
    return redirect_to(crew_path(@enquiry.crew_token), alert: t("crew.closed")) unless @enquiry.open_for_joining?

    @member = @enquiry.crew_members.build(user: Current.user).prefill_from_profile
  end

  def create
    return redirect_to(crew_path(@enquiry.crew_token), alert: t("crew.closed")) unless @enquiry.open_for_joining?

    @member = @enquiry.crew_members.build(member_params.merge(user: Current.user, role: "member", answering: true))
    if @member.save
      # Joining after the date is chosen means saying "I can make it" for that date.
      @enquiry.chosen_option&.crew_date_votes&.create!(crew_member: @member, answer: "yes")
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.joined")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @member.prefill_from_profile
  end

  def update
    if @member.update(member_params.merge(answering: true))
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.saved")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # Leave the crew (the lead can't leave their own request).
  def destroy
    if @member.lead?
      redirect_to crew_path(@enquiry.crew_token), alert: t("crew.lead_cannot_leave")
    else
      @member.destroy!
      redirect_to ride_requests_path, notice: t("crew.left"), status: :see_other
    end
  end

  # The lead reminds someone who hasn't answered the dates (once every 12 hours).
  def nudge
    return unless lead_or_organizer!

    member = @enquiry.crew_members.find(params[:id])
    dates = @enquiry.missing_answers[member]
    if dates.blank?
      redirect_to crew_path(@enquiry.crew_token, anchor: "dates"), status: :see_other
    elsif member.nudged_at && member.nudged_at > CrewDatePoll::NUDGE_EVERY.ago
      redirect_to crew_path(@enquiry.crew_token, anchor: "dates"), status: :see_other,
                  alert: t("crew.answers.nudged", time: helpers.time_ago_in_words(member.nudged_at))
    else
      Notifier.crew_date_nudge(member.user, @enquiry, dates)
      member.update_columns(nudged_at: Time.current)
      redirect_to crew_path(@enquiry.crew_token, anchor: "dates"), status: :see_other,
                  notice: t("crew.answers.nudge_sent", name: member.user.first_name)
    end
  end

  # The lead hands the crew to another member, optionally choosing a date at the same time
  # (the date the old lead can't make).
  def make_lead
    return unless lead_or_organizer!

    member = @enquiry.crew_members.find(params[:member_id])
    return redirect_to(crew_path(@enquiry.crew_token), status: :see_other) if member.lead?

    option = @enquiry.crew_date_options.find_by(id: params[:choose])
    if option && option.tally["yes"] < CrewDatePoll::MIN_RIDERS
      return redirect_to(crew_path(@enquiry.crew_token, anchor: "dates"), status: :see_other,
                         alert: t("crew.answers.too_few", date: l(option.starts_on)))
    end
    by = Current.user
    @enquiry.choose_date!(option, by: by) if option
    @enquiry.hand_over_lead!(member, by: by)
    redirect_to crew_path(@enquiry.crew_token), status: :see_other, notice: t("crew.answers.lead_handed", name: member.user.name)
  end

  # The crew lead (or an organizer) removes someone.
  def remove
    return unless lead_or_organizer!

    member = @enquiry.crew_members.find(params[:id])
    if member.lead?
      redirect_to crew_path(@enquiry.crew_token), alert: t("crew.lead_cannot_leave"), status: :see_other
    else
      member.destroy!
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.removed", name: member.user.name), status: :see_other
    end
  end

  private
    def lead_or_organizer!
      return true if @enquiry.lead?(Current.user) || Current.user.organizer?

      redirect_to crew_path(@enquiry.crew_token), alert: t("crew.not_allowed"), status: :see_other
      false
    end

    def set_enquiry
      @enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
    end

    def set_membership
      @member = @enquiry.member_for(Current.user) or redirect_to(new_crew_membership_path(@enquiry.crew_token))
    end

    def member_params
      params.expect(crew_member: %i[bike_model bike_not_listed experience pillion needs_rental emergency_name emergency_phone blood_group confirms_date])
    end
end
