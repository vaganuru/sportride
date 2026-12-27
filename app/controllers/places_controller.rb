# Town suggestions for the town boxes: GET /places?q=ka → up to 10 towns as JSON.
class PlacesController < ApplicationController
  allow_unauthenticated_access

  def index
    expires_in 1.day, public: true
    render json: PlaceLookup.suggestions_for(params[:q].to_s.first(60))
  end
end
