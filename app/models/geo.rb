# Great-circle distances for "rides near me" and route length estimates.
module Geo
  EARTH_RADIUS_KM = 6371.0

  module_function

  # a, b: [lat, lng] in degrees. Returns kilometres.
  def km(a, b)
    lat1, lng1 = a.map { |v| v.to_f * Math::PI / 180 }
    lat2, lng2 = b.map { |v| v.to_f * Math::PI / 180 }
    h = Math.sin((lat2 - lat1) / 2)**2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin((lng2 - lng1) / 2)**2
    2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(h))
  end

  # Length of a polyline of [lat, lng] points, in kilometres.
  def path_km(points)
    points.each_cons(2).sum { |a, b| km(a, b) }
  end

  # Closest distance (km) from a point to a polyline, checking every ~step_km along each stretch.
  def km_to_path(point, path, step_km: 5)
    return km(point, path.first) if path.size == 1

    path.each_cons(2).flat_map do |a, b|
      steps = [ (km(a, b) / step_km).ceil, 1 ].max
      (0..steps).map do |i|
        t = i.to_f / steps
        km(point, [ a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t ])
      end
    end.min
  end

  def valid_point?(lat, lng)
    lat.is_a?(Numeric) && lng.is_a?(Numeric) && lat.between?(-90, 90) && lng.between?(-180, 180)
  end
end
