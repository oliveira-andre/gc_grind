import { Controller } from "@hotwired/stimulus"

// Narrows the board to the cards matching the search box and the "With dungeons left" filter.
export default class extends Controller {
  static targets = [ "search", "onlyLeft", "card", "empty" ]

  // A Turbo Stream replaces a ticked card with a fresh, visible one, which has to obey the current search.
  cardTargetConnected() {
    this.filter()
  }

  filter() {
    const query = this.searchTarget.value.trim().toLowerCase()
    const onlyLeft = this.onlyLeftTarget.checked

    this.cardTargets.forEach((card) => {
      const matches = card.dataset.name.includes(query)
      card.hidden = !matches || (onlyLeft && Number(card.dataset.left) === 0)
    })
    this.emptyTarget.hidden = this.cardTargets.some((card) => !card.hidden)
  }

  clear() {
    this.searchTarget.value = ""
    this.filter()
  }
}
