import { Controller } from "@hotwired/stimulus"

// Saves a number as soon as it is changed. One the server would refuse is refused here, before it is sent: the next
// save cancels a request still under way, and a refusal arriving as its answer would be lost with it.
export default class extends Controller {
  static targets = [ "field", "refusal" ]

  submit() {
    this.element.requestSubmit()
  }

  // Runs for every submit, so Enter is checked too.
  check(event) {
    if (this.acceptable) {
      this.hideRefusal()
    } else {
      event.preventDefault()
      this.showRefusal()
    }
  }

  // The field is no longer being edited: a refused number gives way to the stored one.
  leave() {
    if (this.acceptable) {
      this.hideRefusal()
    } else {
      this.showRefusal()
      this.fieldTarget.value = this.fieldTarget.defaultValue
    }
  }

  // The save got no answer, so the number must not stay on screen as if it were stored. One typed since then may stay:
  // it is saved in its turn.
  restore({ detail: { error, formSubmission } }) {
    const { name, value, defaultValue } = this.fieldTarget
    if (error && value === formSubmission.body.get(name)) this.fieldTarget.value = defaultValue
  }

  // The answer to any save on the page re-renders this form. It must not touch a number being typed or the refusal.
  protect(event) {
    const { target, detail: { newElement } } = event

    if (target === this.refusalTarget) {
      event.preventDefault()
    } else if (target === this.fieldTarget && this.typing) {
      event.preventDefault()
      target.defaultValue = newElement.defaultValue
    }
  }

  // The browser reads "1e2" and "5.0" as whole numbers, the server does not.
  get acceptable() {
    return this.fieldTarget.validity.valid && /^\d*$/.test(this.fieldTarget.value)
  }

  get typing() {
    const { value, defaultValue, validity } = this.fieldTarget
    return this.fieldTarget === document.activeElement && (value !== defaultValue || validity.badInput)
  }

  // The refusal's place is kept free for it, so neither of these moves anything.
  showRefusal() {
    this.refusalTarget.setAttribute("role", "alert")
    this.refusalTarget.textContent = this.refusalTarget.dataset.message
  }

  hideRefusal() {
    this.refusalTarget.removeAttribute("role")
    this.refusalTarget.textContent = ""
  }
}
