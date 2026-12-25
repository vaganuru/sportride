# The crew page behind the invite link. Anyone with the link can see the plan and who is
# coming; only the crew lead and organizers see safety details.
class CrewsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    @enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
    @members = @enquiry.crew_members.includes(:user).leads_first
    @me = @enquiry.member_for(Current.user)
    @private_details = @enquiry.sees_private_details?(Current.user)
    @insider = @me.present? || Current.user&.organizer?
    @lead = @enquiry.lead?(Current.user) || Current.user&.organizer?
    @dates = @enquiry.crew_date_options.includes(crew_date_votes: { crew_member: :user })
    if @insider
      @messages = @enquiry.crew_messages.crew_chat.in_order.includes(:user).last(100)
      @team_messages = @enquiry.crew_messages.team.in_order.includes(:user).last(100) if @lead
    end
  end
end
