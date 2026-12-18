class AddProfileFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :phone, :string
    add_column :users, :phone_channel, :string, null: false, default: "none" # none / whatsapp / sms
    add_column :users, :email_notifications, :boolean, null: false, default: true
    add_column :users, :locale, :string, null: false, default: "en"
    add_column :users, :emergency_contact_name, :string
    add_column :users, :emergency_contact_phone, :string
  end
end
