# Refund rules like a bus/flight booking site: the earlier a rider cancels, the more comes back.
# tiers: [{ "hours_before" => 48, "refund_percent" => 100 }, ...], checked from the largest hours down.
class CreateCancellationPolicies < ActiveRecord::Migration[8.0]
  def change
    create_table :cancellation_policies do |t|
      t.string :name, null: false
      t.json :tiers, null: false
      t.text :terms
      t.boolean :default, null: false, default: false
      t.timestamps
    end
  end
end
