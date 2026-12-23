import { Controller } from "@hotwired/stimulus"

// Says so when a request that could have been a save never got an answer, until a later save goes through.
export default class extends Controller {
  static targets = [ "banner" ]

  // Safe requests (GET: visits and hover prefetches) change nothing, so their failure loses nothing.
  show({ detail }) {
    if (detail?.request?.isSafe) return

    this.bannerTarget.hidden = false
  }

  hide({ detail: { success } }) {
    if (success) this.bannerTarget.hidden = true
  }
}
