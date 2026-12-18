# Shared lookups for the crew page's actions.
module CrewAccess
  extend ActiveSupport::Concern

  private
    def set_crew
      @enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
      @me = @enquiry.member_for(Current.user)
    end

    def back_to_crew(anchor = nil, **flash)
      redirect_to crew_path(@enquiry.crew_token, anchor: anchor), status: :see_other, **flash
    end

    def require_lead
      back_to_crew(alert: t("crew.not_allowed")) unless @enquiry.lead?(Current.user) || Current.user.organizer?
    end

    def require_member
      back_to_crew(alert: t("crew.members_only")) unless @me || Current.user.organizer?
    end
end
