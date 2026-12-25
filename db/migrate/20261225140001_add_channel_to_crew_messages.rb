# Crew messages now have two channels: the crew's own chat, and a conversation with the ThumpNation team.
class AddChannelToCrewMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :crew_messages, :channel, :string, null: false, default: "crew"
    add_index :crew_messages, [ :group_enquiry_id, :channel, :created_at ]
  end
end
