import { Controller } from "@hotwired/stimulus"
import { checkFields } from "../form_checks"

// Long forms one step at a time: Next checks the current step's mandatory fields, Back goes back
// without losing anything, the step list lets riders jump to steps they've already seen, and the
// last step shows a summary of every answer before sending.
export default class extends Controller {
  static targets = [ "step", "progress", "back", "next", "submit", "summary", "counter" ]
  static values = { counter: String }

  connect() {
    this.index = 0
    this.reached = 0
    // After the server sends the form back with errors, open the first step that has one.
    const withError = this.stepTargets.findIndex((step) => step.querySelector(".field_with_errors, [aria-invalid=true]"))
    this.show(withError >= 0 ? withError : 0)
    this.onInvalid = (event) => this.openStepOf(event.detail.field)
    this.element.addEventListener("form-checks:invalid", this.onInvalid)
    this.onKey = (event) => {
      if (event.key === "Enter" && event.target.matches("input:not([type=submit])") && !this.isLast()) {
        event.preventDefault()
        this.next()
      }
    }
    this.element.addEventListener("keydown", this.onKey)
  }

  disconnect() {
    this.element.removeEventListener("form-checks:invalid", this.onInvalid)
    this.element.removeEventListener("keydown", this.onKey)
  }

  next() {
    const problem = checkFields(this.stepTargets[this.index])
    if (problem) {
      problem.focus()
      return
    }
    this.show(this.index + 1)
  }

  back() {
    this.show(this.index - 1)
  }

  jump(event) {
    const target = Number(event.currentTarget.dataset.step)
    if (target <= this.reached) this.show(target)
  }

  openStepOf(field) {
    const index = this.stepTargets.findIndex((step) => step.contains(field))
    if (index >= 0) this.show(index)
  }

  isLast() {
    return this.index === this.stepTargets.length - 1
  }

  show(index) {
    this.index = Math.max(0, Math.min(index, this.stepTargets.length - 1))
    this.reached = Math.max(this.reached, this.index)
    this.stepTargets.forEach((step, i) => step.classList.toggle("hidden", i !== this.index))
    this.backTarget.classList.toggle("invisible", this.index === 0)
    this.nextTarget.classList.toggle("hidden", this.isLast())
    this.submitTarget.classList.toggle("hidden", !this.isLast())
    if (this.hasCounterTarget) {
      this.counterTarget.textContent = this.counterValue
        .replace("%{n}", this.index + 1).replace("%{total}", this.stepTargets.length)
    }
    this.progressTargets.forEach((item, i) => {
      item.setAttribute("aria-current", i === this.index ? "step" : "false")
      item.dataset.state = i === this.index ? "current" : (i <= this.reached ? "done" : "todo")
      item.disabled = i > this.reached
    })
    if (this.isLast() && this.hasSummaryTarget) this.buildSummary()
    const heading = this.stepTargets[this.index].querySelector("legend, h2")
    if (heading && this.started) {
      heading.setAttribute("tabindex", "-1")
      heading.focus({ preventScroll: true })
      this.element.scrollIntoView({ behavior: "smooth", block: "start" })
    }
    this.started = true
  }

  // A plain list of every answer, read from the form itself, so it always matches what will be sent.
  buildSummary() {
    const list = document.createElement("dl")
    list.className = "grid gap-x-4 gap-y-2 text-sm sm:grid-cols-[minmax(0,14rem)_1fr]"
    this.stepTargets.slice(0, -1).forEach((step) => {
      const seen = new Set()
      step.querySelectorAll("input, select, textarea").forEach((field) => {
        if (field.type === "hidden" || seen.has(field.name)) return
        seen.add(field.name)
        const label = this.labelText(field)
        const value = this.valueText(field)
        if (!label) return
        const dt = document.createElement("dt")
        dt.className = "font-semibold text-gray-600"
        dt.textContent = label
        const dd = document.createElement("dd")
        dd.className = "text-gray-900"
        dd.textContent = value || "—"
        list.append(dt, dd)
      })
    })
    this.summaryTarget.replaceChildren(list)
  }

  labelText(field) {
    if (field.type === "radio") {
      const group = field.closest("[data-wizard-label]")
      return group?.dataset.wizardLabel
    }
    if (field.type === "checkbox") return field.closest("label")?.textContent.trim()
    return document.querySelector(`label[for="${CSS.escape(field.id)}"]`)?.textContent.replace(/\s*\*\s*$/, "").trim()
  }

  valueText(field) {
    if (field.type === "radio") {
      const checked = this.element.querySelector(`[name="${CSS.escape(field.name)}"]:checked`)
      return checked?.closest("label")?.querySelector("[data-wizard-value]")?.textContent.trim() || checked?.value
    }
    if (field.type === "checkbox") return field.checked ? "✓" : "✗"
    if (field.tagName === "SELECT") return field.selectedOptions[0]?.textContent.trim()
    return field.value.trim()
  }
}
