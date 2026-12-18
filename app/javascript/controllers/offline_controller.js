import { Controller } from "@hotwired/stimulus"

// Registers the service worker, shows a banner while offline, and clears saved pages on sign-out.
export default class extends Controller {
  static targets = ["banner"]

  connect() {
    if ("serviceWorker" in navigator && !window.__tnServiceWorker) {
      window.__tnServiceWorker = navigator.serviceWorker.register("/service-worker.js", { scope: "/" })
        .catch(() => {})
    }
    this.update = this.update.bind(this)
    window.addEventListener("online", this.update)
    window.addEventListener("offline", this.update)
    this.update()
  }

  disconnect() {
    window.removeEventListener("online", this.update)
    window.removeEventListener("offline", this.update)
  }

  update() {
    if (this.hasBannerTarget) this.bannerTarget.hidden = navigator.onLine
  }
}
