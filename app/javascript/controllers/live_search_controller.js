import { Controller } from "@hotwired/stimulus"

// Sends a search form shortly after the last keystroke. The form names the Turbo
// Frame that shows the results, so the field keeps its focus.
export default class extends Controller {
  static values = { delay: { type: Number, default: 300 } }

  disconnect() {
    this.cancel()
  }

  search(event) {
    this.cancel()
    // Wait until a character that takes several keys is complete.
    if (!event.isComposing) this.timer = setTimeout(() => this.element.requestSubmit(), this.delayValue)
  }

  cancel() {
    clearTimeout(this.timer)
  }
}
