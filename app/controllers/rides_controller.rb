class RidesController < ApplicationController
  allow_unauthenticated_access

  def index
    @season = params[:season].presence_in(Ride.seasons.keys)
    @region = params[:region].presence_in(Ride.regions.keys)
    @near = near_point
    if @near
      # How precise the browser's fix was (metres), or the place the rider typed. Display only, never stored.
      @near_accuracy = Integer(params[:acc], exception: false)&.clamp(1, 1_000_000)
      @near_place = params[:place].to_s.squish.first(80).presence
    end

    rides = Ride.published.listed.upcoming
    rides = rides.where(season: @season) if @season
    rides = rides.where(region: @region) if @region
    @rides = rides.to_a
    @past_rides = Ride.published.listed.past.where(status: "announced").includes(:reviews).limit(6)

    if @near
      # Rides near me: nearest start points first; rides without a map location last.
      @rides = @rides.sort_by { |ride| ride.distance_km_from(*@near) || Float::INFINITY }
    end
  end

  def show
    @ride = Ride.published.find(params[:id])
    @my_request = Current.user&.ride_requests&.find_by(ride: @ride)
    @reviews = @ride.reviews.recent.includes(:user, photos_attachments: :blob)
    @can_review = Review.allowed?(Current.user, @ride)
  end

  # JSON consumed by the React booking widget.
  def availability
    ride = Ride.published.find(params[:id])
    render json: ride.availability_payload
  end

  private
    # Browser location sent by the "Rides near me" button; never stored.
    def near_point
      lat = Float(params[:lat], exception: false)
      lng = Float(params[:lng], exception: false)
      [ lat, lng ] if Geo.valid_point?(lat, lng)
    end
end
