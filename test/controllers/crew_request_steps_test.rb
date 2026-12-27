require "test_helper"

class CrewRequestStepsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                 preferred_date: Date.current + 2.months, days: 3, start_city: "Hyderabad",
                                 riding_style: "mixed", region: "india")
  end

  test "the request form comes in five steps with Next and Back" do
    sign_in_as users(:alex)
    get new_group_enquiry_path
    assert_select "form[data-controller~='wizard']"
    assert_select "[data-wizard-target='step']", 5
    assert_select "button[data-action='wizard#next']"
    assert_select "button[data-action='wizard#back']"
    # Start city suggests towns from the first letter, like everywhere else
    assert_select "input[name='group_enquiry[start_city]'][role=combobox][data-city-picker-target=input]"
    assert_select "[data-controller=city-picker][data-city-picker-strict-value=false][data-city-picker-lat-value=group_enquiry_start_lat]"
  end

  test "the crew lead edits the request and the team sees what changed" do
    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "a[href='#{edit_crew_request_path(@crew.crew_token)}']"

    get edit_crew_request_path(@crew.crew_token)
    assert_response :success
    assert_select "[data-wizard-target='step']", 5

    assert_difference("Notification.where(user: users(:organizer), kind: 'crew_team_message').count") do
      patch crew_request_path(@crew.crew_token), params: { group_enquiry: { group_size: 6, start_city: "Bengaluru" } }
    end
    assert_redirected_to crew_path(@crew.crew_token)
    assert_equal 6, @crew.reload.group_size
    note = @crew.crew_messages.team.last
    assert_match "4 → 6", note.body
    assert_match "Hyderabad → Bengaluru", note.body
  end

  test "only the lead can edit, and not after a plan is accepted" do
    sign_in_as users(:sam)
    get edit_crew_request_path(@crew.crew_token)
    assert_redirected_to crew_path(@crew.crew_token)

    @crew.update_columns(accepted_at: Time.current)
    sign_in_as users(:alex)
    patch crew_request_path(@crew.crew_token), params: { group_enquiry: { group_size: 9 } }
    assert_redirected_to crew_path(@crew.crew_token)
    assert_equal 4, @crew.reload.group_size
  end

  test "crew and organisers talk to each other, live and with notifications" do
    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "#team-messages"
    assert_select "form#team-message-form"

    toasts = capture_turbo_stream_broadcasts(:admin_requests) do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Can we add a rest day?" } }
    end
    assert_match "Can we add a rest day?", toasts.first.to_html
    assert_equal 1, Notification.where(user: users(:organizer), kind: "crew_team_message").count

    sign_in_as users(:organizer)
    get admin_group_enquiry_path(@crew)
    assert_response :success
    assert_match "Can we add a rest day?", response.body
    assert_difference("Notification.where(user: users(:alex), kind: 'crew_team_reply').count") do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Yes, in Kaza." } }
    end
    assert_equal %w[team team], @crew.crew_messages.pluck(:channel)
  end

  test "only the crew lead talks to the team; members are pointed to the lead" do
    @crew.crew_members.create!(user: users(:sam), bike_model: "KTM 390 Duke", experience: "advanced",
                               emergency_name: "Priya", emergency_phone: "+919000011111", blood_group: "O+", answering: true)
    @crew.crew_messages.create!(user: users(:alex), channel: "team", body: "Private question about price")

    sign_in_as users(:sam)
    get crew_path(@crew.crew_token)
    assert_response :success
    assert_select "#team", 0
    assert_select "form#team-message-form", 0
    assert_no_match "Private question about price", response.body
    assert_match "Alex Rider", response.body # "ask your crew lead"
    assert_no_difference("CrewMessage.count") do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Sneaky" } }
    end

    sign_in_as users(:organizer)
    assert_difference("Notification.where(kind: 'crew_team_reply').count", 1) do # the lead only, not Sam
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Price is final." } }
    end
    refute users(:sam).notifications.exists?(kind: "crew_team_reply")
  end

  test "the crew's own chat stays separate from the team conversation" do
    sign_in_as users(:alex)
    assert_no_difference("Notification.count") do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { body: "Who brings the toolkit?" } }
    end
    assert_equal "crew", @crew.crew_messages.last.channel
  end
end

class AdminEnquiryStatusTest < ActionDispatch::IntegrationTest
  test "status saves on change and only that box is updated" do
    crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                preferred_date: Date.current + 2.months, days: 3, start_city: "Pune",
                                riding_style: "mixed", region: "india")
    sign_in_as users(:organizer)
    get admin_group_enquiries_path
    assert_select "form[data-controller='auto-submit'] select[data-action='change->auto-submit#submit']"
    assert_select "form[data-controller='auto-submit'] button", 0

    patch admin_group_enquiry_path(crew), params: { group_enquiry: { status: "contacted" } }, as: :turbo_stream
    assert_response :success
    assert_match "turbo-stream action=\"replace\"", response.body
    assert_match "Saved", response.body
    assert_equal "contacted", crew.reload.status
  end
end

class RideMediaTest < ActionDispatch::IntegrationTest
  test "photos and the ride clip appear on About, private rides and sign-up" do
    get about_path
    assert_select "video[autoplay][muted][loop][playsinline][controls][aria-label] source[src*='ride-clip'][type^='video/webm']"
    assert_select "video source[src*='ride-clip'][type^='video/mp4']"
    assert_select "picture", 0 # photos are on private rides and sign-up, not on About

    get rides_path
    assert_select "picture img[src*='ride-road']"

    get new_registration_path
    assert_select "picture source[type='image/webp'][srcset*='ride-road-600']"
    assert_select "picture img[alt][src*='ride-road'][loading=lazy]"

    sign_in_as users(:alex)
    get new_group_enquiry_path
    assert_select "video[autoplay][muted][loop][playsinline][controls][aria-label] source[src*='crew-clip'][type^='video/webm']"
  end
end

class RidePicturesTest < ActionDispatch::IntegrationTest
  include RideMediaHelper

  test "each page with a picture shows it" do
    get partners_path
    assert_select "picture img[src*='ride-dhaba'][alt]"
    get new_partner_path
    assert_select "picture img[src*='ride-workshop'][alt]"
    get stories_path
    assert_select "picture img[src*='ride-campfire'][alt]"
    get ride_path(rides(:leh))
    assert_select "picture img[src*='ride-himalaya']" # Manali → Leh, no cover photo yet
  end

  test "rides without a photo get a picture of the country they go through" do
    ride = ->(origin, destination) { Ride.new(id: 1, region: "india", origin: origin, destination: destination) }
    assert_equal :himalaya, ride_scene(ride.("Manali", "Leh"))
    assert_equal :desert, ride_scene(ride.("Jaipur", "Jaisalmer"))
    assert_equal :coast, ride_scene(ride.("Pune", "Goa"))
    assert_equal :ghats, ride_scene(ride.("Bengaluru", "Madikeri"))
    assert_nil ride_scene(Ride.new(region: "europe", origin: "Munich", destination: "Innsbruck"))
  end
end
