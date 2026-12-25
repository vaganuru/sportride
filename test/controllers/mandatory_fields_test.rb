require "test_helper"

class MandatoryFieldsTest < ActionDispatch::IntegrationTest
  test "every page carries the messages the browser checks use" do
    get root_path
    assert_select "body[data-form-required][data-form-email][data-form-one-of]"
  end

  test "forms mark mandatory fields so the browser can star and check them" do
    get new_partner_path
    assert_select "input[name='partner[name]'][required]"
    assert_select "input[name='partner[phone]'][data-required-one-of='contact']"
    assert_select "input[name='partner[email]'][data-required-one-of='contact']"

    sign_in_as users(:alex)
    get edit_profile_path
    assert_select "input[name='user[name]'][required]"
    assert_select "input[name='user[phone]'][data-required-unless='user[phone_channel]=none']"

    get new_group_enquiry_path
    assert_select "input[name='group_enquiry[riding_style]'][required]"
    assert_select "input[name='group_enquiry[start_city]'][required]"
  end

  test "the server refuses the same missing fields" do
    assert_no_difference("Partner.count") do
      post partners_path, params: { partner: { kind: "stay", name: "", city: "Manali", region: "india" } }
    end
    assert_response :unprocessable_entity
  end
end
