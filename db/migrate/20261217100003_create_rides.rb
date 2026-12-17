class CreateRides < ActiveRecord::Migration[8.0]
  def change
    create_table :rides do |t|
      t.string :title, null: false
      t.string :origin, null: false
      t.string :destination, null: false
      t.datetime :starts_at, null: false
      t.string :season, null: false, default: "spring"
      t.text :route_description
      t.integer :capacity, null: false, default: 10
      t.integer :price_cents, null: false, default: 0
      t.string :status, null: false, default: "draft"

      t.timestamps
    end
    add_index :rides, %i[status starts_at]
  end
end
