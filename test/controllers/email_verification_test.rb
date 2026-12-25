require "test_helper"

class EmailVerificationTest < ActionDispatch::IntegrationTest
  setup do
    ENV["RESEND_API_KEY"] = "test-key"
    @sent = []
    sent = @sent
    NotificationChannels.define_singleton_method(:send_raw_email) { |**mail| sent << mail; true }
  end

  teardown do
    ENV.delete("RESEND_API_KEY")
    NotificationChannels.singleton_class.remove_method(:send_raw_email)
  end

  def sign_up(email = "new.rider@example.test")
    post registration_path, params: { user: { name: "New Rider", email_address: email, password: "Ride2027!go",
                                              password_confirmation: "Ride2027!go", experience_level: "beginner", consent: "1" } }
  end

  test "a new member gets an email and is not signed in until they click the link" do
    sign_up
    assert_redirected_to new_email_verification_path
    user = User.find_by!(email_address: "new.rider@example.test")
    assert_not user.email_verified?
    assert_equal 1, @sent.size
    link = @sent.first[:text][%r{https?://\S+/verify-email/\S+}]
    assert link, "email contains the activation link"

    follow_redirect!
    assert_match "new.rider@example.test", response.body

    post session_path, params: { email_address: "new.rider@example.test", password: "Ride2027!go" }
    assert_redirected_to new_email_verification_path

    get URI(link).path
    assert_redirected_to rides_path
    assert user.reload.email_verified?

    get URI(link).path
    assert_redirected_to new_session_path, "a used link stops working"
  end

  test "resending says the same thing whether or not the account exists" do
    sign_up
    post new_email_verification_path, params: { email_address: "new.rider@example.test" }
    assert_redirected_to new_email_verification_path
    post new_email_verification_path, params: { email_address: "nobody@example.test" }
    assert_redirected_to new_email_verification_path
    assert_equal 2, @sent.size, "one at sign-up, one resend; nothing for an unknown email"
  end

  test "existing members sign in as before" do
    post session_path, params: { email_address: users(:alex).email_address, password: "password123" }
    assert_redirected_to root_path
  end
end

class EmailVerificationWithoutEmailSetupTest < ActionDispatch::IntegrationTest
  test "without email sending set up, sign-up activates the account straight away" do
    post registration_path, params: { user: { name: "New Rider", email_address: "plain@example.test", password: "Ride2027!go",
                                              password_confirmation: "Ride2027!go", experience_level: "beginner", consent: "1" } }
    assert_response :redirect
    assert_not_equal new_email_verification_url, response.location
  end
end
