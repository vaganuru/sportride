# Demo only: sample "What's included" lists for the demo rides.
class AddDemoInclusions < ActiveRecord::Migration[8.0]
  SAMPLES = {
    "Manali to Leh Expedition" => "Ride leader and sweep rider\nBackup vehicle with mechanic and spares\nStays along the route, twin share, secure bike parking (sample)\nBreakfast and dinner (sample)\nRoute permits (sample)",
    "Bengaluru to Coorg Weekend" => "Ride leader and sweep rider\nMechanic on call along the route\nOne night homestay with bike parking (sample)\nBreakfast and dinner (sample)"
  }.freeze

  def up
    Ride.reset_column_information
    SAMPLES.each { |title, text| Ride.where(title: title, inclusions: nil).update_all(inclusions: text) }
  end

  def down; end
end
