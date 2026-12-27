import { Controller } from "@hotwired/stimulus"

// "Tick for several": a dungeon marked for every chosen character at once. Who is chosen lives in the pressed chips and
// nowhere else. What a dungeon's box shows is worked out from the cards, which list the dungeons their character has
// left.
export default class extends Controller {
  static targets = [ "who", "dungeon", "count", "hint", "all", "clear" ]

  connect() {
    this.refresh()
  }

  choose({ currentTarget: chip }) {
    chip.setAttribute("aria-pressed", String(chip.getAttribute("aria-pressed") !== "true"))
    this.refresh()
  }

  // Everyone on the board, whatever the search or the chips hide.
  chooseAll() {
    this.whoTargets.forEach((chip) => chip.setAttribute("aria-pressed", "true"))
    this.refresh()
  }

  clear() {
    this.whoTargets.forEach((chip) => chip.setAttribute("aria-pressed", "false"))
    this.refresh()
  }

  // A card was re-rendered, by a tick on it or by a tick for several, so the boxes may have to change.
  cardChanged(event) {
    if (event.target === event.currentTarget) this.refresh()
  }

  // A box is ticked when everyone chosen has done its dungeon, and "mixed" (a dash) when only some have. Its form
  // carries who is chosen and asks for done, or for not done when everyone has it done already.
  refresh() {
    const chosen = this.whoTargets.filter((chip) => chip.getAttribute("aria-pressed") === "true")
    const left = chosen.map((chip) => document.getElementById(chip.dataset.card).dataset.left.split(" "))
    const anyone = chosen.length > 0

    this.countTarget.textContent = anyone ? `${chosen.length} chosen` : "none chosen"
    this.hintTarget.textContent = anyone ? "a tick is for all of them" : "choose characters first"
    this.allTarget.hidden = chosen.length === this.whoTargets.length
    this.clearTarget.hidden = !anyone

    this.dungeonTargets.forEach((box) => {
      const missing = left.filter((keys) => keys.includes(box.dataset.dungeon)).length
      const done = anyone && missing === 0

      box.setAttribute("aria-pressed", done ? "true" : missing === chosen.length ? "false" : "mixed")
      box.disabled = !anyone
      box.form.elements.on.value = String(!done)
      box.form.querySelectorAll("input[name='ids[]']").forEach((input) => input.remove())
      chosen.forEach((chip) => {
        box.form.append(Object.assign(document.createElement("input"), { type: "hidden", name: "ids[]", value: chip.dataset.id }))
      })
    })
  }
}
