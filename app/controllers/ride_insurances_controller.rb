# The insurance step on My rides: name a nominee for included group cover,
# or add your own policy for rides where riders bring their own.
class RideInsurancesController < ApplicationController
  before_action :set_ride_request

  def edit
  end

  def update
    attrs = insurance_params
    @ride_request.insurance_policy.attach(attrs.delete(:insurance_policy)) if attrs[:insurance_policy].present?
    if @ride_request.save_insurance(attrs.except(:insurance_policy))
      redirect_to ride_requests_path, notice: t("insurance.saved")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_ride_request
      @ride_request = Current.user.ride_requests.includes(:ride).find(params[:ride_request_id])
      redirect_to ride_requests_path unless @ride_request.insurance_needed? || @ride_request.insurance_ready?
    end

    def insurance_params
      params.expect(ride_request: %i[insurance_nominee_name insurance_nominee_relation own_insurer own_policy_number
                                     own_policy_covers_riding insurance_policy])
    end
end
