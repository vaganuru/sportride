# Tester feedback after trying the app (Kano method). Open to everyone; linked to the member when signed in.
class FeedbackResponsesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_feedback_path, alert: t("feedback.too_many") }

  def new
    @feedback = FeedbackResponse.new
  end

  def create
    resume_session
    @feedback = FeedbackResponse.new(feedback_params.merge(user: Current.user, locale: I18n.locale.to_s))
    if @feedback.save
      redirect_to root_path, notice: t("feedback.thanks")
    else
      flash.now[:alert] = t("feedback.incomplete")
      render :new, status: :unprocessable_entity
    end
  end

  private
    def feedback_params
      params.require(:feedback_response).permit(
        :experience, :group_rides, :device, :bike, :ease, :favourite, :would_book, :recommend,
        :comment_confusing, :comment_missing, :comment_other,
        tasks: FeedbackResponse::TASKS, kano_with: FeedbackResponse::FEATURES,
        kano_without: FeedbackResponse::FEATURES, never_use: []
      )
    end
end
