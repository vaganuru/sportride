# Meetup-style crew planning: date poll, crew discussion, organizer proposal that becomes a
# private ride, and "ride again" with the same crew.
class AddMeetupCrewFeatures < ActiveRecord::Migration[8.1]
  def change
    create_table :crew_date_options do |t|
      t.references :group_enquiry, null: false, foreign_key: true
      t.date :starts_on, null: false
      t.timestamps
    end
    add_index :crew_date_options, %i[group_enquiry_id starts_on], unique: true

    create_table :crew_date_votes do |t|
      t.references :crew_date_option, null: false, foreign_key: true
      t.references :crew_member, null: false, foreign_key: true
      t.timestamps
    end
    add_index :crew_date_votes, %i[crew_date_option_id crew_member_id], unique: true

    create_table :crew_messages do |t|
      t.references :group_enquiry, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false
      t.timestamps
    end

    change_table :group_enquiries, bulk: true do |t|
      t.string :proposal_destination
      t.string :proposal_route
      t.text :proposal_itinerary
      t.text :proposal_includes
      t.bigint :proposal_price_cents
      t.text :proposal_note
      t.datetime :proposed_at
      t.datetime :accepted_at
      t.references :ride_again_of, foreign_key: { to_table: :group_enquiries }
    end

    add_reference :rides, :group_enquiry, foreign_key: true
  end
end
