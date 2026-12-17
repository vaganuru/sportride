class CreateRentalItems < ActiveRecord::Migration[8.0]
  def change
    # Quantity = units the organization can provide for EACH ride.
    create_table :rental_items do |t|
      t.string :kind, null: false # bike, helmet, jacket, toolkit
      t.string :name, null: false
      t.string :size
      t.integer :quantity, null: false, default: 0

      t.timestamps
    end
    add_index :rental_items, :kind
  end
end
