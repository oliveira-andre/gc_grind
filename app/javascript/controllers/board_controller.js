import { Controller } from "@hotwired/stimulus"

// Narrows the board to the cards matching the search box and the "Still to do" chips.
export default class extends Controller {
  static targets = [ "search", "left", "card", "empty" ]

  // Something may have been typed before this controller was ready.
  connect() {
    this.filter()
  }

  // A card stays when it has one of the pressed dungeons left. The chip without a dungeon is "Any dungeon"; with no
  // chip pressed every card stays.
  filter() {
    const query = this.searchTarget.value.trim().toLowerCase()
    const pressed = this.leftTargets.filter((chip) => chip.getAttribute("aria-pressed") === "true")
    const any = pressed.some((chip) => !chip.dataset.dungeon)
    const wanted = pressed.map((chip) => chip.dataset.dungeon)

    this.cardTargets.forEach((card) => {
      const left = card.dataset.left.split(" ").filter(Boolean)
      const toDo = pressed.length === 0 || (any ? left.length > 0 : left.some((key) => wanted.includes(key)))
      card.hidden = !card.dataset.name.includes(query) || !toDo
    })
    this.emptyTarget.hidden = this.cardTargets.some((card) => !card.hidden)
  }

  // Presses a chip or lets go of it. "Any dungeon" stands for all of them, so pressing it lets go of the dungeons' own
  // chips, and pressing one of those lets go of it.
  narrow({ currentTarget: chip }) {
    const on = chip.getAttribute("aria-pressed") !== "true"
    const any = !chip.dataset.dungeon

    this.leftTargets.forEach((other) => {
      if (!other.dataset.dungeon !== any) other.setAttribute("aria-pressed", "false")
    })
    chip.setAttribute("aria-pressed", String(on))
    this.filter()
  }

  // A tick re-renders its card. That neither shows a hidden card nor hides a visible one, not even one that no longer
  // matches: another card would move under the pointer. It goes the next time the search or a chip is used.
  keepHidden(event) {
    if (event.target === event.currentTarget && event.detail.attributeName === "hidden") event.preventDefault()
  }

  clear() {
    this.searchTarget.value = ""
    this.filter()
  }
}
