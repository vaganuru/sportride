# "What do you ride?" — the rider's own bike, typed (e.g. "RE Classic 350"), replacing the bike-type dropdown.
class AddBikeModelToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :bike_model, :string
  end
end
