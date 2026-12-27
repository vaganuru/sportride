# Photos from rides and riding life, as <picture> with WebP and JPEG in two sizes each.
module RideMediaHelper
  PHOTOS = {
    crew: { sizes: [ 800, 1600 ], width: 1600, height: 1094 },
    solo: { sizes: [ 600, 1200 ], width: 1200, height: 1600 },
    road: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    coast: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    desert: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    ghats: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    himalaya: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    dhaba: { sizes: [ 600, 1200 ], width: 1200, height: 452 },
    campfire: { sizes: [ 600, 1200 ], width: 1200, height: 675 },
    workshop: { sizes: [ 600, 1200 ], width: 1200, height: 675 }
  }.freeze

  # Pictures for Indian rides without their own photo, chosen by where the ride goes.
  SCENES = %i[himalaya ghats desert coast].freeze
  COAST_TOWNS = %w[goa panaji gokarna varkala kovalam alibaug puducherry kanyakumari visakhapatnam puri ratnagiri
                   malvan udupi murudeshwar karwar kochi mangaluru konkan kozhikode kannur rameswaram].freeze
  SCENE_BY_STATE = {
    "Ladakh" => :himalaya, "Jammu and Kashmir" => :himalaya, "Himachal Pradesh" => :himalaya,
    "Uttarakhand" => :himalaya, "Sikkim" => :himalaya, "Arunachal Pradesh" => :himalaya,
    "Rajasthan" => :desert, "Gujarat" => :desert, "Goa" => :coast,
    "Kerala" => :ghats, "Karnataka" => :ghats, "Maharashtra" => :ghats, "Tamil Nadu" => :ghats
  }.freeze

  def ride_scene(ride)
    return unless ride.region == "india"

    places = [ ride.destination, ride.origin ]
    return :coast if places.any? { |place| COAST_TOWNS.any? { |town| place.to_s.downcase.include?(town) } }

    places.each do |place|
      state = PlaceLookup.known(place.to_s.split(",").first)&.state
      return SCENE_BY_STATE[state] if SCENE_BY_STATE[state]
    end
    SCENES[ride.id.to_i % SCENES.size]
  end

  def ride_photo(name, alt:, sizes: "100vw", **options)
    photo = PHOTOS.fetch(name)
    srcset = ->(ext) { photo[:sizes].map { |w| "#{image_path("riders/ride-#{name}-#{w}.#{ext}")} #{w}w" }.join(", ") }
    tag.picture do
      safe_join([
        tag.source(type: "image/webp", srcset: srcset.("webp"), sizes: sizes),
        image_tag("riders/ride-#{name}-#{photo[:sizes].last}.jpg", srcset: srcset.("jpg"), sizes: sizes, alt: alt,
                  width: photo[:width], height: photo[:height], loading: "lazy", decoding: "async", **options)
      ])
    end
  end
end
