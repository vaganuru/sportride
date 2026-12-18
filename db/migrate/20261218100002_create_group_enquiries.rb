# "Bring your own crew": private group ride requests from the homepage.
class CreateGroupEnquiries < ActiveRecord::Migration[8.0]
  def change
    create_table :group_enquiries do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.string :phone
      t.integer :group_size, null: false
      t.string :preferred_month
      t.text :route_idea
      t.string :region, null: false, default: "india"
      t.string :status, null: false, default: "new" # new / contacted / closed
      t.references :user, foreign_key: true        # set when a signed-in member sends it
      t.timestamps
    end
    add_index :group_enquiries, :status
  end
end
