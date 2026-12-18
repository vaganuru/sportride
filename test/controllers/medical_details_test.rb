require "test_helper"

class MedicalDetailsTest < ActionDispatch::IntegrationTest
  setup do
    @rider = users(:alex)
    @rider.update_columns(blood_group: nil, emergency_contact_name: nil, emergency_contact_phone: nil,
                          emergency_contact_relation: nil, medical_consent_at: nil)
  end

  test "riders add blood group and an emergency contact before requesting a place" do
    sign_in_as @rider
    get ride_path(rides(:leh))
    assert_match "Add your emergency details first", response.body
    assert_select "a[href^='#{edit_profile_path}']"

    post ride_ride_requests_path(rides(:leh)), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    assert_not RideRequest.exists?(user: @rider, ride: rides(:leh))

    # Medical details need consent
    patch profile_path, params: { user: { blood_group: "B+", medical_consent: "0" } }
    assert_response :unprocessable_entity

    # Emergency contact can't be the rider's own number
    @rider.update_columns(phone: "+919900000001")
    patch profile_path, params: { user: { blood_group: "B+", medical_consent: "1", emergency_contact_name: "Ravi",
                                          emergency_contact_relation: "Brother", emergency_contact_phone: "+919900000001" } }
    assert_response :unprocessable_entity

    patch profile_path, params: { return_to: ride_path(rides(:leh)),
                                  user: { blood_group: "B+", allergies: "Penicillin", medical_conditions: "Asthma, uses an inhaler",
                                          medical_consent: "1", emergency_contact_name: "Ravi", emergency_contact_relation: "Brother",
                                          emergency_contact_phone: "+91 98111 22233" } }
    assert_redirected_to ride_path(rides(:leh))
    assert @rider.reload.emergency_ready?

    post ride_ride_requests_path(rides(:leh)), params: { ride_request: { bike_choice: "own_bike", accept_terms: "1" } }
    assert RideRequest.exists?(user: @rider, ride: rides(:leh))
  end

  test "unticking consent removes medical details" do
    sign_in_as @rider
    patch profile_path, params: { user: { blood_group: "A+", allergies: "Nuts", medical_consent: "1" } }
    assert_equal "A+", @rider.reload.blood_group
    patch profile_path, params: { user: { medical_consent: "0" } }
    @rider.reload
    assert_nil @rider.blood_group
    assert_nil @rider.allergies
    assert_nil @rider.medical_consent_at
  end

  test "organizers see the emergency sheet; other riders don't" do
    users(:sam).update!(allergies: "Bee stings", medical_conditions: "Diabetic, takes insulin")
    RideRequest.new(user: users(:sam), ride: rides(:leh), bike_choice: "own_bike", status: "confirmed",
                    decided_at: Time.current).save!(validate: false)

    sign_in_as users(:organizer)
    get admin_ride_emergency_sheet_path(rides(:leh))
    assert_response :success
    assert_match "Bee stings", response.body
    assert_match "Diabetic, takes insulin", response.body
    assert_match "O+", response.body
    get admin_ride_check_ins_path(rides(:leh))
    assert_match "Bee stings", response.body

    sign_in_as users(:alex)
    get admin_ride_emergency_sheet_path(rides(:leh))
    assert_no_match "Bee stings", response.body
  end
end
