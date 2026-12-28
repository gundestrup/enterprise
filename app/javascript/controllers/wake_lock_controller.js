import { Controller } from "@hotwired/stimulus"

// Keeps the screen on while cooking (Screen Wake Lock API).
export default class extends Controller {
  static targets = ["inactiveIcon", "activeIcon"]
  static values = { onLabel: String, offLabel: String } // translated by the view

  connect() {
    this.wakeLock = null
  }

  disconnect() {
    this.wakeLock?.release().catch(error => console.error("Wake Lock error:", error))
  }

  async toggle() {
    if (this.wakeLock) {
      await this.wakeLock.release()
      return
    }
    if (!("wakeLock" in navigator)) return

    try {
      this.wakeLock = await navigator.wakeLock.request("screen")
      // Also fires when the browser drops the lock, e.g. on a tab switch.
      this.wakeLock.addEventListener("release", () => {
        this.wakeLock = null
        this.render(false)
      })
      this.render(true)
    } catch (error) {
      console.error("Wake Lock error:", error)
    }
  }

  render(active) {
    this.element.classList.toggle("is-success", active)
    this.element.setAttribute("aria-pressed", String(active))
    this.element.setAttribute("aria-label", active ? this.offLabelValue : this.onLabelValue)
    this.inactiveIconTarget.classList.toggle("is-hidden", active)
    this.activeIconTarget.classList.toggle("is-hidden", !active)
  }
}
