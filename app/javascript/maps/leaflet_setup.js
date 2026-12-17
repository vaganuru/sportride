import L from "leaflet"

// Shared Leaflet helpers. OpenStreetMap tiles; attribution is required by the OSM tile policy.
export const OSM_TILES = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
export const OSM_ATTRIBUTION = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'

export const COLORS = { start: "#16a34a", finish: "#dc2626", route: "#ea580c", waypoint: "#ea580c", draft: "#6b7280" }

export function createMap(element, { center = [48.1, 11.6], zoom = 5 } = {}) {
  element.innerHTML = ""
  const map = L.map(element, { scrollWheelZoom: false, worldCopyJump: true }).setView(center, zoom)
  L.tileLayer(OSM_TILES, { maxZoom: 18, attribution: OSM_ATTRIBUTION }).addTo(map)
  return map
}

// Circle markers avoid Leaflet's default PNG icons (which break under bundlers).
export function pointMarker(latlng, color, radius = 8) {
  return L.circleMarker(latlng, { radius, color: "#ffffff", weight: 2, fillColor: color, fillOpacity: 1 })
}

// Popup built from DOM nodes, never from HTML strings, so ride text cannot inject markup.
export function ridePopup(ride) {
  const box = document.createElement("div")
  const link = document.createElement("a")
  link.href = ride.url
  link.textContent = ride.title
  link.style.fontWeight = "700"
  const meta = document.createElement("div")
  meta.textContent = [ride.when, ride.price].filter(Boolean).join(" · ")
  box.append(link, meta)
  return box
}

export { L }
