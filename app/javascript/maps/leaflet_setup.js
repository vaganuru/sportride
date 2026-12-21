import L from "leaflet"

// Shared Leaflet helpers. Tile providers ask for attribution, which Leaflet shows bottom-right.
export const OSM_TILES = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
export const OSM_ATTRIBUTION = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
const TOPO_TILES = "https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png"
const TOPO_ATTRIBUTION = 'Map data &copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors, SRTM | Style &copy; <a href="https://opentopomap.org">OpenTopoMap</a> (CC-BY-SA)'

export const COLORS = { start: "#16a34a", finish: "#dc2626", route: "#F29A1F", casing: "#17202B", waypoint: "#F29A1F", draft: "#6b7280" }

export function createMap(element, { center = [22.5, 79], zoom = 4 } = {}) {
  element.innerHTML = ""
  const map = L.map(element, { scrollWheelZoom: false, worldCopyJump: true, zoomControl: true }).setView(center, zoom)
  const street = L.tileLayer(OSM_TILES, { maxZoom: 18, attribution: OSM_ATTRIBUTION }).addTo(map)
  const terrain = L.tileLayer(TOPO_TILES, { maxZoom: 17, subdomains: "abc", attribution: TOPO_ATTRIBUTION })
  L.control.layers({ "Map": street, "Terrain": terrain }, null, { position: "topright", collapsed: false }).addTo(map)
  // Scroll-zoom only once the rider clicks into the map, so the page still scrolls normally.
  map.once("focus click", () => map.scrollWheelZoom.enable())
  return map
}

// Circle markers avoid Leaflet's default PNG icons (which break under bundlers).
export function pointMarker(latlng, color, radius = 8) {
  return L.circleMarker(latlng, { radius, color: "#ffffff", weight: 2, fillColor: color, fillOpacity: 1 })
}

// Build small DOM nodes (never HTML strings) so ride text cannot inject markup.
function el(tag, className, text) {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (text != null) node.textContent = text
  return node
}

// Price-tag pin for the ride list map.
export function priceMarker(latlng, label, { draft = false } = {}) {
  const pin = el("div", `tn-price-pin${draft ? " tn-price-pin--draft" : ""}`, label || "Ride")
  return L.marker(latlng, {
    icon: L.divIcon({ html: pin, className: "tn-divicon", iconSize: null, iconAnchor: [0, 0] }),
    riseOnHover: true, keyboard: true, title: label || "Ride"
  })
}

// Labelled start / finish flag, and numbered stops along the route.
export function flagMarker(latlng, text, kind) {
  const flag = el("div", `tn-flag tn-flag--${kind}`)
  flag.append(el("span", "tn-flag-dot"), el("span", "tn-flag-text", text))
  return L.marker(latlng, { icon: L.divIcon({ html: flag, className: "tn-divicon", iconSize: null, iconAnchor: [9, 9] }), keyboard: false })
}

export function stopMarker(latlng, number) {
  const stop = el("div", "tn-stop", String(number))
  return L.marker(latlng, { icon: L.divIcon({ html: stop, className: "tn-divicon", iconSize: [22, 22], iconAnchor: [11, 11] }), keyboard: false })
}

export const SERVICE_ICONS = { stay: "🛏️", food: "🍲", mechanic: "🔧", rental: "🏍️", fuel: "⛽", medical: "🏥", insurer: "🛡️" }

export function serviceMarker(latlng, kind, color) {
  const badge = el("div", "tn-service", SERVICE_ICONS[kind] || "📍")
  badge.style.borderColor = color
  return L.marker(latlng, { icon: L.divIcon({ html: badge, className: "tn-divicon", iconSize: [30, 30], iconAnchor: [15, 15] }) })
}

// Rider route: dark casing under a saffron line, plus moving dashes that show the direction of travel.
export function routeLine(points) {
  const casing = L.polyline(points, { color: COLORS.casing, weight: 9, opacity: 0.55, lineCap: "round", lineJoin: "round" })
  const line = L.polyline(points, { color: COLORS.route, weight: 5, opacity: 1, lineCap: "round", lineJoin: "round" })
  const flow = L.polyline(points, { color: "#FFFFFF", weight: 2, opacity: 0.9, dashArray: "2 14", className: "tn-route-flow" })
  return L.featureGroup([ casing, line, flow ])
}

// Popup card for a ride.
export function ridePopup(ride) {
  const box = el("div", "tn-popup")
  box.append(el("p", "tn-popup-title", ride.title))
  const meta = [ ride.when, ride.price ].filter(Boolean).join(" · ")
  if (meta) box.append(el("p", "tn-popup-meta", meta))
  const link = el("a", "tn-popup-link", "View ride")
  link.href = ride.url
  box.append(link)
  return box
}

// Small key in the corner for the services shown on the map.
export function serviceLegend(kinds, labels, colors) {
  const control = L.control({ position: "bottomleft" })
  control.onAdd = () => {
    const box = el("div", "tn-legend")
    kinds.forEach((kind) => {
      const row = el("div", "tn-legend-row")
      const icon = el("span", "tn-legend-icon", SERVICE_ICONS[kind] || "📍")
      icon.style.borderColor = colors[kind] || "#6B7280"
      row.append(icon, el("span", null, labels[kind] || kind))
      box.append(row)
    })
    L.DomEvent.disableClickPropagation(box)
    return box
  }
  return control
}

export { L }
