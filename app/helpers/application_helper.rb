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
    tag.span(t("statuses.#{status}", default: status.to_s.humanize), class: "badge #{STATUS_CLASSES.fetch(status.to_s, 'bg-gray-100 text-gray-700')}")
  end

  CURRENCY_UNITS = { "EUR" => "€", "INR" => "₹" }.freeze

  def euros(cents)
    money(cents, "EUR")
  end

  # €45.00 / ₹45,000 (whole rupees shown without decimals)
  def money(cents, currency)
    amount = cents.to_i / 100.0
    precision = currency == "INR" && (cents.to_i % 100).zero? ? 0 : 2
    unit = CURRENCY_UNITS.fetch(currency, "#{currency} ")
    return "#{unit}#{indian_grouping(amount, precision)}" if currency == "INR"

    number_to_currency(amount, unit: unit, format: "%u%n", precision: precision)
  end

  # Indian digit grouping: 5,00,000 and 12,50,000 (lakhs and crores).
  def indian_grouping(amount, precision)
    whole, fraction = format("%.#{precision}f", amount.abs).split(".")
    last3 = whole[-3..] || whole
    rest = whole[0...-3].to_s.reverse.scan(/\d{1,2}/).join(",").reverse
    grouped = rest.empty? ? last3 : "#{rest},#{last3}"
    "#{'-' if amount.negative?}#{grouped}#{".#{fraction}" if fraction}"
  end

  def ride_price(ride)
    money(ride.price_cents, ride.currency)
  end

  def region_label(region)
    t("regions.#{region}", default: region.to_s.humanize)
  end

  def season_label(season)
    t("seasons.#{season}", default: season.to_s.humanize)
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
    l(time, format: :ride)
  end

  PARTNER_DOTS = { "stay" => "bg-violet-600", "food" => "bg-orange-500", "mechanic" => "bg-blue-600",
                   "rental" => "bg-teal-600", "fuel" => "bg-gray-700", "medical" => "bg-red-600",
                   "insurer" => "bg-green-700" }.freeze

  def partner_dot(kind)
    PARTNER_DOTS.fetch(kind.to_s, "bg-gray-400")
  end

  # Map markers for partners (public facts only).
  def partner_map_data(partners)
    partners.select(&:point).map do |partner|
      { name: partner.name, kind: partner.kind, label: t("services.kinds.#{partner.kind}"), point: partner.point,
        place: partner.place }
    end
  end

  QUESTION_KEYS = %w[book pay cancel membership insurance blood rental pillion carry altitude private stories].freeze

  # "Talk to us on WhatsApp": the support number comes from the SUPPORT_WHATSAPP setting on Render
  # (international format, e.g. +919876543210). Without it the button is hidden.
  def support_whatsapp_url(about = nil)
    digits = ENV["SUPPORT_WHATSAPP"].to_s.gsub(/\D/, "")
    return if digits.length < 8

    text = [ t("help.whatsapp_hello"), about.presence ].compact.join(" ")
    "https://wa.me/#{digits}?text=#{ERB::Util.url_encode(text)}"
  end

  # Contact page details, set on Render as SUPPORT_EMAIL and SUPPORT_PHONE. Hidden until set.
  # QR code for a upi:// link, so riders on a computer can pay by scanning with their phone.
  def upi_qr_svg(upi_url)
    return if upi_url.blank?

    require "rqrcode"
    svg = RQRCode::QRCode.new(upi_url).as_svg(module_size: 4, standalone: true, use_path: true, viewbox: true)
    svg.sub("<svg ", %(<svg role="img" aria-label="UPI QR code" class="h-auto w-full" )).html_safe
  end

  def support_email
    ENV["SUPPORT_EMAIL"].to_s.strip.presence
  end

  def support_phone
    ENV["SUPPORT_PHONE"].to_s.strip.presence
  end

  def crew_days(count)
    count.to_i == 1 ? t("crew.day_one") : t("crew.days", n: count)
  end

  # Data attributes for the DD-MM-YYYY calendar (datepicker_controller.js),
  # with month and day names in the rider's language.
  def datepicker_data(time: false)
    {
      controller: "datepicker",
      datepicker_time_value: time,
      datepicker_months_value: Array(t("date.month_names")).compact.to_json,
      datepicker_months_short_value: Array(t("date.abbr_month_names")).compact.to_json,
      datepicker_weekdays_value: Array(t("date.day_names")).to_json,
      datepicker_weekdays_short_value: Array(t("date.abbr_day_names")).to_json,
      datepicker_first_day_value: I18n.locale.to_s.in?(%w[de it fr es]) ? 1 : 0
    }
  end

  # Same page in another language (GET pages only; forms fall back to the home page).
  def locale_switch_path(code)
    return root_path(locale: code) unless request.method_symbol.in?(%i[get head])

    query = request.query_parameters.except("locale").merge("locale" => code)
    "#{request.path}?#{query.to_query}"
  end

  # Same page with the language menu switched to India or Europe.
  def region_switch_path(region)
    return root_path(region: region) unless request.method_symbol.in?(%i[get head])

    query = request.query_parameters.except("locale", "region").merge("region" => region)
    "#{request.path}?#{query.to_query}"
  end

  # "300 m" / "4 km" for the near-me accuracy line.
  def rough_distance(metres)
    metres < 1000 ? "#{(metres / 50.0).round * 50} m" : "#{number_with_delimiter((metres / 1000.0).round)} km"
  end

  # Only https links leave the app (payment links typed by organizers).
  def external_https(url)
    url.to_s.start_with?("https://") ? url.to_s : nil
  end

  def stars(rating)
    full = rating.to_f.round
    tag.span("★" * full + "☆" * (5 - full), class: "tracking-tight text-amber-500",
             aria: { label: t("reviews.stars", count: rating.to_f.round(1)) })
  end

  def nav_link(label, path)
    active = current_page?(path)
    link_to label, path, class: [ "rounded-md px-3 py-2 text-sm font-medium",
                                  active ? "bg-gray-900 text-white" : "text-gray-300 hover:bg-gray-700 hover:text-white" ]
  end
end
