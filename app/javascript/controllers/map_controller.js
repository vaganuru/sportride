import { Controller } from "@hotwired/stimulus"
import { L, COLORS, createMap, priceMarker, flagMarker, stopMarker, serviceMarker, routeLine, ridePopup, serviceLegend } from "../maps/leaflet_setup"

// Read-only map of rides.
//   rides:  [{ id, title, url, when, price, status, start:[lat,lng], finish:[lat,lng]|null, route:[[lat,lng],...] }]
//   detail: true → one ride: route line, start and finish flags, numbered stops; false → price pins for many rides.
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

      if (this.detailValue) {
        if (ride.route && ride.route.length > 1) {
          const route = routeLine(ride.route).addTo(this.map)
          bounds.extend(route.getBounds())
          ride.route.slice(1, -1).forEach((p, i) => stopMarker(p, i + 1).addTo(this.map))
        }
        flagMarker(ride.start, "Start", "start").addTo(this.map).bindPopup(ridePopup(ride))
        bounds.extend(ride.start)
        if (ride.finish) {
          flagMarker(ride.finish, "Finish", "finish").addTo(this.map)
          bounds.extend(ride.finish)
        }
      } else {
        priceMarker(ride.start, ride.price, { draft: ride.status === "draft" })
          .addTo(this.map).bindPopup(ridePopup(ride), { offset: [20, 0] })
        bounds.extend(ride.start)
      }
    })

    // Ride services: stays, food, mechanics, rentals, fuel, medical help.
    const kinds = []
    const labels = {}
    this.servicesValue.forEach((service) => {
      serviceMarker(service.point, service.kind, SERVICE_COLORS[service.kind] || "#6B7280")
        .addTo(this.map)
        .bindTooltip(`${service.name} · ${service.label}`)
      bounds.extend(service.point)
      if (!kinds.includes(service.kind)) { kinds.push(service.kind); labels[service.kind] = service.label }
    })
    if (kinds.length) serviceLegend(kinds, labels, SERVICE_COLORS).addTo(this.map)

    // "You are here": the point the ride list is sorted from.
    if (this.youValue.length === 2) {
      L.circleMarker(this.youValue, { radius: 9, color: "#FFFFFF", weight: 3, fillColor: "#2563EB", fillOpacity: 1 })
        .addTo(this.map)
        .bindTooltip(this.youLabelValue || "You are here", { permanent: true, direction: "top", offset: [0, -8] })
      bounds.extend(this.youValue)
    }

    if (bounds.isValid()) this.map.fitBounds(bounds, { padding: [40, 40], maxZoom: 10 })
    // Leaflet measures its container on creation; re-measure after layout settles.
    requestAnimationFrame(() => this.map && this.map.invalidateSize())
  }

  disconnect() {
    this.map?.remove()
    this.map = null
  }
}
