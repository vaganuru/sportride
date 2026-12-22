module Admin
  class RidesController < BaseController
    before_action :set_ride, only: %i[show edit update destroy postpone cancel_ride announce]

    def index
      @rides = Ride.order(:starts_at)
    end

    def show
      redirect_to admin_ride_ride_requests_path(@ride)
    end

    def new
      @ride = Ride.new(starts_at: 1.month.from_now.change(hour: 9), capacity: 8, season: "spring", region: "india", currency: "INR")
    end

    def create
      @ride = Ride.new(ride_params)
      if @ride.save
        redirect_to admin_rides_path, notice: saved_notice("saved")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @ride.update(ride_params)
        redirect_to admin_rides_path, notice: saved_notice("updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @ride.destroy
      redirect_to admin_rides_path, notice: "Ride deleted.", status: :see_other
    end

    # One click from the rides list: make a draft visible to riders.
    def announce
      @ride.update!(status: "announced")
      redirect_to admin_rides_path, notice: "“#{@ride.title}” is announced. Riders can see it now.", status: :see_other
    end

    # Move the ride to a new start; riders may keep their seat or cancel with a full refund.
    def postpone
      new_start = Time.zone.parse(params[:new_starts_at].to_s) rescue nil
      if @ride.postpone!(new_start, params[:reason])
        redirect_to admin_ride_ride_requests_path(@ride), notice: "Ride postponed to #{I18n.l(@ride.starts_at, format: :ride)}. Riders were told.", status: :see_other
      else
        redirect_to edit_admin_ride_path(@ride), alert: "Choose a new start date and time in the future.", status: :see_other
      end
    end

    # Cancel the whole ride: riders are told with the reason; everyone who paid is due a full refund.
    def cancel_ride
      if params[:reason].to_s.strip.blank?
        redirect_to edit_admin_ride_path(@ride), alert: "Give a reason: riders see it in their message.", status: :see_other
      else
        @ride.cancel_ride!(params[:reason])
        redirect_to admin_ride_ride_requests_path(@ride), notice: "Ride cancelled. Riders were told; refunds due are listed below.", status: :see_other
      end
    end

    private
    def saved_notice(verb)
      reason = @ride.hidden_reason
      reason ? "Ride “#{@ride.title}” #{verb}, but riders can't see it yet. #{reason}." : "Ride “#{@ride.title}” #{verb}. Riders can see it on the Rides page."
    end

      def set_ride
        @ride = Ride.find(params[:id])
      end

      def ride_params
        params.expect(ride: %i[title origin destination starts_at season route_description
                               capacity price status region currency inclusions cover_photo
                               exclusions itinerary payment_link payment_upi_id cancellation_policy_id
                               origin_lat origin_lng destination_lat destination_lng route_points_json
                               insurance_mode insurer_id insurance_sum_insured insurance_covers])
      end
  end
end
