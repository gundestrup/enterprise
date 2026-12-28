import { Controller } from "@hotwired/stimulus"

// Loads the editor only on pages that have one; Trix is large. Refuses files that the
// server would refuse too, before they are sent.
export default class extends Controller {
  static targets = ["refused"]
  static values = { maxSize: Number, types: Array }

  connect() {
    Promise.all([import("trix"), import("@rails/actiontext")])
      .catch(error => console.error("The editor did not load:", error))
  }

  accept(event) {
    const { size, type } = event.file
    const accepted = size > 0 && size <= this.maxSizeValue && this.typesValue.includes(type)

    if (!accepted) {
      event.preventDefault()
      this.refusedTarget.hidden = false
      // Several files can arrive at once: a good one must not hide the message.
      this.justRefused = true
      setTimeout(() => { this.justRefused = false })
    } else if (!this.justRefused) {
      this.refusedTarget.hidden = true
    }
  }
}
