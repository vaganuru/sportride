import { Controller } from "@hotwired/stimulus"

// Town suggestions under a From / Via / To box. Type "H" for towns starting with H, or a code:
// "HYD" → Hyderabad, "BLR" or "BNG" → Bengaluru. The list is in <script id="city-suggestions">.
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

// Best matches first: exact code, name starts with, other name starts with, code starts with, any word.
export function match(query, list = load(), limit = 8) {
  const q = query.trim().toLowerCase()
  if (!q) return []
  const scored = []
  list.forEach((town) => {
    const name = town.name.toLowerCase()
    const codes = [ town.code, ...town.aliases.filter((a) => /^[A-Z]{2,5}$/.test(a)) ].filter(Boolean).map((c) => c.toLowerCase())
    const others = town.aliases.filter((a) => !/^[A-Z]{2,5}$/.test(a))
    let score = null
    let also = null
    if (codes.includes(q)) score = 0
    else if (name.startsWith(q)) score = 1
    else if ((also = others.find((a) => a.toLowerCase().startsWith(q)))) score = 2
    else if (codes.some((c) => c.startsWith(q))) score = 3
    else if (name.split(/[\s-]+/).some((w) => w.startsWith(q))) score = 4
    if (score !== null) scored.push({ town, score, also })
  })
  return scored.sort((a, b) => a.score - b.score || a.town.name.localeCompare(b.town.name)).slice(0, limit)
}

export default class extends Controller {
  static targets = ["input", "list"]

  connect() {
    this.active = -1
    this.results = []
  }

  search() {
    clearTimeout(this.closing)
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
      const code = town.code ? `<span class="ml-auto rounded bg-stone-100 px-1.5 py-0.5 font-mono text-xs font-semibold text-gray-700">${escapeHtml(town.code)}</span>` : ""
      return `<li id="${list.id}-${i}" role="option" aria-selected="${i === this.active}" data-index="${i}"
                  class="flex cursor-pointer items-center gap-2 px-3 py-2 ${i === this.active ? "bg-saffron-light" : "hover:bg-gray-50"}">
                <span>${lead}${other}<span class="block text-xs text-gray-500">${escapeHtml(town.state || "")}</span></span>${code}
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
