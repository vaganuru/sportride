# The crew page behind the invite link. Anyone with the link can see the plan and who is
# coming; only the crew lead and organizers see safety details.
class CrewsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    @enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
    @members = @enquiry.crew_members.includes(:user).leads_first
    @me = @enquiry.member_for(Current.user)
    @private_details = @enquiry.sees_private_details?(Current.user)
  end
end
