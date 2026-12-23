// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import { Turbo } from "@hotwired/turbo-rails"
import "controllers"

// While a tick is being saved its button ignores clicks. Turbo's default, the disabled attribute, would also take the
// keyboard focus away from it.
Turbo.config.forms.submitter = "aria-disabled"
