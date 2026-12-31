import { Controller } from "@hotwired/stimulus"

const LIMIT = 6

// For an ingredient the import did not recognise: search the known ones, and
// add it as new only when the user says so. The names are read from a
// <datalist>; the view holds all the texts.
export default class extends Controller {
  static targets = ["name", "create", "results", "match", "add", "adding", "known", "none", "similar"]
  static values = { list: String }

  connect() {
    this.known = [...document.getElementById(this.listValue).options].map(option => option.value)
    this.render()
  }

  // Typing again takes back the choice to add.
  search() {
    this.createTarget.value = "0"
    this.render()
  }

  add() {
    this.createTarget.value = "1"
    this.render()
  }

  choose(event) {
    this.nameTarget.value = event.currentTarget.textContent
    this.search()
  }

  // Enter would save the whole recipe.
  stay(event) {
    event.preventDefault()
  }

  render() {
    const name = this.nameTarget.value.trim().toLowerCase()
    const known = this.known.some(other => other.toLowerCase() === name)
    const adding = !known && this.createTarget.value === "1"
    const found = known || adding ? [] : this.matches(name)

    this.resultsTarget.replaceChildren(...found.map(match => this.option(match)))
    this.similarTarget.hidden = found.length === 0
    this.knownTarget.hidden = !known
    this.addingTarget.hidden = !adding
    this.noneTarget.hidden = known || adding || found.length > 0
    this.addTarget.hidden = known || adding
    this.addTarget.disabled = name.length < 2
  }

  // Names that hold what is typed. Not the other way round: "brown sugar" must not
  // offer "Sugar", which is another ingredient.
  matches(name) {
    if (name.length < 2) return []

    return this.known.filter(other => other.toLowerCase().includes(name)).slice(0, LIMIT)
  }

  option(name) {
    const button = this.matchTarget.content.firstElementChild.cloneNode(true)
    button.textContent = name
    return button
  }
}
