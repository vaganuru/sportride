module Admin
  class CancellationPoliciesController < BaseController
    before_action :set_policy, only: %i[edit update destroy]

    def index
      @policies = CancellationPolicy.order(default: :desc, name: :asc)
    end

    def new
      @policy = CancellationPolicy.new(CancellationPolicy.starter_attributes.merge(name: "", default: false))
    end

    def create
      @policy = CancellationPolicy.new(policy_params)
      if @policy.save
        redirect_to admin_cancellation_policies_path, notice: "Policy “#{@policy.name}” created."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit; end

    def update
      if @policy.update(policy_params)
        redirect_to admin_cancellation_policies_path, notice: "Policy “#{@policy.name}” saved. New bookings use it; existing bookings keep the rules they agreed to."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @policy.default?
        redirect_to admin_cancellation_policies_path, alert: "Make another policy the default before deleting this one."
      else
        @policy.destroy
        redirect_to admin_cancellation_policies_path, notice: "Policy deleted. Its rides now use the default policy.", status: :see_other
      end
    end

    private
      def set_policy
        @policy = CancellationPolicy.find(params[:id])
      end

      def policy_params
        params.expect(cancellation_policy: %i[name tiers_text terms default])
      end
  end
end
