require "test_helper"

class PhoneNumberTest < ActiveSupport::TestCase
  test "Indian mobiles: +91 and 10 digits starting with 6-9, country code added when missing" do
    assert_equal "+919876543210", PhoneNumber.normalize("98765 43210")
    assert_equal "+919876543210", PhoneNumber.normalize("098765-43210")
    assert_equal "+919876543210", PhoneNumber.normalize("91 98765 43210")
    assert_equal "+919876543210", PhoneNumber.normalize("0091 98765 43210")
    assert_equal "+919876543210", PhoneNumber.normalize("+91 (98765) 43210")

    assert PhoneNumber.valid?("+919876543210")
    assert PhoneNumber.valid?("+916000000000")
    refute PhoneNumber.valid?("+91987654321")    # 9 digits
    refute PhoneNumber.valid?("+9198765432101")  # 11 digits
    refute PhoneNumber.valid?("+915876543210")   # mobiles start with 6-9
    refute PhoneNumber.valid?("9876543210")      # no country code
    refute PhoneNumber.valid?("+91 98765 4321a")
  end

  test "other countries still work with their code" do
    assert PhoneNumber.valid?(PhoneNumber.normalize("+49 176 12345678"))
    assert PhoneNumber.valid?("+447700900123")
    refute PhoneNumber.valid?("+4912")          # too short
    assert_equal "+4917612345678", PhoneNumber.normalize("0049 176 12345678")
  end

  test "every model uses the rule" do
    enquiry = GroupEnquiry.new(phone: "+91 12345 67890")
    enquiry.validate
    assert_predicate enquiry.errors[:phone], :any?

    enquiry = GroupEnquiry.new(phone: "")
    enquiry.validate
    assert_predicate enquiry.errors[:phone], :any? # required on the crew form

    partner = Partner.new(phone: "98765")
    partner.validate
    assert_predicate partner.errors[:phone], :any?
  end
end

class PlaceLookupTest < ActiveSupport::TestCase
  test "towns are found by name or an old name, in any case" do
    assert_equal "Hyderabad", PlaceLookup.known("hyderabad")[:name]
    assert_equal "Bengaluru", PlaceLookup.known("Bangalore")[:name]
    assert_equal "Mumbai", PlaceLookup.known("Bombay")[:name]
    assert_nil PlaceLookup.known("Atlantis")
    assert_in_delta 17.38, PlaceLookup.find("Hyderabad").first, 0.1
    assert_equal "Bengaluru", PlaceLookup.display_name("bangalore")
  end

  test "every town in the list has a unique name and a point in India" do
    names = PlaceLookup.towns.map { |t| t[:name] }
    assert_equal names.uniq.size, names.size
    PlaceLookup.towns.each do |town|
      assert town[:lat].between?(6, 37) && town[:lng].between?(68, 98), town[:name]
    end
  end
end
