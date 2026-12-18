import { Controller } from "@hotwired/stimulus"

// "Save for offline": stores this ride page so it opens without signal.
// Map tiles already shown on the page are kept by the service worker.
export default class extends Controller {
  static values = { savedText: String, failedText: String }

  connect() {
    if (!("caches" in window) || !("serviceWorker" in navigator)) this.element.hidden = true
  }

  async save() {
    try {
      const cache = await caches.open("tn-pages-v1")
      const response = await fetch(window.location.pathname, { credentials: "same-origin" })
      if (!response.ok) throw new Error(response.status)
      await cache.put(window.location.pathname, response)
      this.element.textContent = `✓ ${this.savedTextValue}`
      this.element.disabled = true
    } catch (error) {
      this.element.textContent = this.failedTextValue
    }
  }
}
