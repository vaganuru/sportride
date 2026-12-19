require "test_helper"

class LogPrivacyTest < ActiveSupport::TestCase
  test "medical, emergency and insurance details are hidden in logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    params = { user: { blood_group: "O+", allergies: "Nuts", medical_conditions: "Asthma", medical_consent: "1",
                       emergency_contact_name: "Priya", emergency_contact_relation: "Sister",
                       emergency_contact_phone: "+919800000000", phone: "+919811111111", name: "Alex" },
               ride_request: { insurance_nominee_name: "Priya", own_policy_number: "PA-1" },
               crew_message: { body: "Meet at 6" } }
    filtered = filter.filter(params)
    %i[blood_group allergies medical_conditions medical_consent emergency_contact_name
       emergency_contact_relation emergency_contact_phone phone].each do |key|
      assert_equal "[FILTERED]", filtered[:user][key], key
    end
    assert_equal "Alex", filtered[:user][:name]
    assert_equal "[FILTERED]", filtered[:ride_request][:insurance_nominee_name]
    assert_equal "[FILTERED]", filtered[:ride_request][:own_policy_number]
    assert_equal "[FILTERED]", filtered[:crew_message][:body]
  end
end
