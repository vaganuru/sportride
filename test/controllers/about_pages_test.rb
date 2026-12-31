require "test_helper"

class AboutPagesTest < ActionDispatch::IntegrationTest
  test "about page tells riders what ThumpNation is, in every language" do
    get about_path
    assert_response :success
    assert_match "motorcycle touring platform", response.body
    assert_match "Ride More. Plan Less. Ride with ThumpNation.", response.body
    assert_select "a[href='#{rides_path}']"
    assert_select "h2", text: "Founders"
    assert_match "Bharatii Vanganuri", response.body
    assert_match "Suresh Kumar Karanam", response.body
    get about_path(locale: "te")
    assert_response :success
    assert_match "ThumpNation గురించి", response.body
    assert_match "వ్యవస్థాపకులు", response.body
  end

  test "contact page shows only the details that are set" do
    get contact_path
    assert_response :success
    assert_match "Email and phone details will appear here soon", response.body
    assert_select "a[href^='mailto:']", count: 0

    ENV["SUPPORT_EMAIL"] = "rides@example.com"
    ENV["SUPPORT_PHONE"] = "+91 98765 43210"
    get contact_path
    assert_select "a[href='mailto:rides@example.com']"
    assert_select "a[href='tel:+919876543210']"
    assert_select "a[href='#{new_partner_path}']"
  ensure
    ENV.delete("SUPPORT_EMAIL")
    ENV.delete("SUPPORT_PHONE")
  end

  test "privacy and terms pages are linked from every page" do
    get root_path
    [ about_path, contact_path, privacy_path, terms_path ].each { |path| assert_select "footer a[href='#{path}']" }
    get privacy_path
    assert_response :success
    assert_match "Privacy policy", response.body
    get terms_path(locale: "de")
    assert_response :success
    assert_match "Diese Seite ist auf Englisch.", response.body
  end
end
