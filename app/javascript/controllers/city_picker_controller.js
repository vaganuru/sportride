import { Controller } from "@hotwired/stimulus"

// Town suggestions under a town box, from every city and town in India (asked from the server
// as you type, GET /places?q=…). Type "Ka" and pick Kadapa; old names and small misspellings
// work too ("Cuddapah", "Trishur"). Arrow keys move, Enter picks, Esc closes.
// strict: the box is only valid once it holds a town from the list (Ride services search).
const cache = new Map()

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c])
}

export default class extends Controller {
  static targets = ["input", "list"]
  static values = { url: String, invalid: String, strict: Boolean, lat: String, lng: String }

  connect() {
    this.active = -1
    this.results = []
    this.known = new Set() // values the server confirmed as towns
    const value = this.inputTarget.value.trim()
    if (value) this.lookup(value, { show: false })
    else this.check()
  }

  disconnect() {
    this.request?.abort()
  }

  // The box is a town only when it holds exactly a town the server gave us.
  check() {
    if (!this.strictValue) return
    const value = this.inputTarget.value.trim().toLowerCase()
    const ok = !value || this.known.has(value) || this.inputTarget.dataset.picked?.toLowerCase() === value
    this.inputTarget.setCustomValidity(ok ? "" : this.invalidValue)
  }

  search() {
    clearTimeout(this.closing)
    clearTimeout(this.waiting)
    const value = this.inputTarget.value.trim()
    if (this.inputTarget.dataset.picked && this.inputTarget.dataset.picked !== value) delete this.inputTarget.dataset.picked
    this.check()
    if (!value || this.inputTarget.dataset.picked === value) return this.close()
    this.waiting = setTimeout(() => this.lookup(value, { show: true }), 120)
  }

  async lookup(value, { show }) {
    const key = value.toLowerCase()
    let towns = cache.get(key)
    if (!towns) {
      this.request?.abort()
      this.request = new AbortController()
      try {
        const response = await fetch(`${this.urlValue}?q=${encodeURIComponent(value)}`, {
          headers: { Accept: "application/json" }, signal: this.request.signal
        })
        if (!response.ok) return
        towns = await response.json()
        cache.set(key, towns)
      } catch (error) {
        return // aborted or offline: keep what we have
      }
    }
    towns.forEach((town) => {
      this.known.add(town.value.toLowerCase())
      if (town.value === town.name) this.known.add(town.name.toLowerCase())
    })
    // A town typed in full, or by its old name ("Bangalore"), is a town too.
    if (towns.some((town) => town.exact)) this.known.add(key)
    if (this.inputTarget.value.trim() !== value) return // the rider typed on meanwhile
    this.check()
    if (!show || document.activeElement !== this.inputTarget) return
    this.results = towns
    this.active = towns.length ? 0 : -1
    this.render()
  }

  render() {
    const list = this.listTarget
    if (!this.results.length) return this.close()
    const q = this.inputTarget.value.trim().toLowerCase()
    list.innerHTML = this.results.map((town, i) => {
      const name = escapeHtml(town.name)
      const lead = town.name.toLowerCase().startsWith(q) ? `<strong>${name.slice(0, q.length)}</strong>${name.slice(q.length)}` : name
      return `<li id="${list.id}-${i}" role="option" aria-selected="${i === this.active}" data-index="${i}"
                  class="cursor-pointer px-3 py-2 ${i === this.active ? "bg-saffron-light" : "hover:bg-gray-50"}">
                ${lead}${town.state ? `<span class="block text-xs text-gray-500">${escapeHtml(town.state)}</span>` : ""}
              </li>`
    }).join("")
    list.querySelectorAll("[role=option]").forEach((option) => {
      // mousedown keeps the focus in the box, so the field isn't flagged as left empty.
      option.addEventListener("mousedown", (event) => {
        event.preventDefault()
        this.pick(Number(option.dataset.index))
      })
    })
    list.hidden = false
    this.inputTarget.setAttribute("aria-expanded", "true")
    if (this.active >= 0) this.inputTarget.setAttribute("aria-activedescendant", `${list.id}-${this.active}`)
  }

  key(event) {
    if (this.listTarget.hidden || !this.results.length) return
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault()
      const step = event.key === "ArrowDown" ? 1 : -1
      this.active = (this.active + step + this.results.length) % this.results.length
      this.render()
      this.listTarget.querySelector("[aria-selected=true]")?.scrollIntoView({ block: "nearest" })
    } else if (event.key === "Enter" && this.active >= 0) {
      event.preventDefault()
      this.pick(this.active)
    } else if (event.key === "Escape") {
      this.close()
    } else if (event.key === "Tab" && this.active >= 0 && this.inputTarget.value.trim()) {
      this.pick(this.active)
    }
  }

  pick(index) {
    const town = this.results[index]
    if (!town) return
    this.inputTarget.value = town.value
    // Picked from the list: we know where it is, so other lookups (OpenStreetMap) can skip it.
    this.inputTarget.dataset.picked = town.value
    this.known.add(town.value.toLowerCase())
    if (town.lat !== undefined) {
      if (this.latValue) document.getElementById(this.latValue).value = town.lat
      if (this.lngValue) document.getElementById(this.lngValue).value = town.lng
    }
    this.check()
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    clearTimeout(this.waiting)
    this.results = []
    this.close()
  }

  later() {
    this.closing = setTimeout(() => this.close(), 150)
  }

  close() {
    this.listTarget.hidden = true
    this.listTarget.innerHTML = ""
    this.active = -1
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
  }
}
