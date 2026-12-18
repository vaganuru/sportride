# The policy every ride uses until an organizer changes it in Admin → Cancellation policies.
class SeedDefaultCancellationPolicy < ActiveRecord::Migration[8.0]
  def up
    CancellationPolicy.reset_column_information
    return if CancellationPolicy.exists?

    CancellationPolicy.create!(CancellationPolicy.starter_attributes)
  end

  def down; end
end
