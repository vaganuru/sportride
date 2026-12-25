require "test_helper"

# Meetup-style crew planning: date poll, discussion, organizer proposal → private ride, ride again.
class CrewPlanningTest < ActionDispatch::IntegrationTest
  setup do
    @crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                 preferred_date: Date.current + 2.months, days: 3, start_city: "Manali",
                                 riding_style: "mixed", region: "india")
    @sam = @crew.crew_members.create!(user: users(:sam), bike_model: "KTM 390 Duke", experience: "advanced",
                                      emergency_name: "Priya", emergency_phone: "+919000011111", blood_group: "O+", answering: true)
  end

  test "the lead offers dates, the crew votes and the lead picks one" do
    sign_in_as users(:alex)
    post crew_dates_path(@crew.crew_token), params: { crew_date_option: { starts_on: Date.current + 3.months } }
    post crew_dates_path(@crew.crew_token), params: { crew_date_option: { starts_on: Date.current - 1.day } }
    assert_equal 1, @crew.crew_date_options.count
    option = @crew.crew_date_options.first

    sign_in_as users(:sam)
    post crew_dates_path(@crew.crew_token), params: { crew_date_option: { starts_on: Date.current + 4.months } }
    assert_equal 1, @crew.crew_date_options.count # only the lead adds dates
    post vote_crew_date_path(@crew.crew_token, option), params: { answer: "yes" }
    assert_equal [ @sam ], option.reload.voters.to_a
    get crew_path(@crew.crew_token)
    assert_match "1 yes · 0 maybe · 0 no", response.body

    sign_in_as users(:alex)
    post vote_crew_date_path(@crew.crew_token, option), params: { answer: "yes" }
    post choose_crew_date_path(@crew.crew_token, option)
    assert_equal Date.current + 3.months, @crew.reload.preferred_date
  end

  test "crew members talk on the crew page; outsiders can't" do
    sign_in_as users(:sam)
    post crew_messages_path(@crew.crew_token), params: { crew_message: { body: "Bring spare clutch cables" } }
    get crew_path(@crew.crew_token)
    assert_match "Bring spare clutch cables", response.body

    delete session_path
    get crew_path(@crew.crew_token)
    assert_no_match "Bring spare clutch cables", response.body
  end

  test "organizer proposal becomes a private ride the crew books" do
    get crew_path(@crew.crew_token)
    assert_select "[aria-current='step']", text: "Sent"

    sign_in_as users(:organizer)
    patch proposal_admin_group_enquiry_path(@crew), params: { group_enquiry: {
      proposal_route: "Spiti Valley loop", proposal_destination: "Kaza", proposal_price: "28000",
      proposal_itinerary: "Day 1: Manali to Chandratal\nDay 2: Chandratal to Kaza", proposal_includes: "Ride leader" } }
    assert @crew.reload.proposed?
    assert users(:sam).notifications.exists?(kind: "crew_proposal")

    sign_in_as users(:sam)
    post crew_accept_proposal_path(@crew.crew_token)
    assert_nil @crew.reload.ride # only the lead accepts

    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "[aria-current='step']", text: "Proposal ready"
    assert_match "Spiti Valley loop", response.body
    post crew_accept_proposal_path(@crew.crew_token)
    ride = @crew.reload.ride
    assert ride.private_crew_ride?
    assert_redirected_to ride_path(ride)
    assert_equal [ 280_000_0, "INR", 4 ], [ ride.price_cents, ride.currency, ride.capacity ]
    assert users(:sam).notifications.exists?(kind: "crew_ride_ready")

    get rides_path
    assert_no_match "Spiti Valley loop", response.body # private: not on public lists

    stranger = User.create!(name: "Kiran Rao", email_address: "kiran@example.test", password: "password123",
                            experience_level: "beginner", consent: "1")
    assert_not RideRequest.new(user: stranger, ride: ride, bike_choice: "own_bike", accept_terms: "1").valid?
    assert RideRequest.new(user: users(:sam), ride: ride, bike_choice: "own_bike", accept_terms: "1").valid?
  end

  test "ride again starts a new crew from the old one and invites everyone" do
    @crew.update!(status: "closed")
    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "a[href='#{new_group_enquiry_path(again: @crew.crew_token)}']"

    get new_group_enquiry_path(again: @crew.crew_token)
    assert_select "input[name='group_enquiry[start_city]'][value='Manali']"
    post group_enquiries_path, params: { group_enquiry: {
      ride_again_of_token: @crew.crew_token, phone: "98765 43210", group_size: 4, days: 3, start_city: "Manali", riding_style: "mixed",
      preferred_date: Date.current + 5.months, region: "india" } }
    again = GroupEnquiry.last
    assert_equal @crew, again.ride_again_of
    assert users(:sam).notifications.exists?(kind: "crew_ride_again")
  end
end
