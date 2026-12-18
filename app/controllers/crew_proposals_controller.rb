# The crew lead accepts the organizer's proposal: it becomes a private ride for the crew to book.
class CrewProposalsController < ApplicationController
  include CrewAccess
  before_action :set_crew
  before_action :require_lead

  def accept
    return back_to_crew("proposal") unless @enquiry.proposed?

    ride = @enquiry.accept_proposal!
    redirect_to ride_path(ride), notice: t("crew.proposal.accepted"), status: :see_other
  end
end
