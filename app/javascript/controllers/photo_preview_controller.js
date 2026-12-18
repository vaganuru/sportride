import { Controller } from "@hotwired/stimulus"

// Thumbnails of the photos chosen for a review, before upload.
export default class extends Controller {
  static targets = ["input", "list"]

  show() {
    this.listTarget.replaceChildren()
    Array.from(this.inputTarget.files).slice(0, 4).forEach((file) => {
      const img = document.createElement("img")
      img.src = URL.createObjectURL(file)
      img.alt = file.name
      img.className = "h-20 w-20 rounded-lg object-cover ring-1 ring-gray-200"
      img.onload = () => URL.revokeObjectURL(img.src)
      this.listTarget.append(img)
    })
  }
}
