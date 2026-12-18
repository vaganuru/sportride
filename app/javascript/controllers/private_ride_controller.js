import { Controller } from "@hotwired/stimulus"

// Private-ride form: budget bands follow the chosen region's currency (₹ for India, € for Europe).
export default class extends Controller {
  static targets = ["region", "budget"]
  static values = { limits: Object, under: String, between: String, over: String }

  regionChanged() {
    const limits = this.limitsValue[this.regionTarget.value]
    if (!limits || !this.hasBudgetTarget) return

    const text = {
      low: this.underValue.replace("%{amount}", limits[0]),
      mid: this.betweenValue.replace("%{from}", limits[0]).replace("%{to}", limits[1]),
      high: this.betweenValue.replace("%{from}", limits[1]).replace("%{to}", limits[2]),
      top: this.overValue.replace("%{amount}", limits[2])
    }
    this.budgetTarget.querySelectorAll("option[data-band]").forEach((option) => {
      option.textContent = text[option.dataset.band]
    })
  }
}
