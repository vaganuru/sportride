require "test_helper"

class NearbyTest < ActionDispatch::IntegrationTest
  test "a typed town sorts rides from there and says so" do
    get rides_path(lat: 17.385, lng: 78.487, place: "Hyderabad")
    assert_response :success
    assert_select "[role=status]", text: /Sorted by distance from\s+Hyderabad/
    assert_select "[data-map-you-value='[17.385,78.487]']"
    assert_select "input[type=search][placeholder^='Wrong place?']"
  end

  test "a rough browser fix shows its accuracy and suggests typing a town" do
    get rides_path(lat: 17.4, lng: 78.5, acc: 8000)
    assert_select "p", text: "Accurate to about 8 km"
    assert_match "only gave a rough location", response.body
    assert_select "[data-nearby-target=place]", text: "your location"

    get rides_path(lat: 17.4, lng: 78.5, acc: 30)
    assert_select "p", text: "Accurate to about 50 m"
    assert_no_match "only gave a rough location", response.body
  end

  test "without a location the button and town search are offered" do
    get rides_path
    assert_select "button[data-action='nearby#locate']"
    assert_select "form[role=search]"
    assert_select "[data-map-you-value='[]']"
  end

  test "near-me texts are translated" do
    get rides_path(lat: 17.385, lng: 78.487, place: "Hyderabad", locale: "te")
    assert_match "దూరం ప్రకారం వరుస", response.body
  end
end
