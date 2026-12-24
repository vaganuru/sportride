module Admin
  # Tester feedback, analysed with the Kano method. CSV download for deeper analysis.
  class FeedbackResponsesController < BaseController
    def index
      @responses = FeedbackResponse.order(created_at: :desc)
      respond_to do |format|
        format.html do
          @total = @responses.size
          @kano = FeedbackResponse.kano_results(@responses)
          @tasks = FeedbackResponse::TASKS.index_with { |task| @responses.map { |r| r.tasks[task] }.tally }
          @ease = @responses.average(:ease)&.round(1)
          scores = @responses.pluck(:recommend)
          @nps = scores.empty? ? nil : (((scores.count { |s| s >= 9 } - scores.count { |s| s <= 6 }) * 100.0) / scores.size).round
          @would_book = @responses.pluck(:would_book).tally
          @favourites = @responses.pluck(:favourite).tally.sort_by { |_, n| -n }
          @never = @responses.flat_map(&:never_use).tally.sort_by { |_, n| -n }
          @comments = @responses.select { |r| r.comment_confusing || r.comment_missing || r.comment_other }.first(50)
        end
        format.csv { send_data csv, filename: "thumpnation-feedback-#{Date.current}.csv" }
      end
    end

    private
      def csv
        require "csv"
        CSV.generate do |rows|
          rows << %w[submitted experience group_rides device bike ease would_book recommend favourite never_use] +
                  FeedbackResponse::TASKS.map { |t| "task_#{t}" } +
                  FeedbackResponse::FEATURES.flat_map { |f| [ "#{f}_with", "#{f}_without", "#{f}_kano" ] } +
                  %w[confusing missing other]
          @responses.each do |r|
            rows << [ r.created_at.to_date, r.experience, r.group_rides, r.device, r.bike, r.ease, r.would_book, r.recommend,
                      r.favourite, r.never_use.join(" ") ] +
                    FeedbackResponse::TASKS.map { |t| r.tasks[t] } +
                    FeedbackResponse::FEATURES.flat_map { |f| [ r.kano_with[f], r.kano_without[f], r.kano_group(f) ] } +
                    [ r.comment_confusing, r.comment_missing, r.comment_other ]
          end
        end
      end
  end
end
