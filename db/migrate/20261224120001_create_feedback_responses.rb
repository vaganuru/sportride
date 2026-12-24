class CreateFeedbackResponses < ActiveRecord::Migration[8.1]
  def change
    create_table :feedback_responses do |t|
      t.references :user, foreign_key: true
      t.string :experience, null: false
      t.string :group_rides, null: false
      t.string :device, null: false
      t.string :bike
      t.json :tasks, null: false, default: {}
      t.integer :ease, null: false
      t.json :kano_with, null: false, default: {}
      t.json :kano_without, null: false, default: {}
      t.string :favourite, null: false
      t.json :never_use, null: false, default: []
      t.string :would_book, null: false
      t.integer :recommend, null: false
      t.text :comment_confusing
      t.text :comment_missing
      t.text :comment_other
      t.string :locale
      t.timestamps
    end
  end
end
