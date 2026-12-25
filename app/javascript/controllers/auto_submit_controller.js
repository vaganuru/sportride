import { Controller } from "@hotwired/stimulus"

// Sends the form as soon as a choice changes (Turbo handles it in the background, no page reload).
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
