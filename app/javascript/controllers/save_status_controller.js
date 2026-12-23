import { Controller } from "@hotwired/stimulus"

// Says so when a request never got an answer, until a later save goes through.
export default class extends Controller {
  static targets = [ "banner" ]

  show() {
    this.bannerTarget.hidden = false
  }

  hide({ detail: { success } }) {
    if (success) this.bannerTarget.hidden = true
  }
}
