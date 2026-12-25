# Turns a town a rider picked ("Manali", "Bangalore") into [lat, lng].
# Only towns we know are accepted: our list of riding towns (config/indian_places.yml) and the
# towns of our partners and rides. No guessing: "HY" or a typo is not a town, so the rider is
# asked to choose one from the list instead of getting results for some random place.
module PlaceLookup

  module_function

  def find(name)
    name = name.to_s.squish
    return if name.blank?

    known(name)&.values_at(:lat, :lng) || from_partners(name) || from_rides(name)
  end

  # Known towns, each { name:, state:, aliases:, lat:, lng: }.
  def towns
    @towns ||= YAML.load_file(Rails.root.join("config/indian_places.yml")).map { |town| town.symbolize_keys.freeze }.freeze
  end

  # A town from the list by its name or another name, any case ("hyderabad", "Bangalore").
  def known(name)
    key = name.to_s.squish.downcase
    return if key.empty?

    towns.find { |town| [ town[:name], *town[:aliases] ].any? { |label| label.downcase == key } }
  end

  # How to show what the rider typed: "bangalore" → "Bengaluru".
  def display_name(name)
    known(name)&.dig(:name) || name.to_s.squish
  end

  # Every town the From / Via / To boxes accept: the list plus partner and ride towns not on it.
  def suggestions
    listed = towns.flat_map { |town| [ town[:name], *town[:aliases] ] }.map(&:downcase).to_set
    partner_towns = Partner.approved.where(region: "india").where.not(lat: nil).distinct.pluck(:city, :state)
    ride_towns = Ride.where(region: "india").where.not(origin_lat: nil).distinct.pluck(:origin).map { |town| [ town, "" ] } +
                 Ride.where(region: "india").where.not(destination_lat: nil).distinct.pluck(:destination).map { |town| [ town, "" ] }
    extra = (partner_towns + ride_towns).reject { |city, _| city.blank? || listed.include?(city.downcase) }
                                        .uniq { |city, _| city.downcase }
                                        .map { |city, state| { name: city, state: state.to_s, aliases: [] }.merge(point_of(city)) }
    towns.map { |town| town.slice(:name, :state, :aliases, :lat, :lng) } + extra
  end

  def point_of(name)
    lat, lng = from_partners(name) || from_rides(name)
    lat ? { lat: lat.round(5), lng: lng.round(5) } : {}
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
end
