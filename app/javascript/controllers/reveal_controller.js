import { Controller } from "@hotwired/stimulus"

// Swaps the ride cards for a map. The map is copied from a <template> the first time it is
// shown, because Leaflet measures its box when it starts and a hidden box measures zero.
export default class extends Controller {
  static targets = ["panel", "template", "list", "button", "label"]
  static values = { showText: String, hideText: String }

  toggle() {
    const showing = this.panelTarget.hidden
    if (showing && !this.panelTarget.hasChildNodes()) {
      this.panelTarget.hidden = false
      this.panelTarget.append(this.templateTarget.content.cloneNode(true))
    }
    this.panelTarget.hidden = !showing
    // A class, not the hidden attribute: the list's own display:grid would win over it.
    this.listTarget.classList.toggle("hidden", showing)
    this.buttonTarget.setAttribute("aria-expanded", String(showing))
    this.labelTarget.textContent = showing ? this.hideTextValue : this.showTextValue
  }
}
