require "test_helper"

class CrewRequestStepsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                 preferred_date: Date.current + 2.months, days: 3, start_city: "Hyderabad",
                                 riding_style: "mixed", region: "india")
  end

  test "the request form comes in five steps with Next and Back" do
    sign_in_as users(:alex)
    get new_group_enquiry_path
    assert_select "form[data-controller~='wizard']"
    assert_select "[data-wizard-target='step']", 5
    assert_select "button[data-action='wizard#next']"
    assert_select "button[data-action='wizard#back']"
  end

  test "the crew lead edits the request and the team sees what changed" do
    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "a[href='#{edit_crew_request_path(@crew.crew_token)}']"

    get edit_crew_request_path(@crew.crew_token)
    assert_response :success
    assert_select "[data-wizard-target='step']", 5

    assert_difference("Notification.where(user: users(:organizer), kind: 'crew_team_message').count") do
      patch crew_request_path(@crew.crew_token), params: { group_enquiry: { group_size: 6, start_city: "Bengaluru" } }
    end
    assert_redirected_to crew_path(@crew.crew_token)
    assert_equal 6, @crew.reload.group_size
    note = @crew.crew_messages.team.last
    assert_match "4 → 6", note.body
    assert_match "Hyderabad → Bengaluru", note.body
  end

  test "only the lead can edit, and not after a plan is accepted" do
    sign_in_as users(:sam)
    get edit_crew_request_path(@crew.crew_token)
    assert_redirected_to crew_path(@crew.crew_token)

    @crew.update_columns(accepted_at: Time.current)
    sign_in_as users(:alex)
    patch crew_request_path(@crew.crew_token), params: { group_enquiry: { group_size: 9 } }
    assert_redirected_to crew_path(@crew.crew_token)
    assert_equal 4, @crew.reload.group_size
  end

  test "crew and organisers talk to each other, live and with notifications" do
    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_select "#team-messages"
    assert_select "form#team-message-form"

    toasts = capture_turbo_stream_broadcasts(:admin_requests) do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Can we add a rest day?" } }
    end
    assert_match "Can we add a rest day?", toasts.first.to_html
    assert_equal 1, Notification.where(user: users(:organizer), kind: "crew_team_message").count

    sign_in_as users(:organizer)
    get admin_group_enquiry_path(@crew)
    assert_response :success
    assert_match "Can we add a rest day?", response.body
    assert_difference("Notification.where(user: users(:alex), kind: 'crew_team_reply').count") do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { channel: "team", body: "Yes, in Kaza." } }
    end
    assert_equal %w[team team], @crew.crew_messages.pluck(:channel)
  end

  test "the crew's own chat stays separate from the team conversation" do
    sign_in_as users(:alex)
    assert_no_difference("Notification.count") do
      post crew_messages_path(@crew.crew_token), params: { crew_message: { body: "Who brings the toolkit?" } }
    end
    assert_equal "crew", @crew.crew_messages.last.channel
  end
end

class AdminEnquiryStatusTest < ActionDispatch::IntegrationTest
  test "status saves on change and only that box is updated" do
    crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test", group_size: 4,
                                preferred_date: Date.current + 2.months, days: 3, start_city: "Pune",
                                riding_style: "mixed", region: "india")
    sign_in_as users(:organizer)
    get admin_group_enquiries_path
    assert_select "form[data-controller='auto-submit'] select[data-action='change->auto-submit#submit']"
    assert_select "form[data-controller='auto-submit'] button", 0

    patch admin_group_enquiry_path(crew), params: { group_enquiry: { status: "contacted" } }, as: :turbo_stream
    assert_response :success
    assert_match "turbo-stream action=\"replace\"", response.body
    assert_match "Saved", response.body
    assert_equal "contacted", crew.reload.status
  end
end
