# Creates or updates the ThumpNation admin from environment variables, so the
# password never lives in the (public) repository.
#   ADMIN_EMAIL     defaults to KSK@thumpnation.in
#   ADMIN_PASSWORD  required; at least 8 characters
namespace :admin do
  desc "Create or update the admin account from ADMIN_EMAIL / ADMIN_PASSWORD"
  task ensure: :environment do
    email = ENV.fetch("ADMIN_EMAIL", "KSK@thumpnation.in").strip.downcase
    password = ENV["ADMIN_PASSWORD"].to_s

    if password.empty?
      puts "[admin:ensure] ADMIN_PASSWORD not set; skipping"
      next
    end

    user = User.find_or_initialize_by(email_address: email)
    user.name = "KSK" if user.name.blank?
    user.role = "organizer"
    user.suspended_at = nil
    user.email_verified_at ||= Time.current
    user.password = password
    user.experience_level ||= User::EXPERIENCE_LEVELS.last
    user.consent = true if user.new_record?

    if password.length < 8
      puts "[admin:ensure] ADMIN_PASSWORD must be at least 8 characters; skipping"
      next
    end

    # Profile rules (emergency contact, medical consent) are for riders requesting seats;
    # they must never stop the admin's own sign-in details from being updated.
    if user.save(validate: false)
      puts "[admin:ensure] admin #{email} ready"
    else
      puts "[admin:ensure] could not save #{email}: #{user.errors.full_messages.to_sentence}"
    end
  end
end
