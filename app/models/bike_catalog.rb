# Recognises the bike a rider types in "What do you ride?".
#   "RE 350"            → "Royal Enfield 350"
#   "re classic 350"    → "Royal Enfield Classic 350"
#   "himalayan"         → "Royal Enfield Himalayan 450"   (a model name alone, when it's unique)
#   "ktm 390 duke"      → "KTM 390 Duke"
# Anything without a known make (or a known model name) is rejected with a helpful message.
module BikeCatalog
  extend self

  # Make => the short forms riders actually type.
  MAKES = {
    "Royal Enfield" => [ "re", "royal enfield", "royalenfield", "enfield", "r.e." ],
    "KTM" => [ "ktm" ], "Bajaj" => [ "bajaj" ], "TVS" => [ "tvs" ], "Hero" => [ "hero", "hero honda" ],
    "Honda" => [ "honda" ], "Yamaha" => [ "yamaha" ], "Suzuki" => [ "suzuki" ], "Kawasaki" => [ "kawasaki", "kawa" ],
    "BMW" => [ "bmw" ], "Harley-Davidson" => [ "harley-davidson", "harley davidson", "harley", "hd", "h-d" ],
    "Triumph" => [ "triumph" ], "Ducati" => [ "ducati" ], "Jawa" => [ "jawa" ], "Yezdi" => [ "yezdi" ],
    "Benelli" => [ "benelli" ], "Husqvarna" => [ "husqvarna", "husky" ], "Aprilia" => [ "aprilia" ],
    "Moto Guzzi" => [ "moto guzzi", "guzzi" ], "Indian" => [ "indian" ], "CFMoto" => [ "cfmoto", "cf moto" ],
    "Ultraviolette" => [ "ultraviolette" ], "Revolt" => [ "revolt" ], "Keeway" => [ "keeway" ],
    "Mahindra" => [ "mahindra" ], "Ather" => [ "ather" ], "Ola Electric" => [ "ola electric", "ola" ],
    "Vida" => [ "vida" ], "Vespa" => [ "vespa" ], "Piaggio" => [ "piaggio" ], "Kinetic" => [ "kinetic" ],
    "BSA" => [ "bsa" ], "MV Agusta" => [ "mv agusta" ], "Zontes" => [ "zontes" ], "QJ Motor" => [ "qj motor" ],
    "Hyosung" => [ "hyosung" ], "Norton" => [ "norton" ], "Brixton" => [ "brixton" ], "Okinawa" => [ "okinawa" ],
    "Simple Energy" => [ "simple energy" ], "Tork" => [ "tork" ], "Matter" => [ "matter" ],
    "Rajdoot" => [ "rajdoot" ], "LML" => [ "lml" ], "Lambretta" => [ "lambretta" ], "Kymco" => [ "kymco" ]
  }.freeze

  # Popular models, used for suggestions and for model-only input ("Himalayan").
  MODELS = [
    "Royal Enfield Classic 350", "Royal Enfield Bullet 350", "Royal Enfield Hunter 350", "Royal Enfield Meteor 350",
    "Royal Enfield Himalayan 450", "Royal Enfield Guerrilla 450", "Royal Enfield Scram 411",
    "Royal Enfield Interceptor 650", "Royal Enfield Continental GT 650", "Royal Enfield Super Meteor 650",
    "Royal Enfield Shotgun 650", "Royal Enfield Bear 650",
    "KTM 200 Duke", "KTM 250 Duke", "KTM 390 Duke", "KTM RC 390", "KTM 250 Adventure", "KTM 390 Adventure",
    "Bajaj Pulsar NS200", "Bajaj Pulsar N250", "Bajaj Dominar 400", "Bajaj Avenger 220",
    "TVS Apache RTR 160 4V", "TVS Apache RTR 310", "TVS Apache RR 310", "TVS Ronin",
    "Hero Xpulse 200 4V", "Hero Xtreme 160R", "Hero Mavrick 440", "Hero Splendor Plus",
    "Honda CB350", "Honda H'ness CB350", "Honda CB300R", "Honda NX500", "Honda CB200X",
    "Yamaha R15 V4", "Yamaha MT-15", "Yamaha FZ-S", "Yamaha R3", "Yamaha MT-03",
    "Suzuki Gixxer 250", "Suzuki V-Strom SX", "Suzuki V-Strom 800DE",
    "Kawasaki Ninja 300", "Kawasaki Ninja 650", "Kawasaki Z900", "Kawasaki Versys 650",
    "BMW G 310 GS", "BMW G 310 R", "BMW F 900 GS", "BMW R 1300 GS",
    "Harley-Davidson X440", "Harley-Davidson Nightster", "Harley-Davidson Pan America",
    "Triumph Speed 400", "Triumph Scrambler 400 X", "Triumph Tiger 900",
    "Ducati Scrambler", "Ducati Multistrada V2", "Jawa 42", "Jawa Perak", "Yezdi Adventure", "Yezdi Scrambler",
    "Benelli TRK 502", "Husqvarna Svartpilen 401", "Aprilia RS 457",
    "Mahindra Mojo 300", "Yezdi Roadster", "BSA Gold Star 650", "Bajaj Chetak", "TVS iQube", "TVS Jupiter",
    "Honda Activa 6G", "Suzuki Access 125", "Ather 450X", "Ola S1 Pro", "Vespa VXL 150"
  ].freeze

  ALIASES = MAKES.flat_map { |make, aliases| aliases.map { |a| [ a, make ] } }
                 .sort_by { |alias_, _| -alias_.length }.freeze # longest first: "royal enfield" before "re"

  # Returns the tidy name, or nil when the make (or a unique model name) isn't recognised.
  def normalize(input)
    text = input.to_s.squish
    return if text.blank? || text.length > 60 || text !~ /\A[[:alnum:] .'\-\/+]+\z/

    lower = text.downcase
    exact = MODELS.find { |model| model.downcase == lower }
    return exact if exact

    ALIASES.each do |alias_, make|
      next unless lower == alias_ || lower.start_with?("#{alias_} ")

      rest = text[alias_.length..].to_s.strip
      return nil if rest.empty? # a make alone isn't a bike: "RE" → which one?

      candidate = "#{make} #{tidy(rest)}"
      return MODELS.find { |model| model.casecmp?(candidate) } || candidate
    end

    # A model name without the make, e.g. "Himalayan" or "390 Duke", when exactly one model matches.
    matches = MODELS.select { |model| model.downcase.end_with?(" #{lower}") || model.downcase.include?(" #{lower} ") }
    matches.one? ? matches.first : nil
  end

  # For "My bike isn't in the list": keep what the rider typed, as long as it looks like a bike name
  # (letters, maybe numbers, 3–60 characters) and isn't a make on its own.
  def acceptable_as_typed?(input)
    text = input.to_s.squish
    text.length.between?(3, 60) && text.match?(/[[:alpha:]]/) && text.match?(/\A[[:alnum:] .'\-\/+]+\z/) &&
      ALIASES.none? { |alias_, _| text.casecmp?(alias_) }
  end

  private
    # "classic 350" → "Classic 350", keeps codes like "NS200", "RC" and "GS" as typed in capitals.
    def tidy(rest)
      rest.split(" ").map { |word| word.match?(/\d/) || word.length <= 3 ? word.upcase : word.capitalize }.join(" ")
    end
end
