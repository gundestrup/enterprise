// Turbo handles navigation and server updates, Stimulus browser APIs, and
// Alpine small client-side state (menus, tabs, dismissible messages, theme).
import "@hotwired/turbo-rails"
import "controllers"

import Alpine from "@alpinejs/csp"
import { registerComponents } from "components"

registerComponents(Alpine)
Alpine.start()
