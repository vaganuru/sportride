import { Controller } from "@hotwired/stimulus"

// "Install app" button. Android/desktop Chrome: native install prompt.
// iPhone/iPad Safari: a short "Share → Add to Home Screen" hint instead.
export default class extends Controller {
  static targets = ["button", "iosHint"]

  connect() {
    if (this.installed) return

    this.capture = (event) => {
      event.preventDefault()
      window.__tnInstallPrompt = event
      this.buttonTarget.hidden = false
    }
    window.addEventListener("beforeinstallprompt", this.capture)
    if (window.__tnInstallPrompt) this.buttonTarget.hidden = false

    const ios = /iphone|ipad|ipod/i.test(navigator.userAgent)
    if (ios && this.hasIosHintTarget) this.iosHintTarget.hidden = false
  }

  disconnect() {
    window.removeEventListener("beforeinstallprompt", this.capture)
  }

  async prompt() {
    const event = window.__tnInstallPrompt
    if (!event) return
    event.prompt()
    await event.userChoice
    window.__tnInstallPrompt = null
    this.buttonTarget.hidden = true
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }
}
