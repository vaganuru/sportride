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

  test "every Indian city and town can be found, with old names and small misspellings" do
    assert_operator PlaceLookup.towns.size, :>, 6000
    assert_equal "Kadapa", PlaceLookup.search("Kada").first.name
    assert_equal "Kadapa", PlaceLookup.known("Cuddapah").name
    assert_equal "Thrissur", PlaceLookup.search("Trishur").first.name
    assert_equal "Vijayawada", PlaceLookup.search("Vijaywada").first.name
    assert_equal "Bengaluru", PlaceLookup.search("Bang").first.name
    assert_includes PlaceLookup.search("Tiru").map(&:name), "Tirupati"
    assert_equal "Keylong", PlaceLookup.search("Key").first.name # our riding stops are in too
    assert_equal "Bihar", PlaceLookup.known("Aurangabad, Bihar").state
    assert_nil PlaceLookup.known("HY")
    PlaceLookup.towns.each do |town|
      assert town.lat.between?(6, 38) && town.lng.between?(68, 98), town.label
    end
  end
end

class BikeCatalogForgivingTest < ActiveSupport::TestCase
  test "small typos, dashes and brackets don't block a rider" do
    assert_equal "Royal Enfield 411", BikeCatalog.normalize("Royal Enfield 411")
    assert_equal "Royal Enfield 411", BikeCatalog.normalize("Royal Enfeild 411")
    assert_equal "Royal Enfield 411", BikeCatalog.normalize("Royal Enfiled 411")
    assert_equal "Royal Enfield 411", BikeCatalog.normalize("Royal Enfield \u2013 411")
    assert_equal "Royal Enfield Scram 411", BikeCatalog.normalize("royal enfeild scram 411")
    assert_equal "Kawasaki Ninja 650", BikeCatalog.normalize("Kawasaky Ninja 650")
    assert_equal "Bajaj Pulsar NS200", BikeCatalog.normalize("Bajaj Pulser NS200")
    assert_nil BikeCatalog.normalize("Royal Enfield") # a make alone still isn't a bike
  end

  test "an unrecognised bike gets a did-you-mean hint" do
    user = User.new(bike_model: "Himalyan")
    user.validate
    message = user.errors[:bike_model].join
    assert_match "Did you mean", message
  end
end

class BikeOnlyCheckedWhenChangedTest < ActionDispatch::IntegrationTest
  test "an admin can change the role of a rider whose saved bike isn't on the list" do
    rider = users(:sam)
    rider.update_column(:bike_model, "Himalayan 411 custom build")
    sign_in_as users(:organizer)
    patch admin_user_path(rider), params: { user: { role: "organizer" } }
    assert_equal "organizer", rider.reload.role
    assert_nil flash[:alert]
  end

  test "the older Himalayan 411 is recognised, while Himalayan alone means the 450" do
    assert_equal "Royal Enfield Himalayan 411", BikeCatalog.normalize("Himalayan 411")
    assert_equal "Royal Enfield Himalayan 450", BikeCatalog.normalize("Himalayan")
  end
end
