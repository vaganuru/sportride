module Admin
  # Partner businesses: review applications, approve or reject, and keep details up to date.
  class PartnersController < BaseController
    before_action :set_partner, only: %i[edit update destroy approve reject]

    def index
      @status = params[:status].presence_in(Partner::STATUSES)
      @partners = Partner.by_kind
      @partners = @partners.where(status: @status) if @status
      @counts = Partner.group(:status).count
    end

    def new
      @partner = Partner.new(kind: "stay", region: "india", status: "approved")
    end

    def create
      @partner = Partner.new(partner_params)
      @partner.approved_at = Time.current if @partner.approved?
      if @partner.save
        redirect_to admin_partners_path, notice: "#{@partner.name} added."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @partner.update(partner_params)
        redirect_to admin_partners_path, notice: "#{@partner.name} updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @partner.destroy!
      redirect_to admin_partners_path, notice: "#{@partner.name} removed.", status: :see_other
    end

    def approve
      @partner.approve!
      redirect_back_or_to admin_partners_path, notice: "#{@partner.name} approved. It now shows on the services page."
    end

    def reject
      @partner.reject!
      redirect_back_or_to admin_partners_path, notice: "#{@partner.name} rejected."
    end

    private
      def set_partner
        @partner = Partner.find(params[:id])
      end

      def partner_params
        params.expect(partner: %i[kind name city state region lat lng contact_name phone email website description
                                  price_note hours status])
      end
  end
end
