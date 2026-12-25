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

  test "what do you ride: unknown bikes are rejected with a helpful message" do
    assert_no_difference "User.count" do
      sign_up("my scooty")
    end
    assert_response :unprocessable_entity
    assert_match "a bike we recognise", response.body
  end

  test "what do you ride: more makes are recognised, and any bike can be saved as typed" do
    sign_up("mahindra mojo 300")
    assert_equal "Mahindra Mojo 300", User.order(:created_at).last.bike_model

    assert_no_difference("User.count") { sign_up("Lohia Oma Star") }
    assert_response :unprocessable_entity

    post registration_path, params: { user: { name: "Ravi Kumar", email_address: "ravi.other@example.com",
                                              password: "Ride2027!go", password_confirmation: "Ride2027!go",
                                              experience_level: "beginner", bike_model: "Lohia Oma Star",
                                              bike_not_listed: "1", consent: "1" } }
    assert_equal "Lohia Oma Star", User.find_by(email_address: "ravi.other@example.com").bike_model
  end

  test "sign-up shows the free membership and bike suggestions" do
    get new_registration_path
    assert_match "Membership is free, for life", response.body
    assert_select "datalist#bike-models option[value='Royal Enfield Classic 350']"
    assert_select "input[type=checkbox][name='user[bike_not_listed]']"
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
