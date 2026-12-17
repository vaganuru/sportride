import { Controller } from "@hotwired/stimulus"

// Flash toast: slides in (CSS), dismisses itself after `delay` ms, pauses while hovered or focused,
// and closes on × or Escape.
export default class extends Controller {
  static values = { delay: { type: Number, default: 5000 } }

  connect() {
    this.remaining = this.delayValue
    this.start()
    this.pause = this.pause.bind(this)
    this.resume = this.resume.bind(this)
    this.onKey = (e) => e.key === "Escape" && this.dismiss()
    this.element.addEventListener("mouseenter", this.pause)
    this.element.addEventListener("mouseleave", this.resume)
    this.element.addEventListener("focusin", this.pause)
    this.element.addEventListener("focusout", this.resume)
    document.addEventListener("keydown", this.onKey)
  }

  disconnect() {
    clearTimeout(this.timer)
    document.removeEventListener("keydown", this.onKey)
  }

  start() {
    this.startedAt = Date.now()
    this.timer = setTimeout(() => this.dismiss(), this.remaining)
  }

  pause() {
    clearTimeout(this.timer)
    this.remaining -= Date.now() - this.startedAt
  }

  resume() {
    if (this.remaining > 0) this.start()
  }

  dismiss() {
    clearTimeout(this.timer)
    this.element.classList.add("is-leaving")
    const remove = () => this.element.remove()
    this.element.addEventListener("animationend", remove, { once: true })
    setTimeout(remove, 400) // reduced-motion or no animation support
  }
}
