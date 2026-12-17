require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "requires consent to register" do
    user = User.new(name: "New Rider", email_address: "new@example.test", password: "password123",
                    experience_level: "beginner", consent: false)
    assert_not user.valid?
    assert_includes user.errors[:consent], "must be accepted to become a member"

    user.consent = true
    assert user.valid?
    assert user.rider?
  end

  test "normalizes email" do
    user = User.new(email_address: "  Mixed@Example.TEST ")
    assert_equal "mixed@example.test", user.email_address
  end
end
