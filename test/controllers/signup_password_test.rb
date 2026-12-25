require "test_helper"

class SignupPasswordTest < ActionDispatch::IntegrationTest
  def sign_up(password, confirmation = password)
    post registration_path, params: { user: { name: "Asha Rao", email_address: "asha@example.test", password: password,
                                              password_confirmation: confirmation, experience_level: "beginner", consent: "1" } }
  end

  test "the form checks as you type and shows the password rules" do
    get new_registration_path
    assert_select "form[data-controller='signup-form']"
    assert_select "[data-signup-form-target='rule']", 4
    assert_select "input#user_password[data-action*='keyup->signup-form#check']"
  end

  test "weak passwords are refused by the server too" do
    { "password1" => "special character", "Ride!long" => "number", "12345678!" => "letter", "Ri1!" => "at least 8" }.each do |weak, rule|
      assert_no_difference("User.count") { sign_up(weak) }
      assert_response :unprocessable_entity
      assert_match rule, response.body
    end
  end

  test "a strong, matching password creates the membership" do
    assert_no_difference("User.count") { sign_up("Ride2027!go", "Ride2027!no") }
    assert_difference("User.count") { sign_up("Ride2027!go") }
  end
end
