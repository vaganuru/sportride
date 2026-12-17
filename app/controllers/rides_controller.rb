class RidesController < ApplicationController
  allow_unauthenticated_access

  def index
    @season = params[:season].presence_in(Ride.seasons.keys)
    @rides = Ride.published.upcoming
    @rides = @rides.where(season: @season) if @season
  end

  def show
    @ride = Ride.published.find(params[:id])
    @my_request = Current.user&.ride_requests&.find_by(ride: @ride)
  end

  # JSON consumed by the React booking widget.
  def availability
    ride = Ride.published.find(params[:id])
    render json: ride.availability_payload
  end
end
