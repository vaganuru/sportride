require "test_helper"

class CrewsTest < ActionDispatch::IntegrationTest
  setup do
    @crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                 preferred_date: Date.current + 2.months, days: 3, start_city: "Hyderabad",
                                 riding_style: "mixed", region: "india")
  end

  test "anyone with the invite link sees the plan, then joins after signing in" do
    get crew_path(@crew.crew_token)
    assert_response :success
    assert_match "Alex", response.body
    assert_match (Date.current + 2.months).strftime("%d-%m-%Y"), response.body
    assert_select "a[href='#{new_crew_membership_path(@crew.crew_token)}']"

    get new_crew_membership_path(@crew.crew_token)
    assert_redirected_to new_session_path

    sign_in_as users(:sam)
    assert_redirected_to new_crew_membership_url(@crew.crew_token) # back to the invite after signing in
    get new_crew_membership_path(@crew.crew_token)
    assert_response :success

    post crew_membership_path(@crew.crew_token), params: { crew_member: { bike_model: "", experience: "" } }
    assert_response :unprocessable_entity

    post crew_membership_path(@crew.crew_token), params: { crew_member: {
      bike_model: "RE 350", experience: "beginner", emergency_name: "Priya", emergency_phone: "+91 90000 11111", blood_group: "O+" } }
    assert_redirected_to crew_path(@crew.crew_token)
    member = @crew.crew_members.find_by!(user: users(:sam))
    assert_equal "Royal Enfield 350", member.bike_model
    assert member.details_given?
    assert users(:alex).notifications.exists?(kind: "crew_joined")

    # Members see each other but not each other's emergency contacts
    get crew_path(@crew.crew_token)
    assert_match "Sam Rider", response.body
    assert_match "+919000011111", response.body # Sam sees his own
  end

  test "a pillion doesn't need a bike, and the lead sees safety details and can remove riders" do
    sign_in_as users(:sam)
    post crew_membership_path(@crew.crew_token), params: { crew_member: {
      pillion: "1", emergency_name: "Priya", emergency_phone: "+919000011111", blood_group: "unknown" } }
    assert_redirected_to crew_path(@crew.crew_token)

    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_match "+919000011111", response.body
    assert_select "input[value='#{crew_url(@crew.crew_token)}']" # invite link to copy
    assert_select "a[href^='https://wa.me/?text=']"

    member = @crew.crew_members.find_by!(user: users(:sam))
    delete crew_member_path(@crew.crew_token, member)
    assert_redirected_to crew_path(@crew.crew_token)
    assert_not CrewMember.exists?(member.id)

    # The lead can't leave, but fills in their own details
    delete crew_membership_path(@crew.crew_token)
    assert @crew.lead.reload.present?
    patch crew_membership_path(@crew.crew_token), params: { crew_member: {
      bike_model: "himalayan", experience: "advanced", emergency_name: "Mum", emergency_phone: "+919811122233", blood_group: "B+" } }
    assert_redirected_to crew_path(@crew.crew_token)
    assert_equal "Royal Enfield Himalayan 450", @crew.lead.reload.bike_model
  end

  test "other riders can't see safety details or remove anyone" do
    sam = @crew.crew_members.create!(user: users(:sam), bike_model: "KTM 390 Duke", experience: "advanced",
                                     emergency_name: "Priya", emergency_phone: "+919000011111", blood_group: "O+", answering: true)
    get crew_path(@crew.crew_token)
    assert_no_match "+919000011111", response.body

    sign_in_as users(:organizer)
    get crew_path(@crew.crew_token)
    assert_match "+919000011111", response.body # organizers plan for safety

    stranger = User.create!(name: "Kiran Rao", email_address: "kiran@example.test", password: "password123",
                            experience_level: "beginner", consent: "1")
    sign_in_as stranger
    delete crew_member_path(@crew.crew_token, sam)
    assert CrewMember.exists?(sam.id)
  end

  test "my rides lists my crews" do
    sign_in_as users(:alex)
    get ride_requests_path
    assert_select "a[href='#{crew_path(@crew.crew_token)}']"
  end
end
