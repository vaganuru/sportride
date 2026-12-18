# "What's included" on ride cards: one item per line, written by the organizer.
class AddInclusionsToRides < ActiveRecord::Migration[8.0]
  def change
    add_column :rides, :inclusions, :text
  end
end
