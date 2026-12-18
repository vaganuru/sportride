# Creates in-app notifications (written in each rider's language). Each one is then
# sent by email / WhatsApp / SMS in the background when those channels are set up.
module Notifier
  extend self

  def request_received(ride_request)
    ride = ride_request.ride
    deliver ride_request.user, :request_received, url: routes.ride_requests_path,
            ride: ride.title, status: status_name(ride_request.user, ride_request.status)
  end

  def new_request(organizer, ride_request)
    deliver organizer, :new_request, url: routes.admin_ride_ride_requests_path(ride_request.ride),
            ride: ride_request.ride.title, name: ride_request.user.name
  end

  def decision(ride_request)
    deliver ride_request.user, ride_request.status.to_sym, url: routes.ride_path(ride_request.ride),
            ride: ride_request.ride.title
  end

  def group_enquiry(organizer, enquiry)
    deliver organizer, :group_enquiry, url: routes.admin_group_enquiries_path,
            name: enquiry.name, size: enquiry.group_size
  end

  def ride_changed(rider, ride)
    deliver rider, :ride_changed, url: routes.ride_path(ride), ride: ride.title, when: when_text(rider, ride)
  end

  def ride_cancelled(rider, ride)
    deliver rider, :ride_cancelled, url: routes.ride_path(ride), ride: ride.title
  end

  def reminder(rider, ride)
    deliver rider, :reminder, url: routes.ride_path(ride), ride: ride.title, when: when_text(rider, ride),
            start: ride.origin
  end

  private
    def routes
      Rails.application.routes.url_helpers
    end

    def deliver(user, kind, url:, **values)
      I18n.with_locale(user.locale.presence || I18n.default_locale) do
        user.notifications.create!(
          kind: kind.to_s, url: url,
          title: I18n.t("notifications.kinds.#{kind}.title", **values),
          body: I18n.t("notifications.kinds.#{kind}.body", **values)
        )
      end
    end

    def status_name(user, status)
      I18n.t("statuses.#{status}", locale: user.locale, default: status.to_s.humanize)
    end

    def when_text(user, ride)
      I18n.l(ride.starts_at, format: :ride, locale: user.locale)
    end
end
