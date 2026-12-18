class ReviewsController < ApplicationController
  before_action :set_ride

  def create
    @review = @ride.reviews.build(review_params.merge(user: Current.user))
    if @review.save
      redirect_to ride_path(@ride, anchor: "reviews"), notice: t("reviews.thanks")
    else
      redirect_to ride_path(@ride, anchor: "reviews"), alert: @review.errors.full_messages.to_sentence
    end
  end

  def destroy
    Current.user.reviews.where(ride: @ride).find(params[:id]).destroy
    redirect_to ride_path(@ride, anchor: "reviews"), notice: t("reviews.deleted"), status: :see_other
  end

  private
    def set_ride
      @ride = Ride.published.find(params[:ride_id])
    end

    def review_params
      params.expect(review: [ :rating, :body, photos: [] ])
    end
end
