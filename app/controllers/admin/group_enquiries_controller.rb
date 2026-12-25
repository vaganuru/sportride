module Admin
  class GroupEnquiriesController < BaseController
    def index
      @status = params[:status].presence_in(GroupEnquiry::STATUSES)
      enquiries = GroupEnquiry.recent.includes(:crew_members, :ride, crew_date_options: :crew_date_votes)
      @enquiries = @status ? enquiries.where(status: @status) : enquiries.open
    end

    # One request with its conversation: crews ask questions here and organisers answer live.
    def show
      @enquiry = GroupEnquiry.includes(crew_members: :user).find(params[:id])
      @team_messages = @enquiry.crew_messages.team.in_order.includes(:user).last(200)
    end

    def update
      enquiry = GroupEnquiry.find(params[:id])
      enquiry.update!(status: params.expect(group_enquiry: [ :status ])[:status].presence_in(GroupEnquiry::STATUSES) || enquiry.status)
      respond_to do |format|
        # Changed from the list: swap just that status box, showing "Saved".
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(helpers.dom_id(enquiry, :status), partial: "admin/group_enquiries/status",
                                                    locals: { enquiry: enquiry, saved: true })
        end
        format.html { redirect_to admin_group_enquiries_path, notice: "#{enquiry.name}: marked #{enquiry.status}.", status: :see_other }
      end
    end

    # Send or revise the plan and price for a private ride; the crew is told.
    def proposal
      enquiry = GroupEnquiry.find(params[:id])
      attrs = params.expect(group_enquiry: %i[proposal_destination proposal_route proposal_itinerary proposal_includes
                                              proposal_price proposal_note])
      if enquiry.send_proposal!(attrs)
        redirect_to admin_group_enquiries_path, notice: "Proposal sent to #{enquiry.name}'s crew.", status: :see_other
      else
        redirect_to admin_group_enquiries_path, alert: "Proposal not sent: #{enquiry.errors.full_messages.to_sentence}", status: :see_other
      end
    end
  end
end
