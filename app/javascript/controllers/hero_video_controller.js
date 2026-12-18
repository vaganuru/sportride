import { Controller } from "@hotwired/stimulus"

// Plays the hero video only where it helps: not for Reduce Motion, not on Data Saver
// or slow connections, not on small screens. Everyone else keeps the still photo.
export default class extends Controller {
  static targets = ["video", "poster"]

  connect() {
    if (!this.hasVideoTarget) return
    const connection = navigator.connection || {}
    const skip = window.matchMedia("(prefers-reduced-motion: reduce)").matches ||
                 connection.saveData || /(^|-)2g$/.test(connection.effectiveType || "") ||
                 window.matchMedia("(max-width: 640px)").matches
    if (skip) return

    this.videoTarget.hidden = false
    this.videoTarget.classList.remove("hidden")
    this.videoTarget.play().catch(() => this.videoTarget.classList.add("hidden"))
  }
}
