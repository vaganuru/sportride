# Demo only: sample emergency details for the three sample riders, so they can still book in the demo.
class AddDemoEmergencyDetails < ActiveRecord::Migration[8.1]
  SAMPLE = { "alex@sportride.test" => "O+", "sam@sportride.test" => "B+", "robin@sportride.test" => "A+" }.freeze

  def up
    User.reset_column_information
    SAMPLE.each do |email, group|
      User.where(email_address: email, blood_group: nil).update_all(
        blood_group: group, medical_consent_at: Time.current, emergency_contact_name: "Sample Contact",
        emergency_contact_relation: "Sibling", emergency_contact_phone: "+919800000000"
      )
    end
  end

  def down; end
end
