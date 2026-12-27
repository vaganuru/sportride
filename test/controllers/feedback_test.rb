require "test_helper"

class FeedbackTest < ActionDispatch::IntegrationTest
  def answers(with: "like", without: "dislike")
    { experience: "two_to_5", group_rides: "few", device: "phone", bike: "Classic 350", ease: "4",
      favourite: "offline", would_book: "yes", recommend: "9", never_use: [ "stories" ],
      comment_missing: "Fuel price estimate",
      tasks: FeedbackResponse::TASKS.index_with("easy"),
      kano_with: FeedbackResponse::FEATURES.index_with(with),
      kano_without: FeedbackResponse::FEATURES.index_with(without) }
  end

  test "anyone can send feedback from the footer link" do
    get root_path
    assert_select "footer a[href='#{new_feedback_path}']"
    get new_feedback_path
    assert_response :success
    assert_select "input[type=radio][name='feedback_response[kano_with][route_map]']", 5
    # one step at a time: About you, Try the app, Features 1–5, Features 6–10, Your verdict
    assert_select "form[data-controller=wizard] fieldset[data-wizard-target=step]", 5
    assert_select "button[data-wizard-target=progress]", 5
    assert_match "Feature 1 of 10", response.body

    assert_difference("FeedbackResponse.count") { post feedback_path, params: { feedback_response: answers } }
    assert_redirected_to root_path
    assert_equal "O", FeedbackResponse.last.kano_group("route_map"), "like with + dislike without = better is better"
  end

  test "missing answers are shown, nothing is saved" do
    incomplete = answers
    incomplete[:kano_without] = incomplete[:kano_without].except("insurance")
    assert_no_difference("FeedbackResponse.count") { post feedback_path, params: { feedback_response: incomplete } }
    assert_response :unprocessable_entity
    assert_select "fieldset[data-wizard-target=step] .field_with_errors" # the step with the gap opens first
  end

  test "Kano groups follow the standard table" do
    response = FeedbackResponse.new(kano_with: { "x" => "like" }, kano_without: { "x" => "neutral" })
    assert_equal "A", response.kano_group("x")
    response.kano_with["x"] = "expect"; response.kano_without["x"] = "dislike"
    assert_equal "M", response.kano_group("x")
  end

  test "organisers see the results sorted into Kano groups, and can download them" do
    post feedback_path, params: { feedback_response: answers(with: "neutral", without: "dislike") }
    sign_in_as users(:organizer)
    get admin_feedback_responses_path
    assert_response :success
    assert_match "Must-have", response.body
    assert_match "Fuel price estimate", response.body
    get admin_feedback_responses_path(format: :csv)
    assert_match "route_map_kano", response.body
  end
end
