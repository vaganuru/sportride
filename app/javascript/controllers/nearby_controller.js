import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// "Rides near me". Two ways in:
//   - the button asks the browser for a precise, fresh position (GPS on phones);
//   - the search box finds a town or PIN code (OpenStreetMap Nominatim) when the browser's
//     guess is wrong or location is blocked.
// Either way the point goes only into this one page request (lat/lng, plus how accurate it
// was or the place typed) and is never stored. After locating, the place name is looked up
// so the rider can see where the list is sorted from.
const NOMINATIM = "https://nominatim.openstreetmap.org"

export default class extends Controller {
  static targets = ["button", "status", "query", "place"]
  static values = {
    place: String, located: Boolean,
    findingText: String, blockedText: String, unavailableText: String,
    unsupportedText: String, notFoundText: String
  }

  connect() {
    if (this.locatedValue && !this.placeValue && this.hasPlaceTarget) this.nameThePlace()
  }

  locate() {
    if (!navigator.geolocation) return this.say(this.unsupportedTextValue)

    this.buttonTarget.disabled = true
    this.say(this.findingTextValue, false)
    navigator.geolocation.getCurrentPosition(
      (pos) => this.go(pos.coords.latitude, pos.coords.longitude, { acc: Math.round(pos.coords.accuracy) }),
      (error) => {
        this.buttonTarget.disabled = false
        this.say(error.code === error.PERMISSION_DENIED ? this.blockedTextValue : this.unavailableTextValue)
        this.queryTarget.focus()
      },
      // Precise and fresh: a cached or low-accuracy fix is often a whole town off.
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 }
    )
  }

  async search(event) {
    event.preventDefault()
    const q = this.queryTarget.value.trim()
    if (!q) return this.queryTarget.focus()

    this.say(this.findingTextValue, false)
    try {
      const url = `${NOMINATIM}/search?format=jsonv2&limit=1&addressdetails=1&q=${encodeURIComponent(q)}`
      const response = await fetch(`${url}&accept-language=${this.lang}`)
      const [hit] = await response.json()
      if (!hit) return this.say(this.notFoundTextValue)
      this.go(parseFloat(hit.lat), parseFloat(hit.lon), { place: this.shortName(hit) })
    } catch (error) {
      this.say(this.notFoundTextValue)
    }
  }

  go(lat, lng, extra) {
    const url = new URL(window.location.href)
    url.searchParams.set("lat", lat.toFixed(3)) // ~100 m: plenty to sort rides
    url.searchParams.set("lng", lng.toFixed(3))
    url.searchParams.delete("acc")
    url.searchParams.delete("place")
    Object.entries(extra).forEach(([key, value]) => url.searchParams.set(key, value))
    Turbo.visit(url.toString())
  }

  // Show "Banjara Hills, Hyderabad" instead of "your location".
  async nameThePlace() {
    const url = new URL(window.location.href)
    const lat = url.searchParams.get("lat")
    const lng = url.searchParams.get("lng")
    if (!lat || !lng) return
    try {
      const response = await fetch(`${NOMINATIM}/reverse?format=jsonv2&zoom=14&addressdetails=1&lat=${lat}&lon=${lng}&accept-language=${this.lang}`)
      const hit = await response.json()
      const name = this.shortName(hit)
      if (name) this.placeTarget.textContent = name
    } catch (error) {
      // keep "your location"
    }
  }

  shortName(hit) {
    const a = hit.address || {}
    const local = a.suburb || a.neighbourhood || a.village || a.town
    const city = a.city || a.town || a.county || a.state_district || a.state
    const parts = [ local, city ].filter((part, i, all) => part && all.indexOf(part) === i)
    return (parts.join(", ") || (hit.display_name || "").split(",").slice(0, 2).join(",")).slice(0, 80)
  }

  get lang() {
    return encodeURIComponent(document.documentElement.lang || "en")
  }

  say(text, isError = true) {
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = text
    this.statusTarget.classList.toggle("text-red-700", isError)
    this.statusTarget.classList.toggle("text-gray-600", !isError)
  }
}
