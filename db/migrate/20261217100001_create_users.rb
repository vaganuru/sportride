class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.string :role, null: false, default: "rider"
      t.string :experience_level, null: false, default: "intermediate"
      t.string :preferred_bike_type
      t.datetime :consented_at, null: false

      t.timestamps
    end
    add_index :users, :email_address, unique: true
  end
end
