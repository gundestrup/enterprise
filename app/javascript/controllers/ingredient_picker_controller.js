import { Controller } from "@hotwired/stimulus"

const WAIT = 200 // milliseconds after the last key

// For an ingredient the import did not recognise: search the known ones, and
// add it as new only when the user says so. The server suggests names that hold
// what is typed or are spelled nearly like it. Exact names are read from a
// <datalist>; the view holds all the texts.
export default class extends Controller {
  static targets = ["name", "create", "results", "match", "add", "adding", "known", "none", "similar"]
  static values = { list: String, url: String }

  connect() {
    this.known = [...document.getElementById(this.listValue).options].map(option => option.value.toLowerCase())
    this.suggest()
  }

  disconnect() {
    clearTimeout(this.timer)
    this.asked = null
  }

  // Typing again takes back the choice to add.
  search() {
    this.createTarget.value = "0"
    this.show([])
    this.noneTarget.hidden = true
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.suggest(), WAIT)
  }

  add() {
    this.createTarget.value = "1"
    this.show([])
  }

  choose(event) {
    this.nameTarget.value = event.currentTarget.textContent
    this.createTarget.value = "0"
    this.suggest()
  }

  // Enter would save the whole recipe.
  stay(event) {
    event.preventDefault()
  }

  get typed() {
    return this.nameTarget.value.trim()
  }

  get isKnown() {
    return this.known.includes(this.typed.toLowerCase())
  }

  get isAdding() {
    return !this.isKnown && this.createTarget.value === "1"
  }

  async suggest() {
    clearTimeout(this.timer)
    this.show([])
    if (this.isKnown || this.isAdding) return

    const asked = this.asked = this.typed
    this.noneTarget.hidden = true
    let names = []
    try {
      const url = `${this.urlValue}?name=${encodeURIComponent(asked)}`
      const response = await fetch(url, { headers: { Accept: "application/json" } })
      if (response.ok) names = await response.json()
    } catch (error) {
      console.warn("No suggestions:", error)
    }
    // A slow answer to something typed earlier is out of date.
    if (asked === this.asked && asked === this.typed && !this.isAdding) this.show(names)
  }

  show(names) {
    const known = this.isKnown
    const adding = this.isAdding

    this.resultsTarget.replaceChildren(...names.map(name => this.option(name)))
    this.similarTarget.hidden = names.length === 0
    this.noneTarget.hidden = known || adding || names.length > 0
    this.knownTarget.hidden = !known
    this.addingTarget.hidden = !adding
    this.addTarget.hidden = known || adding
    this.addTarget.disabled = this.typed.length < 2
  }

  option(name) {
    const button = this.matchTarget.content.firstElementChild.cloneNode(true)
    button.textContent = name
    return button
  }
}
