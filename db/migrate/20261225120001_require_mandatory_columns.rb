# Mandatory fields are checked in the browser and on the server; the database now refuses empty
# values too where every row already has one. Columns with older rows missing a value are left
# as they are (the app still requires them for new records) and logged, so a deploy never fails.
class RequireMandatoryColumns < ActiveRecord::Migration[8.1]
  COLUMNS = {
    group_enquiries: %i[preferred_date days start_city riding_style]
  }.freeze

  def up
    COLUMNS.each do |table, columns|
      columns.each do |column|
        missing = select_value("SELECT COUNT(*) FROM #{quote_table_name(table)} WHERE #{quote_column_name(column)} IS NULL").to_i
        if missing.zero?
          change_column_null table, column, false
        else
          say "#{table}.#{column}: #{missing} older rows have no value; left nullable"
        end
      end
    end
    # India first: new rides default to India in the database as well as in the app.
    change_column_default :rides, :region, from: "europe", to: "india"
  end

  def down
    COLUMNS.each { |table, columns| columns.each { |column| change_column_null table, column, true } }
    change_column_default :rides, :region, from: "india", to: "europe"
  end
end
