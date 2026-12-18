# Emergency medical details riders give before riding: blood group, allergies,
# conditions and medicines. Used only by ride organizers in an emergency.
class AddMedicalDetailsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :blood_group
      t.string :allergies
      t.text :medical_conditions
      t.datetime :medical_consent_at
      t.string :emergency_contact_relation
    end
  end
end
