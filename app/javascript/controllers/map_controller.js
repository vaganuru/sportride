import { Controller } from "@hotwired/stimulus"
import { L, COLORS, createMap, pointMarker, ridePopup } from "../maps/leaflet_setup"

// Read-only map of rides.
//   rides:  [{ id, title, url, when, price, status, start:[lat,lng], finish:[lat,lng]|null, route:[[lat,lng],...] }]
//   detail: true → one ride: draw start, finish and route line; false → start markers for many rides.
// Same colours as the dots next to each service in the page lists.
const SERVICE_COLORS = {
  stay: "#7C3AED", food: "#F97316", mechanic: "#2563EB", rental: "#0D9488",
  fuel: "#374151", medical: "#DC2626", insurer: "#15803D"
}

export default class extends Controller {
  static values = { rides: Array, detail: Boolean, you: Array, youLabel: String, services: Array }

  connect() {
    this.map = createMap(this.element)
    const bounds = L.latLngBounds([])

    this.ridesValue.forEach((ride) => {
      if (!ride.start) return
      const color = ride.status === "draft" ? COLORS.draft : COLORS.start

      if (this.detailValue && ride.route && ride.route.length > 1) {
        const line = L.polyline(ride.route, { color: COLORS.route, weight: 4, opacity: 0.85 }).addTo(this.map)
        bounds.extend(line.getBounds())
        ride.route.slice(1, -1).forEach((p) => pointMarker(p, COLORS.waypoint, 4).addTo(this.map))
      }

      pointMarker(ride.start, color).addTo(this.map).bindPopup(ridePopup(ride))
      bounds.extend(ride.start)

      if (this.detailValue && ride.finish) {
        pointMarker(ride.finish, COLORS.finish).addTo(this.map).bindTooltip("Finish")
        bounds.extend(ride.finish)
      }
    })

    // Ride services: stays, food, mechanics, rentals, fuel, medical help.
    this.servicesValue.forEach((service) => {
      L.circleMarker(service.point, { radius: 6, color: "#FFFFFF", weight: 2, fillColor: SERVICE_COLORS[service.kind] || "#6B7280", fillOpacity: 1 })
        .addTo(this.map)
        .bindTooltip(`${service.name} · ${service.label}`)
      bounds.extend(service.point)
    })

    // "You are here": the point the ride list is sorted from.
    if (this.youValue.length === 2) {
      L.circleMarker(this.youValue, { radius: 9, color: "#FFFFFF", weight: 3, fillColor: "#2563EB", fillOpacity: 1 })
        .addTo(this.map)
        .bindTooltip(this.youLabelValue || "You are here", { permanent: true, direction: "top", offset: [0, -8] })
      bounds.extend(this.youValue)
    }

    if (bounds.isValid()) this.map.fitBounds(bounds, { padding: [30, 30], maxZoom: 10 })
    // Leaflet measures its container on creation; re-measure after layout settles.
    requestAnimationFrame(() => this.map && this.map.invalidateSize())
  }

  disconnect() {
    this.map?.remove()
    this.map = null
  }
}
