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
