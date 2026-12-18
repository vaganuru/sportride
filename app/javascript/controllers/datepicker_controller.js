import { Controller } from "@hotwired/stimulus"
import flatpickr from "flatpickr"

// Calendar for every date box in the app. Riders always see and type DD-MM-YYYY
// (or DD-MM-YYYY HH:MM), whatever their phone or browser language is set to.
// The form still sends the server ISO values (YYYY-MM-DD / YYYY-MM-DDTHH:MM).
export default class extends Controller {
  static values = {
    time: Boolean,
    months: Array,
    monthsShort: Array,
    weekdays: Array,
    weekdaysShort: Array,
    firstDay: { type: Number, default: 1 }
  }

  connect() {
    // A page restored from Turbo's cache may still hold the old visible box.
    this.element.parentElement
      ?.querySelectorAll("[data-datepicker-alt]")
      .forEach((box) => box.remove())
    if (this.element.dataset.datepickerId) this.element.id = this.element.dataset.datepickerId

    const withTime = this.timeValue
    const locale = { firstDayOfWeek: this.firstDayValue }
    if (this.monthsValue.length === 12) {
      locale.months = { longhand: this.monthsValue, shorthand: this.monthsShortValue }
    }
    if (this.weekdaysValue.length === 7) {
      locale.weekdays = { longhand: this.weekdaysValue, shorthand: this.weekdaysShortValue }
    }

    this.picker = flatpickr(this.element, {
      locale,
      altInput: true,
      altFormat: withTime ? "d-m-Y H:i" : "d-m-Y",
      dateFormat: withTime ? "Y-m-d\\TH:i" : "Y-m-d",
      enableTime: withTime,
      time_24hr: true,
      allowInput: true,
      disableMobile: true,
      minDate: this.element.getAttribute("min") || null,
      maxDate: this.element.getAttribute("max") || null,
      onReady: (_dates, _str, fp) => {
        const alt = fp.altInput
        alt.placeholder = withTime ? "DD-MM-YYYY HH:MM" : "DD-MM-YYYY"
        alt.required = this.element.required
        alt.inputMode = "numeric"
        alt.autocomplete = "off"
        alt.dataset.datepickerAlt = ""
        // Keep <label for="…"> pointing at the box people actually type into.
        if (this.element.id) {
          this.element.dataset.datepickerId = this.element.id
          alt.id = this.element.id
          this.element.removeAttribute("id")
        }
      }
    })
  }

  disconnect() {
    this.picker?.destroy()
    if (this.element.dataset.datepickerId) this.element.id = this.element.dataset.datepickerId
  }
}
