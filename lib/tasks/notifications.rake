namespace :notifications do
  desc "Remind confirmed riders about rides starting in the next 48 hours, and ask riders back from a ride to share photos (run hourly as a Render cron job)"
  task send_reminders: :environment do
    count = 0
    RideRequest.due_for_reminder.includes(:user, :ride).find_each do |ride_request|
      ride_request.send_reminder!
      count += 1
    end
    puts "[notifications] sent #{count} reminder(s)"
    Rake::Task["notifications:invite_stories"].invoke
  end

  desc "Ask riders who finished a ride to share their photos and story"
  task invite_stories: :environment do
    count = 0
    RideRequest.due_for_review_invite.includes(:user, :ride).find_each do |ride_request|
      count += 1 if ride_request.send_review_invite!
    end
    puts "[notifications] sent #{count} ride story invite(s)"
  end
end
