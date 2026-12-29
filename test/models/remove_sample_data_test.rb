require "test_helper"
require "minitest/mock"
require Rails.root.join("db/migrate/20261229190001_remove_sample_data")

class RemoveSampleDataTest < ActiveSupport::TestCase
  test "removes only the sample rides, partners, accounts and gear" do
    real_ride = rides(:leh)
    sample_ride = Ride.create!(real_ride.attributes.except("id", "created_at", "updated_at").merge("title" => "Spring Lakes Loop"))
    partner = ->(name, demo) { Partner.create!(kind: "mechanic", name: name, city: "Keylong", lat: 32.57, lng: 77.03, region: "india", status: "approved", demo: demo) }
    sample_partner = partner.("Sample Garage", true)
    real_partner = partner.("Real Garage", false)
    sample_user = User.create!(name: "Sam Example", email_address: "sam.sample@sportride.test", password: "Ride2027!go",
                               experience_level: "advanced", consent: true)
    gear = RentalItem.create!(kind: "toolkit", name: "Roadside toolkit", quantity: 2)

    Rails.stub(:env, ActiveSupport::EnvironmentInquirer.new("production")) do
      ActiveRecord::Migration.suppress_messages { RemoveSampleData.new.up }
    end

    refute Ride.exists?(sample_ride.id)
    refute Partner.exists?(sample_partner.id)
    refute User.exists?(sample_user.id)
    refute RentalItem.exists?(gear.id)
    assert Ride.exists?(real_ride.id)                    # real rides stay
    assert Partner.exists?(real_partner.id)              # real partners stay
    assert User.exists?(users(:alex).id)                 # real riders stay
  end

  test "does nothing outside the live site" do
    ride = Ride.create!(rides(:leh).attributes.except("id", "created_at", "updated_at").merge("title" => "Summer Coast Run"))
    ActiveRecord::Migration.suppress_messages { RemoveSampleData.new.up }
    assert Ride.exists?(ride.id)
  end
end
