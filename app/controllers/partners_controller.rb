# Ride services directory, and the form businesses use to apply as partners.
class PartnersController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_partner_path, alert: t("services.too_many") }

  # Services along the way a rider is going: From, optional Via, To. Nothing is listed until a route is given.
  def index
    @kind = params[:kind].presence_in(Partner::KINDS)
    @from, @via, @to = %i[from via to].map { |key| params[key].to_s.squish.first(80) }
    @from_name, @to_name = PlaceLookup.display_name(@from), PlaceLookup.display_name(@to)
    @partners = []
    @counts = {}
    return if @from.blank? || @to.blank?

    names = [ @from, @via.presence, @to ].compact
    points = names.map { |name| PlaceLookup.find(name) }
    @missing = names.zip(points).filter_map { |name, point| name unless point }
    return if @missing.any?

    @route = points
    @route_km = Geo.path_km(points).round
    @corridor_km = (@route_km * 0.1).clamp(Partner::NEAR_ROUTE_KM, 50).round
    approved = Partner.approved.where(region: "india")

    along = approved.where.not(kind: "insurer").where.not(lat: nil).where.not(lng: nil).filter_map do |partner|
      off = Geo.km_to_path(partner.point, points)
      [ partner, off.round, Geo.km(points.first, partner.point).round ] if off <= @corridor_km
    end.sort_by(&:last)
    insurers = approved.where(kind: "insurer").order(:name).map { |partner| [ partner, nil, nil ] }

    found = along + insurers
    @counts = found.map { |partner, *| partner.kind }.tally
    @partners = @kind ? found.select { |partner, *| partner.kind == @kind } : found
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
