import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// "Rides near me": asks the browser for the rider's location once and reloads the
// rides list sorted by distance. The location goes only into this one request.
export default class extends Controller {
  static targets = ["button", "status"]

  locate() {
    if (!navigator.geolocation) {
      this.say("Your browser can't share a location. Use the region filters instead.")
      return
    }
    this.buttonTarget.disabled = true
    this.say("Finding your location…")
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const url = new URL(window.location.href)
        url.searchParams.set("lat", pos.coords.latitude.toFixed(3)) // ~100 m precision is plenty
        url.searchParams.set("lng", pos.coords.longitude.toFixed(3))
        Turbo.visit(url.toString())
      },
      () => {
        this.buttonTarget.disabled = false
        this.say("Location not available. Allow location access or use the region filters.")
      },
      { enableHighAccuracy: false, timeout: 10000, maximumAge: 600000 }
    )
  }

  say(text) {
    if (this.hasStatusTarget) this.statusTarget.textContent = text
  }
}
