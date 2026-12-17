import { Controller } from "@hotwired/stimulus"
import { L, COLORS, createMap, pointMarker } from "../maps/leaflet_setup"

// Admin ride form: click the map to set the start, finish and waypoints.
// Writes to hidden form fields; a place search (OpenStreetMap Nominatim) moves the map.
export default class extends Controller {
  static targets = ["map", "originLat", "originLng", "destLat", "destLng", "route", "modeButton", "summary",
                    "query", "results"]

  connect() {
    this.mode = "start"
    this.points = this.parseRoute()
    const start = this.read(this.originLatTarget, this.originLngTarget)
    this.map = createMap(this.mapTarget, { center: start || [48.1, 11.6], zoom: start ? 8 : 5 })
    this.layer = L.layerGroup().addTo(this.map)
    this.map.on("click", (e) => this.place([round(e.latlng.lat), round(e.latlng.lng)]))
    this.redraw(true)
    this.highlightMode()
    requestAnimationFrame(() => this.map && this.map.invalidateSize())
  }

  disconnect() {
    this.map?.remove()
    this.map = null
  }

  setMode(event) {
    this.mode = event.params.mode
    this.highlightMode()
  }

  clearWaypoints() {
    this.points = []
    this.write()
  }

  clearAll() {
    ;[this.originLatTarget, this.originLngTarget, this.destLatTarget, this.destLngTarget].forEach((t) => (t.value = ""))
    this.points = []
    this.write()
  }

  async search(event) {
    event.preventDefault()
    const q = this.queryTarget.value.trim()
    if (!q) return
    this.resultsTarget.textContent = "Searching…"
    try {
      const url = `https://nominatim.openstreetmap.org/search?format=jsonv2&limit=5&q=${encodeURIComponent(q)}`
      const res = await fetch(url, { headers: { Accept: "application/json" } })
      const places = await res.json()
      this.resultsTarget.replaceChildren()
      if (!places.length) {
        this.resultsTarget.textContent = "No places found."
        return
      }
      places.forEach((p) => {
        const b = document.createElement("button")
        b.type = "button"
        b.className = "block w-full truncate rounded px-2 py-1 text-left text-sm hover:bg-gray-100"
        b.textContent = p.display_name
        b.addEventListener("click", () => {
          this.map.setView([Number(p.lat), Number(p.lon)], 11)
          this.resultsTarget.replaceChildren()
        })
        this.resultsTarget.append(b)
      })
    } catch {
      this.resultsTarget.textContent = "Search is unavailable right now; click the map instead."
    }
  }

  // --- internals ---
  place(latlng) {
    if (this.mode === "start") {
      this.originLatTarget.value = latlng[0]
      this.originLngTarget.value = latlng[1]
      this.mode = "finish"
    } else if (this.mode === "finish") {
      this.destLatTarget.value = latlng[0]
      this.destLngTarget.value = latlng[1]
      this.mode = "waypoint"
    } else if (this.points.length < 50) {
      this.points.push(latlng)
    }
    this.highlightMode()
    this.write()
  }

  write() {
    this.routeTarget.value = JSON.stringify(this.points)
    this.redraw(false)
  }

  redraw(fit) {
    this.layer.clearLayers()
    const start = this.read(this.originLatTarget, this.originLngTarget)
    const finish = this.read(this.destLatTarget, this.destLngTarget)
    const line = [start, ...this.points, finish].filter(Boolean)
    if (line.length > 1) L.polyline(line, { color: COLORS.route, weight: 4 }).addTo(this.layer)
    this.points.forEach((p) => pointMarker(p, COLORS.waypoint, 5).addTo(this.layer))
    if (start) pointMarker(start, COLORS.start).addTo(this.layer).bindTooltip("Start")
    if (finish) pointMarker(finish, COLORS.finish).addTo(this.layer).bindTooltip("Finish")
    if (fit && line.length) this.map.fitBounds(L.latLngBounds(line), { padding: [30, 30], maxZoom: 10 })
    this.summaryTarget.textContent =
      `Start: ${start ? "set" : "not set"} · Finish: ${finish ? "set" : "not set"} · Waypoints: ${this.points.length}`
  }

  highlightMode() {
    this.modeButtonTargets.forEach((b) => {
      const active = b.dataset.mapPickerModeParam === this.mode
      b.classList.toggle("btn-primary", active)
      b.classList.toggle("btn-secondary", !active)
    })
  }

  read(latTarget, lngTarget) {
    const lat = parseFloat(latTarget.value)
    const lng = parseFloat(lngTarget.value)
    return Number.isFinite(lat) && Number.isFinite(lng) ? [lat, lng] : null
  }

  parseRoute() {
    try {
      const pts = JSON.parse(this.routeTarget.value || "[]")
      return Array.isArray(pts) ? pts : []
    } catch {
      return []
    }
  }
}

function round(n) {
  return Math.round(n * 10000) / 10000 // ~10 m
}
