class CreateRideRequests < ActiveRecord::Migration[8.0]
  def change
    create_table :ride_requests do |t|
      t.references :user, null: false, foreign_key: true
      t.references :ride, null: false, foreign_key: true
      t.references :rental_bike, foreign_key: { to_table: :rental_items }
      t.string :bike_choice, null: false, default: "own_bike"
      t.string :status, null: false, default: "pending"
      t.datetime :requested_at, null: false # first-come-first-served order
      t.datetime :decided_at
      t.text :notes

      t.timestamps
    end
    add_index :ride_requests, %i[user_id ride_id], unique: true
    add_index :ride_requests, %i[ride_id status requested_at]

    create_table :gear_requests do |t|
      t.references :ride_request, null: false, foreign_key: true
      t.references :rental_item, null: false, foreign_key: true

      t.timestamps
    end
    add_index :gear_requests, %i[ride_request_id rental_item_id], unique: true
  end
end
