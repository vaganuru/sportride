class PlanPrivateRidesWithCrews < ActiveRecord::Migration[8.1]
  class Enquiry < ActiveRecord::Base
    self.table_name = "group_enquiries"
  end

  def up
    change_table :group_enquiries, bulk: true do |t|
      t.integer :days
      t.boolean :flexible_dates, null: false, default: false
      t.string :start_city
      t.decimal :start_lat, precision: 9, scale: 6
      t.decimal :start_lng, precision: 9, scale: 6
      t.integer :pillions, null: false, default: 0
      t.integer :rental_bikes, null: false, default: 0
      t.string :riding_style
      t.string :budget_band
      t.string :stay
      t.string :crew_token
    end

    Enquiry.reset_column_information
    Enquiry.where(crew_token: nil).find_each { |e| e.update_columns(crew_token: SecureRandom.urlsafe_base64(12)) }
    add_index :group_enquiries, :crew_token, unique: true

    create_table :crew_members do |t|
      t.references :group_enquiry, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :role, null: false, default: "member"
      t.string :bike_model
      t.string :experience
      t.boolean :pillion, null: false, default: false
      t.boolean :needs_rental, null: false, default: false
      t.string :emergency_name
      t.string :emergency_phone
      t.string :blood_group
      t.datetime :details_given_at
      t.timestamps
    end
    add_index :crew_members, %i[group_enquiry_id user_id], unique: true
  end

  def down
    drop_table :crew_members
    remove_index :group_enquiries, :crew_token
    change_table :group_enquiries, bulk: true do |t|
      t.remove :days, :flexible_dates, :start_city, :start_lat, :start_lng, :pillions, :rental_bikes,
               :riding_style, :budget_band, :stay, :crew_token
    end
  end
end
