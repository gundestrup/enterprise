import { Controller } from "@hotwired/stimulus"

// Shows the amounts of a recipe for another number of people. Nothing is saved:
// each amount keeps the recipe's own in data-quantity. The view holds the texts.
export default class extends Controller {
  static targets = ["count", "amount", "scaled"]
  static values = { base: Number }

  // A row that was edited in place comes back with the recipe's own amount.
  amountTargetConnected(amount) {
    if (this.hasCountTarget) this.show(amount)
  }

  render() {
    this.amountTargets.forEach(amount => this.show(amount))
    this.scaledTarget.hidden = this.factor === 1
  }

  fewer() {
    this.step(-1)
  }

  more() {
    this.step(1)
  }

  reset() {
    this.countTarget.value = this.baseValue
    this.render()
  }

  step(by) {
    const count = Math.round(this.count) + by
    this.countTarget.value = Math.min(Math.max(count, 1), Number(this.countTarget.max))
    this.render()
  }

  // While the field is empty or wrong, the recipe's own number.
  get count() {
    const count = Number(this.countTarget.value)
    return count > 0 ? count : this.baseValue
  }

  get factor() {
    return this.count / this.baseValue
  }

  show(amount) {
    const quantity = Number(amount.dataset.quantity) * this.factor
    // Two decimals, as on the page, but a small amount must not become zero.
    const digits = quantity >= 0.01 ? { maximumFractionDigits: 2 } : { maximumSignificantDigits: 1 }
    amount.textContent = quantity.toLocaleString(document.documentElement.lang, { useGrouping: false, ...digits })
  }
}
