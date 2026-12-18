namespace :notifications do
  desc "Remind confirmed riders about rides starting in the next 48 hours (run hourly as a Render cron job)"
  task send_reminders: :environment do
    count = 0
    RideRequest.due_for_reminder.includes(:user, :ride).find_each do |ride_request|
      ride_request.send_reminder!
      count += 1
    end
    puts "[notifications] sent #{count} reminder(s)"
  end
end
