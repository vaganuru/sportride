module ApplicationHelper
  STATUS_CLASSES = {
    "pending" => "bg-amber-100 text-amber-800",
    "confirmed" => "bg-green-100 text-green-800",
    "waitlisted" => "bg-blue-100 text-blue-800",
    "declined" => "bg-red-100 text-red-800",
    "cancelled" => "bg-gray-200 text-gray-700",
    "draft" => "bg-gray-100 text-gray-700",
    "announced" => "bg-green-100 text-green-800"
  }.freeze

  def status_badge(status)
    tag.span(status.to_s.humanize, class: "badge #{STATUS_CLASSES.fetch(status.to_s, 'bg-gray-100 text-gray-700')}")
  end

  CURRENCY_UNITS = { "EUR" => "€", "INR" => "₹" }.freeze

  def euros(cents)
    money(cents, "EUR")
  end

  # €45.00 / ₹45,000 (whole rupees shown without decimals)
  def money(cents, currency)
    amount = cents.to_i / 100.0
    precision = currency == "INR" && (cents.to_i % 100).zero? ? 0 : 2
    number_to_currency(amount, unit: CURRENCY_UNITS.fetch(currency, "#{currency} "), format: "%u%n", precision: precision)
  end

  def ride_price(ride)
    money(ride.price_cents, ride.currency)
  end

  def region_label(region)
    { "india" => "India", "europe" => "Europe" }.fetch(region.to_s, region.to_s.humanize)
  end

  # Data for the Leaflet map controller (public ride facts only, never rider locations).
  def ride_map_data(rides, admin: false)
    rides.select(&:mapped?).map do |ride|
      {
        id: ride.id,
        title: ride.title,
        url: admin ? edit_admin_ride_path(ride) : ride_path(ride),
        when: ride.starts_at ? ride_time(ride.starts_at) : "",
        price: ride_price(ride),
        status: ride.status,
        start: ride.start_point,
        finish: ride.end_point,
        route: ride.route_line
      }
    end
  end

  def ride_time(time)
    l(time, format: "%a %-d %b %Y · %H:%M")
  end

  def nav_link(label, path)
    active = current_page?(path)
    link_to label, path, class: [ "rounded-md px-3 py-2 text-sm font-medium",
                                  active ? "bg-gray-900 text-white" : "text-gray-300 hover:bg-gray-700 hover:text-white" ]
  end
end
