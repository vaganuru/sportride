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

  def partner_applied(organizer, partner)
    deliver organizer, :partner_applied, url: routes.admin_partners_path(status: "applied"),
            name: partner.name, place: partner.place
  end

  def crew_proposal(rider, enquiry)
    deliver rider, :crew_proposal, url: routes.crew_path(enquiry.crew_token, anchor: "proposal"),
            route: enquiry.proposal_route, price: ApplicationController.helpers.money(enquiry.proposal_price_cents, enquiry.currency)
  end

  def crew_ride_ready(rider, enquiry, ride)
    deliver rider, :crew_ride_ready, url: routes.ride_path(ride), route: enquiry.proposal_route,
            when: when_text(rider, ride)
  end

  def crew_ride_again(rider, enquiry)
    deliver rider, :crew_ride_again, url: routes.crew_path(enquiry.crew_token),
            name: enquiry.user&.first_name || enquiry.name.to_s.split.first
  end

  # A rider wrote to the ThumpNation team from the crew page (or changed the request).
  def crew_team_message(organizer, message)
    enquiry = message.group_enquiry
    deliver organizer, :crew_team_message, url: routes.admin_group_enquiry_path(enquiry, anchor: "conversation"),
            name: message.user.name, crew: enquiry.name, text: message.body.truncate(140)
  end

  # The ThumpNation team answered on the crew page.
  def crew_team_reply(rider, message)
    deliver rider, :crew_team_reply, url: routes.crew_path(message.group_enquiry.crew_token, anchor: "team"),
            text: message.body.truncate(140)
  end

  def crew_date_chosen(rider, enquiry, by)
    deliver rider, :crew_date_chosen, url: routes.crew_path(enquiry.crew_token, anchor: "dates"),
            name: by.first_name, date: I18n.l(enquiry.preferred_date)
  end

  def crew_date_nudge(rider, enquiry, dates)
    deliver rider, :crew_date_nudge, url: routes.crew_path(enquiry.crew_token, anchor: "dates"),
            name: enquiry.user&.first_name.to_s, dates: dates.map { |d| I18n.l(d) }.join(", ")
  end

  # Someone changed their answer for the chosen date. If a plan is already accepted, the price may change.
  def crew_rider_changed(lead, member, option, answer)
    enquiry = option.group_enquiry
    I18n.with_locale(lead.locale.presence || I18n.default_locale) do
      deliver lead, :crew_rider_changed, url: routes.crew_path(enquiry.crew_token, anchor: "dates"),
              name: member.user.name, date: I18n.l(option.starts_on), answer: I18n.t("crew.answers.#{answer}_long"),
              riders: option.tally["yes"], extra: enquiry.accepted_at ? I18n.t("crew.answers.tell_team") : ""
    end
  end

  def crew_lead_handed(new_lead, enquiry, by)
    deliver new_lead, :crew_lead_handed, url: routes.crew_path(enquiry.crew_token), name: by.first_name
  end

  def crew_answer_reminder(rider, enquiry)
    deliver rider, :crew_answer_reminder, url: routes.crew_path(enquiry.crew_token, anchor: "dates"),
            name: enquiry.user&.first_name.to_s, date: I18n.l(enquiry.answer_by)
  end

  def crew_joined(lead, member)
    enquiry = member.group_enquiry
    deliver lead, :crew_joined, url: routes.crew_path(enquiry.crew_token),
            name: member.user.name, total: enquiry.crew_members.count
  end

  # Confirmed → pay within 24 h to keep the seat. The message carries the payment link / UPI ID
  # so it works from WhatsApp too.
  def payment_due(ride_request)
    ride = ride_request.ride
    user = ride_request.user
    deliver user, :payment_due, url: routes.ride_requests_path,
            ride: ride.title, amount: money(ride_request.amount_cents, ride.currency),
            due: I18n.l(ride_request.payment_due_at, format: :ride, locale: user.locale),
            how: how_to_pay(user, ride)
  end

  def payment_received(ride_request)
    ride = ride_request.ride
    deliver ride_request.user, :payment_received, url: routes.booking_slip_path(ride_request.slip_token),
            ride: ride.title, amount: money(ride_request.amount_cents, ride.currency)
  end

  def hold_released(ride_request)
    deliver ride_request.user, :hold_released, url: routes.ride_path(ride_request.ride), ride: ride_request.ride.title
  end

  def booking_cancelled(ride_request)
    ride = ride_request.ride
    deliver ride_request.user, :booking_cancelled, url: routes.ride_requests_path, ride: ride.title,
            refund: money(ride_request.refund_cents.to_i, ride.currency), percent: ride_request.refund_percent.to_i
  end

  def refund_sent(ride_request)
    ride = ride_request.ride
    deliver ride_request.user, :refund_sent, url: routes.ride_requests_path, ride: ride.title,
            refund: money(ride_request.refund_cents.to_i, ride.currency)
  end

  def ride_postponed(rider, ride)
    deliver rider, :ride_postponed, url: routes.ride_requests_path, ride: ride.title,
            when: when_text(rider, ride), reason: reason_text(rider, ride)
  end

  def ride_changed(rider, ride)
    deliver rider, :ride_changed, url: routes.ride_path(ride), ride: ride.title, when: when_text(rider, ride)
  end

  def ride_cancelled(rider, ride)
    deliver rider, :ride_cancelled, url: routes.ride_path(ride), ride: ride.title, reason: reason_text(rider, ride)
  end

  def review_invite(rider, ride)
    deliver rider, :review_invite, url: routes.ride_path(ride, anchor: "reviews"), ride: ride.title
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

    def money(cents, currency)
      ApplicationController.helpers.money(cents, currency)
    end

    def how_to_pay(user, ride)
      I18n.with_locale(user.locale) do
        parts = []
        parts << I18n.t("bookings.pay_link", link: ride.payment_link) if ride.payment_link.present?
        parts << I18n.t("bookings.pay_upi", upi: ride.payment_upi_id) if ride.payment_upi_id.present?
        parts.empty? ? I18n.t("bookings.pay_details_follow") : parts.join(" ")
      end
    end

    def reason_text(user, ride)
      return "" if ride.change_reason.blank?

      I18n.t("bookings.reason", reason: ride.change_reason, locale: user.locale)
    end

    def status_name(user, status)
      I18n.t("statuses.#{status}", locale: user.locale, default: status.to_s.humanize)
    end

    def when_text(user, ride)
      I18n.l(ride.starts_at, format: :ride, locale: user.locale)
    end
end
