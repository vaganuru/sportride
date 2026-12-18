module Admin
  class GroupEnquiriesController < BaseController
    def index
      @status = params[:status].presence_in(GroupEnquiry::STATUSES)
      enquiries = GroupEnquiry.recent.includes(:crew_members)
      @enquiries = @status ? enquiries.where(status: @status) : enquiries.open
    end

    def update
      enquiry = GroupEnquiry.find(params[:id])
      enquiry.update!(status: params.expect(group_enquiry: [ :status ])[:status].presence_in(GroupEnquiry::STATUSES) || enquiry.status)
      redirect_to admin_group_enquiries_path, notice: "#{enquiry.name}: marked #{enquiry.status}.", status: :see_other
    end
  end
end
