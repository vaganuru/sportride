import { Controller } from "@hotwired/stimulus"

// Closes a <details> menu with Escape or a click outside it.
export default class extends Controller {
  close() {
    this.element.open = false
  }

  closeOutside(event) {
    if (this.element.open && !this.element.contains(event.target)) this.element.open = false
  }
}
