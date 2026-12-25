require "net/http"

# Turns a town a rider typed ("Manali", "HYD", "Bangalore") into [lat, lng].
# Order: our list of riding towns with codes (config/indian_places.yml), partner and ride towns
# (no network), then OpenStreetMap, cached for a month.
module PlaceLookup
  NOMINATIM = "https://nominatim.openstreetmap.org/search".freeze

  module_function

  def find(name)
    name = name.to_s.squish
    return if name.blank?

    known(name)&.values_at(:lat, :lng) || from_partners(name) || from_rides(name) || from_osm(name)
  end

  # Known towns, each { name:, state:, code:, aliases:, lat:, lng: }.
  def towns
    @towns ||= YAML.load_file(Rails.root.join("config/indian_places.yml")).map { |town| town.symbolize_keys.freeze }.freeze
  end

  # A town from the list by its name, another name or its code, any case ("hyd", "Bangalore", "BNG").
  def known(name)
    key = name.to_s.squish.downcase
    return if key.empty?

    towns.find { |town| [ town[:name], town[:code], *town[:aliases] ].any? { |label| label.downcase == key } }
  end

  # How to show what the rider typed: "HYD" → "Hyderabad".
  def display_name(name)
    known(name)&.dig(:name) || name.to_s.squish
  end

  # Suggestions for the From / Via / To boxes: the list plus partner towns that aren't on it.
  def suggestions
    listed = towns.flat_map { |town| [ town[:name], *town[:aliases] ] }.map(&:downcase).to_set
    extra = Partner.approved.where(region: "india").where.not(lat: nil).distinct.pluck(:city, :state)
                   .reject { |city, _| city.blank? || listed.include?(city.downcase) }
                   .map { |city, state| { name: city, state: state.to_s, code: "", aliases: [] } }
    towns.map { |town| town.slice(:name, :state, :code, :aliases) } + extra
  end

  # Start and finish towns of our own rides already have map points.
  def from_rides(name)
    key = name.downcase
    Ride.where("LOWER(origin) = ?", key).where.not(origin_lat: nil).pick(:origin_lat, :origin_lng)&.map(&:to_f) ||
      Ride.where("LOWER(destination) = ?", key).where.not(destination_lat: nil).pick(:destination_lat, :destination_lng)&.map(&:to_f)
  end

  def from_partners(name)
    lat, lng = Partner.where("LOWER(city) = ?", name.downcase).where.not(lat: nil).where.not(lng: nil)
                      .pick(Arel.sql("AVG(lat)"), Arel.sql("AVG(lng)"))
    [ lat.to_f, lng.to_f ] if lat && lng
  end

  def from_osm(name)
    return if Rails.env.test?

    Rails.cache.fetch([ "place-lookup", name.downcase ], expires_in: 30.days, skip_nil: true) do
      uri = URI(NOMINATIM)
      uri.query = URI.encode_www_form(q: name, format: "jsonv2", limit: 1, countrycodes: "in")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 4) do |http|
        http.get(uri.request_uri, "User-Agent" => "ThumpNation ride services (ride@thumpnation.in)")
      end
      hit = JSON.parse(response.body).first if response.is_a?(Net::HTTPSuccess)
      [ hit["lat"].to_f, hit["lon"].to_f ] if hit
    end
  rescue StandardError => error
    Rails.logger.warn("PlaceLookup failed: #{error.class}")
    nil
  end
end
