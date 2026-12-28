require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "the homepage answers what, why and what next in the first screen" do
    rides(:leh).update!(inclusions: "Ride leader and sweep rider\nBackup vehicle with mechanic")
    get root_path
    assert_response :success
    assert_select "h1", text: /You ride\. We handle the route, stays, mechanic and permits\./
    assert_select "a[href='#rides']", text: "Find your ride"
    # India rides lead, with the all-in price and what's included
    assert_match "Manali to Leh", response.body
    assert_select "details summary", text: /What's included/
    assert_match "Backup vehicle with mechanic", response.body
    # the map is not built until asked for
    assert_select "template[data-reveal-target=template]"
    assert_match 'data-controller="map"', response.body
    assert_select "[data-reveal-target=list]"
    # why pay, private groups, FAQ
    assert_match "Why not just plan it with your friends?", response.body
    assert_select "table th[scope=row]", count: 6
    assert_select "a[href='#{new_group_enquiry_path}']"
    assert_select "#faq details", count: 4
    # motorbikes are visible: logo mark, hero bike, bike types
    assert_select "nav a[aria-label='ThumpNation home'] img[src='/logo-shield-96.png']"
    assert_select "#bikes h3", count: 3
    assert_match "Royal Enfield Himalayan 450", response.body
    # hero banner: a group of riders, sized for phones and big screens
    assert_select "section img[fetchpriority=high][src*='hero-group-1344'][srcset*='hero-group-1920']"
  end

  test "the homepage is translated" do
    get root_path(locale: "hi")
    assert_match "आप राइड करें।", response.body
    get root_path(locale: "fr")
    assert_match "Tu roules.", response.body
  end

  test "a group can ask for a private ride and organizers are told" do
    get new_group_enquiry_path
    assert_redirected_to new_session_path # members only: the sender becomes the crew lead

    sign_in_as users(:alex)
    get new_group_enquiry_path
    assert_response :success
    assert_select "input[name='group_enquiry[preferred_date]'][data-controller='datepicker']"
    assert_select "input[name='group_enquiry[riding_style]']", 3

    post group_enquiries_path, params: { group_enquiry: { phone: "+91 98765 43210", group_size: 8, pillions: 2, rental_bikes: 3,
                                                          preferred_date: Date.current + 6.months, days: 7, flexible_dates: "1",
                                                          start_city: " Hyderabad ", start_lat: "17.385", start_lng: "78.4867",
                                                          riding_style: "mixed", budget_band: "mid", stay: "homestay",
                                                          route_idea: "Manali to Spiti", region: "india" } }
    enquiry = GroupEnquiry.last
    assert_redirected_to crew_path(enquiry.crew_token)
    assert_equal "+919876543210", enquiry.phone
    assert_equal [ "Alex Rider", "alex@example.test" ], [ enquiry.name, enquiry.email ]
    assert_equal "Hyderabad", enquiry.start_city
    assert_equal Date.current + 6.months + 6.days, enquiry.end_date
    assert enquiry.lead.present?
    assert_equal users(:alex), enquiry.lead.user
    assert users(:organizer).notifications.exists?(kind: "group_enquiry")

    post group_enquiries_path, params: { group_enquiry: { group_size: 1 } }
    assert_response :unprocessable_entity

    post group_enquiries_path, params: { group_enquiry: { group_size: 6, days: 3, start_city: "Pune", riding_style: "relaxed",
                                                          preferred_date: Date.current - 1.day, region: "india" } }
    assert_response :unprocessable_entity # a date in the past

    post group_enquiries_path, params: { group_enquiry: { group_size: 4, rental_bikes: 6, days: 3, start_city: "Pune",
                                                          riding_style: "relaxed", preferred_date: Date.current + 1.month, region: "india" } }
    assert_response :unprocessable_entity # more rentals than riders

    sign_in_as users(:organizer)
    get admin_group_enquiries_path
    assert_response :success
    assert_match "Manali to Spiti", response.body
    assert_match (Date.current + 6.months).strftime("%d-%m-%Y"), response.body
    assert_match "Hyderabad", response.body
    assert_select "a[href='#{crew_path(enquiry.crew_token)}']"
    patch admin_group_enquiry_path(enquiry), params: { group_enquiry: { status: "contacted" } }
    assert_equal "contacted", enquiry.reload.status
  end

  test "riders cannot see group enquiries" do
    sign_in_as users(:alex)
    get admin_group_enquiries_path
    assert_response :forbidden
  end

  test "organizers add a cover photo and what's included to a ride" do
    sign_in_as users(:organizer)
    photo = Rack::Test::UploadedFile.new(Rails.root.join("public/icon-512.png"), "image/png")
    patch admin_ride_path(rides(:leh)), params: { ride: { inclusions: "Stays\nMeals", cover_photo: photo } }
    ride = rides(:leh).reload
    assert ride.cover_photo.attached?
    assert_equal %w[Stays Meals], ride.inclusion_items

    get ride_path(ride)
    assert_match "Meals", response.body
    get root_path
    assert_select "img[src*='/rails/active_storage/']"
  end
end

class SharePreviewTest < ActionDispatch::IntegrationTest
  test "shared links show the ThumpNation card" do
    get root_path
    assert_select "meta[property='og:image'][content$='/share-card.jpg']"
    assert_select "meta[property='og:title'][content]"
    assert_select "meta[name='twitter:card'][content=summary_large_image]"
    assert_select "meta[name=description][content]"
  end
end

class PilotLookTest < ActionDispatch::IntegrationTest
  test "no demo bar or demo wording for pilot riders" do
    get root_path
    assert_no_match(/DEMO DATA|SAMPLE ONLY/i, response.body)
    get partners_path
    assert_no_match "Sample data for the demo", response.body
  end
end
