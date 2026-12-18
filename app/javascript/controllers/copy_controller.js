import { Controller } from "@hotwired/stimulus"

// Copy the crew invite link.
export default class extends Controller {
  static targets = ["source", "button"]
  static values = { done: String }

  async copy() {
    const text = this.sourceTarget.value || this.sourceTarget.textContent
    try {
      await navigator.clipboard.writeText(text)
    } catch (error) {
      this.sourceTarget.select?.()
      document.execCommand("copy")
    }
    const label = this.buttonTarget.textContent
    this.buttonTarget.textContent = this.doneValue
    setTimeout(() => { this.buttonTarget.textContent = label }, 2000)
  }
}
