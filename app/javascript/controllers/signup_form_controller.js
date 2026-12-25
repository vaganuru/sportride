import { Controller } from "@hotwired/stimulus"

// "Become a member": checks every field as the rider types (keyup / input) and keeps
// the submit button disabled until everything is valid. The server checks the same rules.
const RULES = {
  length: (p) => p.length >= 8,
  letter: (p) => /\p{L}/u.test(p),
  number: (p) => /\d/.test(p),
  special: (p) => /[^\p{L}\p{N}\s]/u.test(p)
}
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/

export default class extends Controller {
  static targets = [ "name", "email", "password", "confirmation", "consent", "submit", "hint", "rule" ]

  connect() {
    this.touched = new Set()
    this.element.setAttribute("novalidate", "")   // our messages replace the browser's bubbles
    this.validate()
  }

  // keyup / input / change on any field
  check(event) {
    if (event?.target?.name) this.touched.add(event.target.name)
    this.validate()
  }

  // Leaving a field also shows its message (for fields skipped with Tab).
  touch(event) {
    this.touched.add(event.target.name)
    this.validate()
  }

  submit(event) {
    if (!this.validate({ showAll: true })) event.preventDefault()
  }

  validate({ showAll = false } = {}) {
    const name = this.nameTarget.value.trim()
    const email = this.emailTarget.value.trim()
    const password = this.passwordTarget.value
    const confirmation = this.confirmationTarget.value

    const passed = Object.fromEntries(Object.entries(RULES).map(([ key, rule ]) => [ key, rule(password) ]))
    this.ruleTargets.forEach((item) => {
      const ok = passed[item.dataset.rule]
      item.classList.toggle("text-green-700", ok)
      item.classList.toggle("text-gray-500", !ok)
      item.querySelector("[data-mark]").textContent = ok ? "✓" : "○"
    })
    const passwordOk = Object.values(passed).every(Boolean)

    const fields = [
      [ this.nameTarget, name.length >= 2, "Please enter your full name." ],
      [ this.emailTarget, EMAIL.test(email), "Enter a valid email address, like name@example.com." ],
      [ this.passwordTarget, passwordOk, "Your password doesn't meet all the rules below yet." ],
      [ this.confirmationTarget, confirmation.length > 0 && confirmation === password,
        confirmation.length ? "Passwords don't match." : "Please type your password again." ]
    ]
    fields.forEach(([ input, ok, message ]) => {
      const show = showAll || this.touched.has(input.name)
      this.showError(input, show && !ok ? message : null)
    })

    // Confirmation: say so when they do match.
    const matchNote = this.element.querySelector("#signup-match-ok")
    if (matchNote) matchNote.hidden = !(confirmation.length > 0 && confirmation === password)

    const consentOk = this.consentTarget.checked
    const allOk = fields.every(([ , ok ]) => ok) && consentOk
    this.submitTarget.disabled = !allOk
    this.hintTarget.textContent = allOk ? "" :
      (fields.every(([ , ok ]) => ok) ? "Tick the consent box to continue." : "Complete the fields above to continue.")
    return allOk
  }

  showError(input, message) {
    const box = document.getElementById(`${input.id}-error`)
    input.classList.toggle("ring-2", !!message)
    input.classList.toggle("ring-red-400", !!message)
    input.setAttribute("aria-invalid", message ? "true" : "false")
    if (box) {
      box.textContent = message || ""
      box.hidden = !message
    }
  }
}
