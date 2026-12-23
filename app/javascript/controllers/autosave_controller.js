import { Controller } from "@hotwired/stimulus"

// Saves a form as soon as one of its fields changes.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  // A number field reports text it cannot read ("1e") as empty, and empty clears an optional number. Send something
  // the server refuses instead, so the stored value stays and the player is told.
  flagUnreadable({ formData }) {
    for (const field of this.element.elements) {
      if (field.validity.badInput) formData.set(field.name, "unreadable")
    }
  }
}
