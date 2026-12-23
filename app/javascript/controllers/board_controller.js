import { Controller } from "@hotwired/stimulus"

// Narrows the board to the cards matching the search box and the "With dungeons left" filter.
export default class extends Controller {
  static targets = [ "search", "onlyLeft", "card", "empty" ]

  // Something may have been typed before this controller was ready.
  connect() {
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

  // A tick re-renders its card. That neither shows a hidden card nor hides a visible one, not even one that no longer
  // matches: another card would move under the pointer. It goes the next time the search or the filter is used.
  keepHidden(event) {
    if (event.target === event.currentTarget && event.detail.attributeName === "hidden") event.preventDefault()
  }

  clear() {
    this.searchTarget.value = ""
    this.filter()
  }
}
