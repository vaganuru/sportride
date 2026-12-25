import { Controller } from "@hotwired/stimulus"

// Start city: looks the town up on OpenStreetMap (same service as "Rides near me") so the
// organizer gets the exact place. Not finding it never blocks the form.
const NOMINATIM = "https://nominatim.openstreetmap.org"

export default class extends Controller {
  static targets = ["query", "lat", "lng", "status"]
  static values = { finding: String, found: String, notFound: String }

  async find() {
    const q = this.queryTarget.value.trim()
    if (q && this.queryTarget.dataset.picked === q && this.latTarget.value) return this.say("")
    this.latTarget.value = ""
    this.lngTarget.value = ""
    if (!q) return this.say("")

    this.say(this.findingValue)
    try {
      const lang = document.documentElement.lang || "en"
      const response = await fetch(`${NOMINATIM}/search?format=jsonv2&limit=1&addressdetails=1&accept-language=${lang}&q=${encodeURIComponent(q)}`)
      const [hit] = await response.json()
      if (!hit) return this.say(this.notFoundValue)

      this.latTarget.value = parseFloat(hit.lat).toFixed(5)
      this.lngTarget.value = parseFloat(hit.lon).toFixed(5)
      this.say(this.foundValue.replace("%{place}", this.shortName(hit)))
    } catch (error) {
      this.say(this.notFoundValue)
    }
  }

  shortName(hit) {
    const a = hit.address || {}
    const town = a.city || a.town || a.village || a.suburb || a.county || hit.name
    return [town, a.state, a.country].filter(Boolean).join(", ")
  }

  say(text) {
    this.statusTarget.textContent = text
  }
}
