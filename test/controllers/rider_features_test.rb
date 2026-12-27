require "test_helper"

# Point-5 features: notifications, reviews with photos, profile, languages, installable app.
class RiderFeaturesTest < ActionDispatch::IntegrationTest
  def confirmed_on(ride, user)
    RideRequest.new(user: user, ride: ride, bike_choice: "own_bike", status: "confirmed",
                    decided_at: Time.current).tap { |r| r.save!(validate: false) }
  end

  def photo
    Rack::Test::UploadedFile.new(Rails.root.join("public/icon-192.png"), "image/png")
  end

  test "a request and its decision show up in the rider's notifications" do
    sign_in_as users(:alex)
    post ride_ride_requests_path(rides(:leh)), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    assert_equal "request_received", users(:alex).notifications.recent.first.kind
    assert users(:organizer).notifications.exists?(kind: "new_request")

    users(:alex).ride_requests.last.confirm!
    notification = users(:alex).notifications.recent.first
    assert_equal "payment_due", notification.kind # a paid ride: confirmation asks for payment
    assert_match "Manali to Leh", notification.title

    get notifications_path
    assert_response :success
    assert_match "pay to keep it: Manali to Leh", response.body

    get notification_path(notification)
    assert_redirected_to ride_requests_path
    assert notification.reload.read?

    patch read_all_notifications_path
    assert_equal 0, users(:alex).notifications.unread.count
  end

  test "notifications are written in the rider's language and delivered in the background" do
    users(:alex).update!(locale: "hi")
    assert_enqueued_with(job: NotificationDeliveryJob) do
      RideRequest.create!(user: users(:alex), ride: rides(:leh), bike_choice: "own_bike").confirm!
    end
    assert_match "सीट पक्की", users(:alex).notifications.recent.first.title
  end

  test "delivery without provider keys stays in-app and logs instead" do
    notification = users(:alex).notifications.create!(kind: "reminder", title: "Test", body: "Body", url: "/rides")
    users(:alex).update!(phone: "+919876543210", phone_channel: "whatsapp")
    NotificationChannels.deliver(notification.reload)
    assert_equal "in-app", notification.reload.delivered_via
  end

  test "changing a ride's start time notifies its riders" do
    RideRequest.create!(user: users(:sam), ride: rides(:leh), bike_choice: "own_bike")
    rides(:leh).update!(starts_at: 5.months.from_now)
    assert users(:sam).notifications.exists?(kind: "ride_changed")
  end

  test "confirmed riders can review a past ride with photos; others cannot" do
    confirmed_on(rides(:past), users(:alex))
    sign_in_as users(:alex)
    get ride_path(rides(:past))
    assert_match "How was the ride?", response.body

    post ride_reviews_path(rides(:past)),
         params: { review: { rating: 5, body: "Brilliant day out.", photos: [ photo ] } }
    assert_redirected_to ride_path(rides(:past), anchor: "reviews")
    review = Review.last
    assert_equal 1, review.photos.count

    get ride_path(rides(:past))
    assert_match "Brilliant day out.", response.body
    assert_select "img[src*='/rails/active_storage/']"

    get rides_path
    assert_match "Past rides and reviews", response.body

    delete session_path
    sign_in_as users(:sam)
    post ride_reviews_path(rides(:past)), params: { review: { rating: 1, body: "Not on it" } }
    assert_equal 1, Review.count
  end

  test "reviews reject non-image files" do
    confirmed_on(rides(:past), users(:alex))
    text_file = Rack::Test::UploadedFile.new(StringIO.new("hello"), "text/plain", original_filename: "notes.txt")
    review = Review.new(user: users(:alex), ride: rides(:past), rating: 4, body: "Ok", photos: [ text_file ])
    assert_not review.valid?
    assert_includes review.errors[:photos], "must be JPEG, PNG or WebP images"
  end

  test "profile saves phone channel, emergency contact and language" do
    sign_in_as users(:alex)
    get edit_profile_path
    assert_response :success

    patch profile_path, params: { user: { phone_channel: "whatsapp", phone: "" } }
    assert_response :unprocessable_entity

    patch profile_path, params: { user: { phone_channel: "whatsapp", phone: "+91 98765 43210",
                                          emergency_contact_name: "Priya", emergency_contact_phone: "+919812345678",
                                          locale: "de" } }
    assert_redirected_to edit_profile_path(locale: "de")
    alex = users(:alex).reload
    assert_equal "+919876543210", alex.phone
    assert_equal "de", alex.locale
  end

  test "the site switches to Hindi and German" do
    get rides_path(locale: "hi")
    assert_match "भारत और यूरोप में राइड्स", response.body
    assert_select "html[lang=hi]"

    get rides_path # remembered in a cookie
    assert_match "भारत और यूरोप में राइड्स", response.body

    get rides_path(locale: "de")
    assert_match "Touren in Indien &amp; Europa", response.body
  end

  test "the language menu offers Indian languages for India and European ones for Europe" do
    get rides_path(locale: "te")
    assert_select "html[lang=te]"
    assert_select ".language-menu summary", text: /TE/
    assert_select ".language-menu a[hreflang=hi]"
    assert_select ".language-menu a[hreflang=de]", count: 0

    get rides_path(region: "europe") # Telugu isn't offered in Europe → English
    assert_select "html[lang=en]"
    assert_select ".language-menu a[hreflang=fr]"
    assert_select ".language-menu a[hreflang=ta]", count: 0

    get rides_path(locale: "es")
    assert_select "html[lang=es]"
    assert_match "Rutas en India y Europa", response.body

    get rides_path(locale: "kn")
    assert_select "html[lang=kn]"
    assert_select ".language-menu a[hreflang=mr]"
  end

  test "Indian browsers start with the India language list" do
    get rides_path, headers: { "Accept-Language" => "en-IN,en;q=0.9" }
    assert_select "html[lang=en]"
    assert_select ".language-menu a[hreflang=hi]"
  end

  test "browser language is used when nothing was chosen" do
    get rides_path, headers: { "Accept-Language" => "de-DE,de;q=0.9" }
    assert_select "html[lang=de]"
  end

  test "installable app: manifest, service worker and offline page" do
    get pwa_manifest_path(format: :json)
    assert_response :success
    assert_equal "ThumpNation", JSON.parse(response.body)["name"]

    get "/service-worker.js"
    assert_response :success
    assert_match 'request.headers.has("range")', response.body # videos stream past the cache
    assert_match "tn-pages-v1", response.body

    get offline_path
    assert_response :success
    assert_select "link[rel=manifest]"
  end
end
