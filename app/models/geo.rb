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

  def valid_point?(lat, lng)
    lat.is_a?(Numeric) && lng.is_a?(Numeric) && lat.between?(-90, 90) && lng.between?(-180, 180)
  end
end
