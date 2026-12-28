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

  # Older models riders still own. Recognised by their full model name ("Himalayan 411"), but never
  # guessed from a bare word, so "Himalayan" still means today's Himalayan 450.
  OLDER_MODELS = [
    "Royal Enfield Himalayan 411", "Royal Enfield Classic 500", "Royal Enfield Bullet 500",
    "Royal Enfield Thunderbird 350", "Royal Enfield Thunderbird 500", "Royal Enfield Electra 350",
    "Bajaj Avenger 220", "KTM 390 Adventure X", "Hero Impulse", "Mahindra Mojo"
  ].freeze

  ALIASES = MAKES.flat_map { |make, aliases| aliases.map { |a| [ a, make ] } }
                 .sort_by { |alias_, _| -alias_.length }.freeze # longest first: "royal enfield" before "re"

  # Returns the tidy name, or nil when the make (or a unique model name) isn't recognised.
  def normalize(input)
    text = clean(input)
    return if text.blank? || text.length > 60 || text !~ /\A[[:alnum:] .'\-\/+]+\z/

    text = fix_make_typo(text)
    lower = text.downcase
    exact = (MODELS + OLDER_MODELS).find { |model| model.downcase == lower }
    return exact if exact

    ALIASES.each do |alias_, make|
      next unless lower == alias_ || lower.start_with?("#{alias_} ")

      rest = text[alias_.length..].to_s.strip
      return nil if rest.empty? # a make alone isn't a bike: "RE" → which one?

      candidate = "#{make} #{tidy(rest)}"
      exact = (MODELS + OLDER_MODELS).find { |model| model.casecmp?(candidate) }
      return exact if exact

      # One or two letters off a known model of that make ("Pulser" → Pulsar): use the known spelling.
      close = MODELS.select { |model| model.start_with?("#{make} ") }
                    .find { |model| distance(model.downcase, candidate.downcase) <= 2 }
      return close || candidate
    end

    # A model name without the make, e.g. "Himalayan" or "390 Duke", when exactly one model matches.
    matches = MODELS.select { |model| model.downcase.end_with?(" #{lower}") || model.downcase.include?(" #{lower} ") }
    return matches.first if matches.one?

    # A full older model name without the make: "Himalayan 411" → Royal Enfield Himalayan 411.
    older = OLDER_MODELS.select { |model| model.downcase.end_with?(" #{lower}") }
    older.one? ? older.first : nil
  end

  # The closest known model, for "Did you mean …?" when nothing matched.
  def suggestion(input)
    lower = clean(input).downcase
    return if lower.length < 3

    score = lambda do |model|
      full = model.downcase
      short = full.delete_prefix("#{make_of(model).downcase} ")
      prefixes = [ lower.length - 1, lower.length, lower.length + 1 ].map { |n| distance(short[0, n], lower) + 1 }
      [ distance(full, lower), distance(short, lower), *prefixes ].min
    end
    best = MODELS.min_by(&score)
    best if best && score.(best) <= [ 2, lower.length / 4 ].max
  end

  def make_of(model)
    MAKES.keys.select { |make| model.start_with?("#{make} ") }.max_by(&:length).to_s
  end

  # For "My bike isn't in the list": keep what the rider typed, as long as it looks like a bike name
  # (letters, maybe numbers, 3–60 characters) and isn't a make on its own.
  def acceptable_as_typed?(input)
    text = clean(input)
    text.length.between?(3, 60) && text.match?(/[[:alpha:]]/) && text.match?(/\A[[:alnum:] .'\-\/+]+\z/) &&
      ALIASES.none? { |alias_, _| text.casecmp?(alias_) }
  end

  private
    # Phones add dashes and riders add brackets: "Royal Enfield – 411 (Scram)" → "Royal Enfield 411 Scram".
    def clean(input)
      input.to_s.unicode_normalize(:nfkc).tr("\u2010\u2011\u2012\u2013\u2014\u2015", "-")
           .gsub(/[(),;:]/, " ").gsub(/\s+-\s+/, " ").squish
    end

    # "Royal Enfeild 411", "Kawasaky Ninja": a make spelled one or two letters off is still that make.
    def fix_make_typo(text)
      words = text.split(" ")
      [ 2, 1 ].each do |n|
        next if words.size < n

        head = words.first(n).join(" ").downcase
        next if head.length < 5 || ALIASES.any? { |alias_, _| alias_ == head }

        alias_, = ALIASES.find { |a, _| a.length >= 5 && a.count(" ") == n - 1 && distance(a, head) <= (a.length >= 8 ? 2 : 1) }
        return ([ alias_ ] + words.drop(n)).join(" ") if alias_
      end
      text
    end

    # Levenshtein distance, counting a swap of two neighbouring letters as one change.
    def distance(a, b)
      return b.length if a.empty?
      return a.length if b.empty?

      rows = Array.new(a.length + 1) { |i| Array.new(b.length + 1) { |j| i.zero? ? j : (j.zero? ? i : 0) } }
      (1..a.length).each do |i|
        (1..b.length).each do |j|
          cost = a[i - 1] == b[j - 1] ? 0 : 1
          rows[i][j] = [ rows[i - 1][j] + 1, rows[i][j - 1] + 1, rows[i - 1][j - 1] + cost ].min
          if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]
            rows[i][j] = [ rows[i][j], rows[i - 2][j - 2] + 1 ].min
          end
        end
      end
      rows[a.length][b.length]
    end

    # "classic 350" → "Classic 350", keeps codes like "NS200", "RC" and "GS" as typed in capitals.
    def tidy(rest)
      rest.split(" ").map { |word| word.match?(/\d/) || word.length <= 3 ? word.upcase : word.capitalize }.join(" ")
    end
end
