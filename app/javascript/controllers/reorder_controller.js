import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

// Lets the cards be put in another order: dragged by their handle, or moved with the arrow keys while a handle has the
// focus. The place a card ends up at is saved through the form around its handle.
export default class extends Controller {
  connect() {
    this.kept = this.order
    this.waiting = []
    this.sortable = Sortable.create(this.element, {
      draggable: ".card",
      handle: ".card-move",
      animation: 150,
      // Sortable's own dragging instead of the browser's: the same with a mouse and with a finger.
      forceFallback: true,
      // The copy that follows the pointer hangs on the page, so the board holds nothing but its cards.
      fallbackOnBody: true,
      onChoose: ({ item }) => { this.cameBefore = item.nextElementSibling },
      onEnd: ({ item }) => { if (item.nextElementSibling !== this.cameBefore) this.moved(item) }
    })
  }

  disconnect() {
    this.sortable.destroy()
  }

  // One place earlier or later among the cards that are shown.
  nudge(event) {
    const step = { ArrowLeft: -1, ArrowUp: -1, ArrowRight: 1, ArrowDown: 1 }[event.key]
    if (!step) return

    event.preventDefault()
    const handle = event.currentTarget
    const card = handle.closest(".card")
    const shown = this.cards.filter((other) => !other.hidden)
    const neighbour = shown[shown.indexOf(card) + step]
    if (!neighbour) return

    this.element.insertBefore(card, step > 0 ? neighbour.nextElementSibling : neighbour)
    handle.focus() // Moving an element takes the focus off it.
    this.moved(card)
  }

  // Moves are saved one after the other, each as the place its card had among all the cards (shown or not) right
  // after it was moved: sent in that order, they add up to the order on the page.
  moved(card) {
    this.waiting.push({ card, order: this.order })
    if (!this.saving) this.saveNext()
  }

  saveNext() {
    const move = this.waiting.shift()
    this.saving = Boolean(move)
    if (!move) return

    const form = move.card.querySelector(".card-move-form")
    form.elements.position.value = move.order.indexOf(move.card.id) + 1
    form.addEventListener("turbo:submit-end", ({ detail }) => {
      if (detail.success) this.kept = move.order
      else this.putBack()
      this.saveNext()
    }, { once: true })
    form.requestSubmit()
  }

  // A save failed: the page's banner says so, and the board goes back to the order that is kept. Moves made after the
  // one that failed were made on top of it, so they go too.
  putBack() {
    this.waiting = []
    this.kept.forEach((id) => this.element.append(document.getElementById(id)))
  }

  get cards() {
    return [ ...this.element.querySelectorAll(":scope > .card") ]
  }

  // Cards by id, not by element: a tick draws its card again.
  get order() {
    return this.cards.map((card) => card.id)
  }
}
