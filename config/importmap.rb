# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
pin "components"
pin "@alpinejs/csp", to: "@alpinejs--csp.js" # @3.17.6
# Loaded by the rich-text controller, only on pages with an editor.
pin "@rails/actiontext", to: "actiontext.esm.js", preload: false
pin "trix", preload: false
