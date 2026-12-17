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

  def euros(cents)
    number_to_currency(cents.to_i / 100.0, unit: "€", format: "%u%n")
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
