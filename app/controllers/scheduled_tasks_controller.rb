# Runs the time-based jobs: release unpaid seats after the 24-hour hold, ride reminders,
# and ride story invites. A free GitHub Actions schedule calls this every 10 minutes
# (.github/workflows/scheduled-tasks.yml), which also keeps the free Render app awake.
#
# Safe to call by anyone: every job only acts on what is due and records what it did,
# so extra calls change nothing. Runs at most once every 5 minutes.
class ScheduledTasksController < ApplicationController
  allow_unauthenticated_access
  skip_forgery_protection

  MIN_INTERVAL = 5.minutes
  @@last_run_at = nil
  @@lock = Mutex.new

  def create
    ran = @@lock.synchronize do
      next false if @@last_run_at && @@last_run_at > MIN_INTERVAL.ago

      @@last_run_at = Time.current
      true
    end
    return render(plain: "skipped: ran recently\n") unless ran

    released = RideRequest.release_expired_holds!
    reminders = 0
    RideRequest.due_for_reminder.includes(:user, :ride).find_each { |r| r.send_reminder!; reminders += 1 }
    invites = 0
    RideRequest.due_for_review_invite.includes(:user, :ride).find_each { |r| invites += 1 if r.send_review_invite! }

    crews = 0
    GroupEnquiry.due_for_answer_reminder.find_each { |enquiry| enquiry.send_answer_reminders!; crews += 1 }

    render plain: "ok: released #{released}, reminders #{reminders}, story invites #{invites}, crew date reminders #{crews}\n"
  end
end
