require "test_helper"

class BikeAndCaptchaTest < ActionDispatch::IntegrationTest
  def sign_up(bike)
    post registration_path, params: { user: { name: "Ravi Kumar", email_address: "ravi#{bike.hash.abs}@example.com",
                                              password: "Ride2027!go", password_confirmation: "Ride2027!go",
                                              experience_level: User::EXPERIENCE_LEVELS.first, bike_model: bike, consent: "1" } }
  end

  test "what do you ride: short forms are recognised and tidied" do
    sign_up("RE 350")
    assert_equal "Royal Enfield 350", User.order(:created_at).last.bike_model

    sign_up("himalayan")
    assert_equal "Royal Enfield Himalayan 450", User.order(:created_at).last.bike_model
  end

  test "what do you ride: any bike is accepted as typed, nothing is rejected" do
    assert_difference("User.count") { sign_up("my scooty") }
    assert_equal "my scooty", User.order(:created_at).last.bike_model
    assert_difference("User.count") { sign_up("Lohia Oma Star") }
    assert_equal "Lohia Oma Star", User.order(:created_at).last.bike_model
    sign_up("mahindra mojo 300")
    assert_equal "Mahindra Mojo 300", User.order(:created_at).last.bike_model # known short forms are still tidied
  end

  test "sign-up shows the free membership and bike suggestions" do
    get new_registration_path
    assert_match "Membership is free, for life", response.body
    assert_select "datalist#bike-models option[value='Royal Enfield Classic 350']"
    assert_select "input[type=checkbox][name='user[bike_not_listed]']", 0
    assert_select "[data-controller=captcha]", count: 0 # no Turnstile keys in tests
  end

  test "with Turnstile keys set, a missing check blocks sign-in" do
    ENV["TURNSTILE_SITE_KEY"] = "site"
    ENV["TURNSTILE_SECRET_KEY"] = "secret"
    get new_session_path
    assert_select "[data-controller=captcha][data-captcha-site-key-value=site]"

    post session_path, params: { email_address: users(:alex).email_address, password: "password123" }
    assert_redirected_to new_session_path
    follow_redirect!
    assert_match "security check", response.body
  ensure
    ENV.delete("TURNSTILE_SITE_KEY")
    ENV.delete("TURNSTILE_SECRET_KEY")
  end
end
