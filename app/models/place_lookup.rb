# Every Indian city and town riders can pick in a town box, and their map points.
#   config/india_places.tsv   ~6,400 cities and towns (GeoNames + countries-states-cities-database,
#                             built by script/build_india_places.py), largest first
#   config/indian_places.yml  our own riding stops and other names (Keylong, Jispa, Sarchu, Bangalore...)
#   partner and ride towns    whatever is in the database
# Only towns we know are accepted on Ride services: "HY" or a typo is not a town, so the rider is
# asked to choose one from the list instead of getting results for some random place.
module PlaceLookup
  Town = Struct.new(:name, :state, :lat, :lng, :population, :aliases, :keys, keyword_init: true) do
    def label = "#{name}, #{state}"
    def to_h_for_list(unique) = { name: name, state: state, value: unique ? name : label, lat: lat, lng: lng }
  end

  module_function

  # "Thrissur" and "Trishur", "Vijayawada" and "Vijaywada": the same letters once spelling habits are evened out.
  def sound(text)
    text.to_s.downcase.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").gsub(/[^a-z]/, "")
        .gsub("ph", "f").gsub("h", "").gsub("w", "v").gsub("z", "j").gsub("oo", "u").gsub("ee", "i")
        .squeeze
  end

  # Consonants only (after the first letter): "Vijaywada" and "Vijayawada" both become "vjyvd".
  def skeleton(text)
    s = sound(text)
    s.empty? ? s : s[0] + s[1..].delete("aeiouy")
  end

  def plain(text)
    text.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase.squish
  end

  def towns
    @towns ||= begin
      list = {}
      File.foreach(Rails.root.join("config/india_places.tsv"), encoding: "UTF-8") do |line|
        next if line.start_with?("#")

        name, state, lat, lng, population, aliases = line.chomp.split("\t")
        list[[ name.downcase, state ]] = Town.new(name: name, state: state, lat: lat.to_f, lng: lng.to_f,
                                                  population: population.to_i, aliases: aliases.to_s.split("|"))
      end
      # Our riding stops: better points, extra names, and a boost so they show up early.
      YAML.load_file(Rails.root.join("config/indian_places.yml")).each do |stop|
        key = [ stop["name"].downcase, stop["state"] ]
        town = list[key] ||= Town.new(name: stop["name"], state: stop["state"], population: 0, aliases: [])
        town.lat, town.lng = stop["lat"], stop["lng"]
        town.aliases = (town.aliases + stop["aliases"].to_a).uniq
        town.population = [ town.population, 50_000 ].max
      end
      list.values.each do |town|
        names = [ town.name, *town.aliases ]
        town.keys = { plain: names.map { |n| plain(n) }, sound: names.map { |n| sound(n) },
                      skeleton: names.map { |n| skeleton(n) } }
        town.freeze
      end.sort_by { |town| -town.population }.freeze
    end
  end

  def names_count
    @names_count ||= towns.map { |town| town.name.downcase }.tally
  end

  def unique_name?(town) = names_count[town.name.downcase] == 1

  # Best matches for what the rider is typing: the name or an old name starts with it, then a
  # word starts with it, then spelled differently. Bigger towns first within each.
  def search(query, limit: 10)
    q = plain(query)
    return [] if q.empty?

    s = sound(q)
    k = skeleton(q)
    scored = towns.filter_map do |town|
      plain_keys = town.keys[:plain]
      tier =
        if plain_keys.any? { |key| key.start_with?(q) } then 0
        elsif plain_keys.any? { |key| key.split(/[\s\-]/).any? { |w| w.start_with?(q) } } then 1
        elsif s.length >= 3 && town.keys[:sound].any? { |key| key.start_with?(s) } then 2
        elsif k.length >= 4 && town.keys[:skeleton].any? { |key| key.start_with?(k) } then 3
        end
      [ tier, town ] if tier
    end
    scored.min_by(limit) { |tier, town| [ tier, -town.population ] }.map(&:last)
  end

  # A town by what is in the box: "Kadapa", "cuddapah", "Aurangabad, Bihar".
  def known(text)
    value = plain(text)
    return if value.empty?

    name, state = value.split(/\s*,\s*/, 2)
    towns.find do |town|
      town.keys[:plain].include?(value) ||
        (state && town.keys[:plain].include?(name) && plain(town.state) == state)
    end
  end

  def find(name)
    town = known(name)
    return [ town.lat, town.lng ] if town

    text = name.to_s.squish
    from_partners(text) || from_rides(text) if text.present?
  end

  # How to show what the rider typed: "bangalore" → "Bengaluru".
  def display_name(name)
    known(name)&.name || name.to_s.squish
  end

  # exact: what was typed is this town's name or other name ("bangalore" → Bengaluru).
  def suggestions_for(query)
    typed = plain(query)
    search(query).map { |town| town.to_h_for_list(unique_name?(town)).merge(exact: town.keys[:plain].include?(typed)) } +
      other_towns_for(query)
  end

  # Partner and ride towns not in the lists (rare), so they can be picked too.
  def other_towns_for(query)
    q = plain(query)
    return [] if q.length < 2

    pattern = "#{ActiveRecord::Base.sanitize_sql_like(q)}%"
    partner = Partner.approved.where("LOWER(city) LIKE ?", pattern).where.not(lat: nil).distinct.pluck(:city, :state)
    ride = Ride.where("LOWER(origin) LIKE ?", pattern).where.not(origin_lat: nil).distinct.pluck(:origin).map { |t| [ t, "" ] }
    (partner + ride).reject { |city, _| known(city) }.uniq { |city, _| city.downcase }.first(3)
                    .map { |city, state| { name: city, state: state.to_s, value: city, exact: city.downcase == q } }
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
