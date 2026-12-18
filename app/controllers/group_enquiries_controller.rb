# "Already have a crew? Bring them." — private group ride requests.
class GroupEnquiriesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_group_enquiry_path, alert: t("group_enquiries.too_many") }

  def new
    @enquiry = GroupEnquiry.new(name: Current.user&.name, email: Current.user&.email_address,
                                phone: Current.user&.phone, group_size: 6, region: "india")
  end

  def create
    @enquiry = GroupEnquiry.new(enquiry_params.merge(user: Current.user))
    @enquiry.errors.add(:base, t("captcha.failed")) unless captcha_passed?
    if @enquiry.errors.empty? && @enquiry.save
      redirect_to root_path, notice: t("group_enquiries.thanks")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def enquiry_params
      params.expect(group_enquiry: %i[name email phone group_size preferred_month route_idea region])
    end
end
