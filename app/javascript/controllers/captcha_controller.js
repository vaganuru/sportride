import { Controller } from "@hotwired/stimulus"

// Renders the Cloudflare Turnstile check. The script is loaded once; with Turbo page changes
// each form renders its own widget explicitly. The widget adds a hidden
// "cf-turnstile-response" field to the form, which the server verifies.
const SCRIPT = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit"
let loading

function loadTurnstile() {
  if (window.turnstile) return Promise.resolve(window.turnstile)
  loading ||= new Promise((resolve, reject) => {
    const script = document.createElement("script")
    script.src = SCRIPT
    script.async = true
    script.onload = () => resolve(window.turnstile)
    script.onerror = reject
    document.head.append(script)
  })
  return loading
}

export default class extends Controller {
  static values = { siteKey: String, language: String }

  async connect() {
    try {
      const turnstile = await loadTurnstile()
      if (!this.element.isConnected) return
      this.widgetId = turnstile.render(this.element, {
        sitekey: this.siteKeyValue,
        language: this.languageValue || "auto",
        theme: "light"
      })
    } catch (error) {
      this.element.textContent = "The security check couldn't load. Check your connection and reload the page."
    }
  }

  disconnect() {
    if (this.widgetId !== undefined && window.turnstile) window.turnstile.remove(this.widgetId)
  }
}
