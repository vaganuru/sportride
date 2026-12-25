# Date poll answers are Yes / Maybe / No (existing ticks were "Yes"), the lead can set an
# answer-by date, and we remember when a date was chosen and when people were reminded.
class AddAnswersToCrewDates < ActiveRecord::Migration[8.0]
  def change
    add_column :crew_date_votes, :answer, :string, null: false, default: "yes"
    add_column :group_enquiries, :answer_by, :date
    add_column :group_enquiries, :answer_reminder_sent_at, :datetime
    add_column :group_enquiries, :date_chosen_at, :datetime
    add_column :crew_members, :nudged_at, :datetime
  end
end
