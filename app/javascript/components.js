// Alpine components that need more than an inline expression. The CSP build of
// Alpine has no access to globals such as setTimeout or localStorage.

const THEMES = ["light", "dark", "lcars"]

// Flash messages disappear on their own after five seconds.
function flash() {
  return {
    visible: true,
    timer: null,
    init() { this.timer = setTimeout(() => this.dismiss(), 5000) },
    dismiss() { this.visible = false },
    destroy() { clearTimeout(this.timer) }
  }
}

// Cycles light, dark and LCARS. The button names the next theme in its
// data-label-light, data-label-dark and data-label-lcars (translated).
function themeToggle() {
  return {
    theme: "light",
    init() { this.theme = document.documentElement.dataset.theme || "light" },
    toggle() {
      this.theme = this.nextTheme
      localStorage.setItem("theme", this.theme)
      document.documentElement.dataset.theme = this.theme
      document.documentElement.className = this.theme === "light" ? "theme-light" : "theme-dark"
    },
    get nextTheme() { return THEMES[(THEMES.indexOf(this.theme) + 1) % THEMES.length] },
    get nextIsLight() { return this.nextTheme === "light" },
    get nextIsDark() { return this.nextTheme === "dark" },
    get nextIsLcars() { return this.nextTheme === "lcars" },
    get label() { return this.$el.dataset[`label${this.nextTheme[0].toUpperCase()}${this.nextTheme.slice(1)}`] }
  }
}

export function registerComponents(Alpine) {
  Alpine.data("flash", flash)
  Alpine.data("themeToggle", themeToggle)
}
