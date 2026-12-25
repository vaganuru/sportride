import { Controller } from "@hotwired/stimulus"

// Town suggestions under a From / Via / To box: type "H" and pick Hyderabad, no spelling needed.
// Old names work too ("Bangalore" → Bengaluru). The list is in <script id="city-suggestions">.
// Arrow keys move, Enter picks, Esc closes. Typing anything else is still allowed (looked up on the map).
let towns = null

function load() {
  if (towns) return towns
  try {
    towns = JSON.parse(document.getElementById("city-suggestions")?.textContent || "[]")
  } catch (error) {
    towns = []
  }
  return towns
}

function escapeHtml(value) {
  return value.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c])
}

// Best matches first: name starts with, another name starts with, then any word of the name.
export function match(query, list = load(), limit = 8) {
  const q = query.trim().toLowerCase()
  if (!q) return []
  const scored = []
  list.forEach((town) => {
    const name = town.name.toLowerCase()
    let score = null
    let also = null
    if (name.startsWith(q)) score = 1
    else if ((also = town.aliases.find((a) => a.toLowerCase().startsWith(q)))) score = 2
    else if (name.split(/[\s-]+/).some((w) => w.startsWith(q))) score = 3
    if (score !== null) scored.push({ town, score, also })
  })
  return scored.sort((a, b) => a.score - b.score || a.town.name.localeCompare(b.town.name)).slice(0, limit)
}

// The typed text is a town only if it is exactly a name (or old name) from the list.
export function exactTown(value, list = load()) {
  const v = value.trim().toLowerCase()
  if (!v) return null
  return list.find((town) => [ town.name, ...town.aliases ].some((name) => name.toLowerCase() === v)) || null
}

export default class extends Controller {
  static targets = ["input", "list"]
  static values = { invalid: String, strict: Boolean, lat: String, lng: String }

  connect() {
    this.active = -1
    this.results = []
    this.check()
  }

  // "HY" is not a town: the box stays invalid until a town is chosen, so the search can't run
  // on a half-typed name. The shared form checks show the message under the box.
  check() {
    if (!this.strictValue) return
    const value = this.inputTarget.value.trim()
    this.inputTarget.setCustomValidity(value && !exactTown(value) ? this.invalidValue : "")
  }

  search() {
    clearTimeout(this.closing)
    this.check()
    this.results = match(this.inputTarget.value)
    this.active = this.results.length ? 0 : -1
    this.render()
  }

  render() {
    const list = this.listTarget
    if (!this.results.length) return this.close()
    const q = this.inputTarget.value.trim()
    list.innerHTML = this.results.map(({ town, also }, i) => {
      const name = escapeHtml(town.name)
      const lead = town.name.toLowerCase().startsWith(q.toLowerCase()) ? `<strong>${name.slice(0, q.length)}</strong>${name.slice(q.length)}` : name
      const other = also ? ` <span class="text-gray-500">(${escapeHtml(also)})</span>` : ""
      return `<li id="${list.id}-${i}" role="option" aria-selected="${i === this.active}" data-index="${i}"
                  class="flex cursor-pointer items-center gap-2 px-3 py-2 ${i === this.active ? "bg-saffron-light" : "hover:bg-gray-50"}">
                <span>${lead}${other}<span class="block text-xs text-gray-500">${escapeHtml(town.state || "")}</span></span>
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
    const town = this.results[index]?.town
    if (!town) return
    this.inputTarget.value = town.name
    // Picked from the list: we know where it is, so other lookups (OpenStreetMap) can skip it.
    this.inputTarget.dataset.picked = town.name
    if (town.lat !== undefined) {
      if (this.latValue) document.getElementById(this.latValue).value = town.lat
      if (this.lngValue) document.getElementById(this.lngValue).value = town.lng
    }
    this.check()
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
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
