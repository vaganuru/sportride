# Ride services directory, and the form businesses use to apply as partners.
class PartnersController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_partner_path, alert: t("services.too_many") }

  def index
    @kind = params[:kind].presence_in(Partner::KINDS)
    @partners = Partner.approved.where(region: "india").of_kind(@kind).by_kind
    @counts = Partner.approved.where(region: "india").group(:kind).count
  end

  def new
    @partner = Partner.new(kind: params[:kind].presence_in(Partner::KINDS) || "stay", region: "india")
  end

  def create
    @partner = Partner.new(partner_params.merge(region: "india", status: "applied", demo: false))
    @partner.errors.add(:base, t("captcha.failed")) unless captcha_passed?
    if @partner.errors.none? && @partner.save
      redirect_to partners_path, notice: t("services.applied")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def partner_params
      params.expect(partner: %i[kind name city state lat lng contact_name phone email website description price_note hours])
    end
end
