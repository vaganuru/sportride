require "test_helper"

# Date poll: yes / maybe / no for every rider, who hasn't answered, the lead's "I can't make it",
# handing over the lead, drop-outs after the date is chosen, late joiners and answer-by reminders.
class CrewDateAnswersTest < ActionDispatch::IntegrationTest
  setup do
    @crew = GroupEnquiry.create!(user: users(:alex), phone: "+919876543210", name: "Alex Rider", email: "alex@example.test",
                                 group_size: 6, preferred_date: Date.current + 2.months, days: 3, start_city: "Manali",
                                 riding_style: "mixed", region: "india")
    @sam = join(users(:sam))
    @kiran = join(users(:kiran))
    @dec31 = @crew.crew_date_options.create!(starts_on: Date.current + 3.months)
    @jan7 = @crew.crew_date_options.create!(starts_on: Date.current + 4.months)
  end

  def join(user)
    @crew.crew_members.create!(user: user, bike_model: "KTM 390 Duke", experience: "advanced",
                               emergency_name: "Priya", emergency_phone: "+919000011111", blood_group: "O+", answering: true)
  end

  def answer(user, option, answer)
    sign_in_as user
    post vote_crew_date_path(@crew.crew_token, option), params: { answer: answer }
  end

  test "everyone answers yes, maybe or no and the lead sees who said what and who hasn't answered" do
    answer users(:sam), @dec31, "yes"
    answer users(:sam), @jan7, "maybe"
    answer users(:alex), @dec31, "no"
    assert_equal "no", @dec31.reload.answer_for(@crew.lead)

    answer users(:sam), @jan7, "no" # changing an answer
    assert_equal "no", @jan7.reload.answer_for(@sam)

    sign_in_as users(:alex)
    get crew_path(@crew.crew_token)
    assert_response :success
    assert_select "table caption", text: "Who can make which date"
    assert_select "tbody tr", 3 # Alex, Sam, Kiran
    assert_match "1 yes · 0 maybe · 1 no", response.body
    assert_select "h3", text: "Not answered yet"
    assert_match "Kiran Rider", response.body
    assert_select "a[href^='https://wa.me/919812345678']" # Kiran has a phone number

    assert_difference("Notification.where(user: users(:kiran), kind: 'crew_date_nudge').count") do
      post crew_nudge_member_path(@crew.crew_token, @kiran)
    end
    assert_no_difference("Notification.count") do # once every 12 hours
      post crew_nudge_member_path(@crew.crew_token, @kiran)
    end

    sign_in_as users(:sam) # members can't remind people
    @kiran.update_columns(nudged_at: nil)
    post crew_nudge_member_path(@crew.crew_token, @kiran)
    assert_equal 1, Notification.where(user: users(:kiran), kind: "crew_date_nudge").count
  end

  test "a date needs two yes answers; then the crew is told and riders become the group size" do
    answer users(:sam), @dec31, "yes"
    sign_in_as users(:alex)
    post choose_crew_date_path(@crew.crew_token, @dec31)
    assert_nil @crew.reload.date_chosen_at
    assert_match "At least 2 riders", flash[:alert]

    answer users(:alex), @dec31, "yes"
    answer users(:kiran), @dec31, "no"
    sign_in_as users(:alex)
    assert_difference("Notification.where(kind: 'crew_date_chosen').count", 2) do # Sam and Kiran
      post choose_crew_date_path(@crew.crew_token, @dec31)
    end
    @crew.reload
    assert_equal @dec31.starts_on, @crew.preferred_date
    assert_equal 2, @crew.group_size
    note = @crew.crew_messages.team.last
    assert_match "Riding (2): Alex Rider, Sam Rider", note.body
    assert_match "Not riding this time: Kiran Rider", note.body
    assert_match "Group size changed from 6 to 2", note.body

    get crew_path(@crew.crew_token)
    assert_match "The ride starts on", response.body
    assert_select ".badge", text: "Not riding this time"
  end

  test "when the lead can't make the date, they add another, choose anyway or hand over the lead" do
    answer users(:sam), @dec31, "yes"
    answer users(:kiran), @dec31, "yes"
    answer users(:alex), @dec31, "no"

    sign_in_as users(:alex)
    post choose_crew_date_path(@crew.crew_token, @dec31)
    assert_redirected_to crew_path(@crew.crew_token, lead_no: @dec31.id, anchor: "dates")
    assert_nil @crew.reload.date_chosen_at
    follow_redirect!
    assert_match "You said you can", response.body
    assert_select "button", text: "Choose it anyway: I'll organise but not ride"
    assert_select "select#new-lead option", 2

    post crew_make_lead_path(@crew.crew_token), params: { member_id: @sam.id, choose: @dec31.id }
    @crew.reload
    assert_equal users(:sam), @crew.user
    assert_equal "Sam Rider", @crew.name
    assert @sam.reload.lead?
    refute @crew.crew_members.find_by(user: users(:alex)).lead?
    assert_equal @dec31.starts_on, @crew.preferred_date
    assert users(:sam).notifications.exists?(kind: "crew_lead_handed")
    assert_match "handed over the crew lead to Sam Rider", @crew.crew_messages.team.last.body
  end

  test "choosing anyway keeps the lead as organiser, not riding" do
    answer users(:sam), @dec31, "yes"
    answer users(:kiran), @dec31, "yes"
    answer users(:alex), @dec31, "no"
    sign_in_as users(:alex)
    post choose_crew_date_path(@crew.crew_token, @dec31), params: { anyway: "1" }
    assert @crew.reload.date_chosen_at
    assert @crew.not_riding?(@crew.lead)
    assert_equal users(:alex), @crew.user
  end

  test "a rider dropping out after the date is chosen alerts the lead; after a plan is accepted, about the price" do
    answer users(:sam), @dec31, "yes"
    answer users(:kiran), @dec31, "yes"
    answer users(:alex), @dec31, "yes"
    sign_in_as users(:alex)
    post choose_crew_date_path(@crew.crew_token, @dec31)
    assert_equal 3, @crew.reload.group_size

    answer users(:kiran), @dec31, "no"
    alert = users(:alex).notifications.where(kind: "crew_rider_changed").last
    assert_match "Kiran Rider", alert.title
    assert_equal 2, @crew.reload.group_size

    @crew.update_columns(accepted_at: Time.current)
    answer users(:sam), @dec31, "maybe"
    alert = users(:alex).notifications.where(kind: "crew_rider_changed").last
    assert_match "the price may change", alert.body
    assert_equal 2, @crew.reload.group_size # an accepted plan isn't changed behind the team's back
  end

  test "joining after the date is chosen means confirming that date" do
    answer users(:sam), @dec31, "yes"
    answer users(:alex), @dec31, "yes"
    sign_in_as users(:alex)
    post choose_crew_date_path(@crew.crew_token, @dec31)
    @kiran.destroy!

    sign_in_as users(:kiran)
    get new_crew_membership_path(@crew.crew_token)
    assert_select "input[type=checkbox][name='crew_member[confirms_date]'][required]"
    details = { bike_model: "KTM 390 Duke", experience: "advanced", emergency_name: "Priya",
                emergency_phone: "+919000011111", blood_group: "O+" }
    post crew_membership_path(@crew.crew_token), params: { crew_member: details }
    assert_response :unprocessable_entity
    post crew_membership_path(@crew.crew_token), params: { crew_member: details.merge(confirms_date: "1") }
    member = @crew.crew_members.find_by!(user: users(:kiran))
    assert_equal "yes", @dec31.reload.answer_for(member)
  end

  test "the lead sets an answer-by date and riders who haven't answered get one reminder" do
    sign_in_as users(:alex)
    patch crew_answer_by_path(@crew.crew_token), params: { answer_by: (Date.current + 5.years).iso8601 }
    assert_nil @crew.reload.answer_by
    patch crew_answer_by_path(@crew.crew_token), params: { answer_by: (Date.current + 1.day).iso8601 }
    assert_equal Date.current + 1.day, @crew.reload.answer_by

    answer users(:sam), @dec31, "yes"
    answer users(:sam), @jan7, "no"
    assert_includes GroupEnquiry.due_for_answer_reminder, @crew
    @crew.send_answer_reminders!
    assert users(:kiran).notifications.exists?(kind: "crew_answer_reminder")
    assert users(:alex).notifications.exists?(kind: "crew_answer_reminder")
    refute users(:sam).notifications.exists?(kind: "crew_answer_reminder") # Sam answered everything
    refute_includes GroupEnquiry.due_for_answer_reminder, @crew # once only
  end
end
