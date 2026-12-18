# Ride services: partner businesses (stays, food, mechanics, rentals, fuel, medical help, insurers),
# the stops a ride uses day by day, and insurance per ride and per rider.
class AddRideServices < ActiveRecord::Migration[8.1]
  def change
    create_table :partners do |t|
      t.string :kind, null: false
      t.string :name, null: false
      t.string :city, null: false
      t.string :state
      t.string :region, null: false, default: "india"
      t.decimal :lat, precision: 9, scale: 6
      t.decimal :lng, precision: 9, scale: 6
      t.string :contact_name
      t.string :phone
      t.string :email
      t.string :website
      t.text :description
      t.string :price_note
      t.string :hours
      t.string :status, null: false, default: "applied"
      t.boolean :demo, null: false, default: false
      t.datetime :approved_at
      t.timestamps
    end
    add_index :partners, %i[status kind]

    create_table :ride_stops do |t|
      t.references :ride, null: false, foreign_key: true
      t.references :partner, null: false, foreign_key: true
      t.integer :day, null: false, default: 1
      t.string :note
      t.timestamps
    end
    add_index :ride_stops, %i[ride_id partner_id day], unique: true

    change_table :rides, bulk: true do |t|
      t.string :insurance_mode, null: false, default: "bring_own"
      t.references :insurer, foreign_key: { to_table: :partners }
      t.bigint :insurance_sum_insured_cents
      t.text :insurance_covers
    end

    change_table :ride_requests, bulk: true do |t|
      t.string :insurance_nominee_name
      t.string :insurance_nominee_relation
      t.string :own_insurer
      t.string :own_policy_number
      t.datetime :insurance_confirmed_at
    end
  end
end
