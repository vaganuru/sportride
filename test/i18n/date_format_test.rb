require "test_helper"

# Every language shows dates as DD-MM-YYYY.
class DateFormatTest < ActiveSupport::TestCase
  LOCALES = %i[en hi te ta kn mr de it fr es]

  test "dates and times read day-month-year in every language" do
    day = Date.new(2027, 3, 21)
    time = Time.zone.local(2027, 3, 21, 7, 5)
    LOCALES.each do |locale|
      %i[default short long].each do |format|
        assert_equal "21-03-2027", I18n.l(day, format: format, locale: locale), "#{locale} date #{format}"
        assert_equal "21-03-2027 07:05", I18n.l(time, format: format, locale: locale), "#{locale} time #{format}"
      end
      assert_match(/21-03-2027 · 07:05\z/, I18n.l(time, format: :ride, locale: locale), "#{locale} ride")
    end
  end
end
