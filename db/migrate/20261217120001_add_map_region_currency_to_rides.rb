class AddMapRegionCurrencyToRides < ActiveRecord::Migration[8.0]
  def change
    change_table :rides, bulk: true do |t|
      t.decimal :origin_lat, precision: 9, scale: 6
      t.decimal :origin_lng, precision: 9, scale: 6
      t.decimal :destination_lat, precision: 9, scale: 6
      t.decimal :destination_lng, precision: 9, scale: 6
      t.json :route_points # waypoints between start and end: [[lat, lng], ...]
      t.string :region, null: false, default: "europe"
      t.string :currency, null: false, default: "EUR"
    end
    add_index :rides, :region
  end
end
