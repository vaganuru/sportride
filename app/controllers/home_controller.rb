# The homepage: answers "what is this, is it for me, why pay, what next" in the first screen.
class HomeController < ApplicationController
  allow_unauthenticated_access

  def show
    upcoming = Ride.published.listed.upcoming.where(status: "announced").with_attached_cover_photo
    # India launches first: lead with India rides, fall back to any upcoming ride.
    @rides = upcoming.where(region: "india").limit(2).to_a
    @rides = upcoming.limit(2).to_a if @rides.empty?
    @reviews = Review.recent.includes(:user, :ride, photos_attachments: :blob).limit(3)
    @hero_video = ENV["HERO_VIDEO_URL"].presence
    @hero_image = ENV["HERO_IMAGE_URL"].presence ||
                  (@rides.find { |ride| ride.cover_photo.attached? }&.then { |ride| rails_blob_path(ride.cover_photo, disposition: "inline") })
  end
end
