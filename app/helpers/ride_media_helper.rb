# Photos from real ThumpNation rides, as <picture> with WebP and JPEG in two sizes each.
module RideMediaHelper
  PHOTOS = {
    crew: { sizes: [ 800, 1600 ], width: 1600, height: 1094 },
    solo: { sizes: [ 600, 1200 ], width: 1200, height: 1600 },
    road: { sizes: [ 600, 1200 ], width: 1200, height: 675 }
  }.freeze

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
