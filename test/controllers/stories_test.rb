require "test_helper"

class StoriesTest < ActionDispatch::IntegrationTest
  def confirmed_on(ride, user)
    RideRequest.new(user: user, ride: ride, bike_choice: "own_bike", status: "confirmed",
                    decided_at: Time.current).tap { |r| r.save!(validate: false) }
  end

  def photo
    Rack::Test::UploadedFile.new(Rails.root.join("public/icon-192.png"), "image/png")
  end

  test "after the ride: invite, share prompt on My rides, then the story shows on the stories page" do
    ride = rides(:past)
    request = confirmed_on(ride, users(:alex))

    get stories_path
    assert_response :success
    assert_match "No ride stories yet", response.body

    # The hourly job asks once
    assert request.send_review_invite!
    assert users(:alex).notifications.exists?(kind: "review_invite")
    assert_not_nil request.reload.review_invited_at
    assert_not_includes RideRequest.due_for_review_invite, request

    sign_in_as users(:alex)
    get ride_requests_path
    assert_select "a[href='#{ride_path(ride, anchor: 'reviews')}']", text: "Share your ride story"

    post ride_reviews_path(ride), params: { review: { rating: 5, body: "Alpine passes in the sun.", photos: [ photo ] } }
    get ride_requests_path
    assert_select "a[href='#{stories_path(ride: ride.id)}']"

    delete session_path
    get stories_path
    assert_match "Alpine passes in the sun.", response.body
    assert_select "img[src*='/rails/active_storage/']"
    assert_match Date.current.strftime("%d-%m-%Y"), response.body

    get stories_path(ride: ride.id)
    assert_match "Alpine passes in the sun.", response.body

    get root_path
    assert_select "a[href='#{stories_path}']"
  end

  test "rides that haven't happened don't get story invites" do
    request = confirmed_on(rides(:leh), users(:sam))
    assert_not request.send_review_invite!
    assert_not users(:sam).notifications.exists?(kind: "review_invite")
  end
end
