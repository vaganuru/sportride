# "When would you like to ride?" becomes a calendar date (the old free-text month stays for earlier enquiries).
class AddPreferredDateToGroupEnquiries < ActiveRecord::Migration[8.0]
  def change
    add_column :group_enquiries, :preferred_date, :date
  end
end
