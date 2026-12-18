module Admin
  class RidesController < BaseController
    before_action :set_ride, only: %i[show edit update destroy]

    def index
      @rides = Ride.order(:starts_at)
    end

    def show
      redirect_to admin_ride_ride_requests_path(@ride)
    end

    def new
      @ride = Ride.new(starts_at: 1.month.from_now.change(hour: 9), capacity: 8, season: "spring")
    end

    def create
      @ride = Ride.new(ride_params)
      if @ride.save
        redirect_to admin_rides_path, notice: "Ride “#{@ride.title}” saved."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @ride.update(ride_params)
        redirect_to admin_rides_path, notice: "Ride “#{@ride.title}” updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @ride.destroy
      redirect_to admin_rides_path, notice: "Ride deleted.", status: :see_other
    end

    private
      def set_ride
        @ride = Ride.find(params[:id])
      end

      def ride_params
        params.expect(ride: %i[title origin destination starts_at season route_description
                               capacity price status region currency inclusions cover_photo
                               origin_lat origin_lng destination_lat destination_lng route_points_json])
      end
  end
end
