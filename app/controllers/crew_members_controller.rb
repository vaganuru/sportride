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

  # The crew lead (or an organizer) removes someone.
  def remove
    unless @enquiry.lead?(Current.user) || Current.user.organizer?
      return redirect_to(crew_path(@enquiry.crew_token), alert: t("crew.not_allowed"))
    end

    member = @enquiry.crew_members.find(params[:id])
    if member.lead?
      redirect_to crew_path(@enquiry.crew_token), alert: t("crew.lead_cannot_leave"), status: :see_other
    else
      member.destroy!
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.removed", name: member.user.name), status: :see_other
    end
  end

  private
    def set_enquiry
      @enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
    end

    def set_membership
      @member = @enquiry.member_for(Current.user) or redirect_to(new_crew_membership_path(@enquiry.crew_token))
    end

    def member_params
      params.expect(crew_member: %i[bike_model bike_not_listed experience pillion needs_rental emergency_name emergency_phone blood_group])
    end
end
