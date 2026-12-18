# Ride stories: every rider photo and testimony in one place, newest first.
class StoriesController < ApplicationController
  allow_unauthenticated_access
  PER_PAGE = 12

  def index
    @rides = Ride.where(id: Review.select(:ride_id)).order(starts_at: :desc)
    @ride = @rides.find_by(id: params[:ride]) if params[:ride].present?
    @page = [ params[:page].to_i, 1 ].max

    reviews = Review.recent.includes(:user, :ride, photos_attachments: :blob)
    reviews = reviews.where(ride: @ride) if @ride
    @total = reviews.count
    @reviews = reviews.limit(PER_PAGE * @page).to_a
    @photos = @reviews.flat_map { |review| review.photos.map { |photo| [ photo, review ] } }
    @more = @total > @reviews.size
  end
end
