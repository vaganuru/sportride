# "Already have a crew? Bring them." — private group ride requests.
# Sending one needs a (free) account: the sender becomes the crew lead and gets a crew page
# with an invite link for the rest of the group.
class GroupEnquiriesController < ApplicationController
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_group_enquiry_path, alert: t("group_enquiries.too_many") }

  def new
    @enquiry = GroupEnquiry.new(phone: Current.user.phone, group_size: 6, days: 3, riding_style: "mixed",
                                region: User.region_for_locale(I18n.locale) || "india")
  end

  def create
    @enquiry = GroupEnquiry.new(enquiry_params.merge(user: Current.user, name: Current.user.name,
                                                     email: Current.user.email_address))
    if @enquiry.save
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def enquiry_params
      params.expect(group_enquiry: %i[phone group_size pillions rental_bikes preferred_date days flexible_dates
                                      start_city start_lat start_lng region riding_style budget_band stay route_idea])
    end
end
