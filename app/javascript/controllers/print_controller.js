import { Controller } from "@hotwired/stimulus"

// "Download PDF / Print": the browser's print dialog offers "Save as PDF".
export default class extends Controller {
  print() {
    window.print()
  }
}
