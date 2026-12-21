import { Controller } from "@hotwired/stimulus"

// The stage on the front door: steps through a song without a sound, a bar
// per chord, the way the stage follows Sonic Pi. The chords of the part
// stand in a row and the one that sounds is turned inside out. The lamps
// count the beats, the bricks are the form and jump there when pressed. It starts by itself
// and Stopp holds it. For a visitor who has asked their system for less
// motion the chords still change, but the lamps stand still.
export default class extends Controller {
  static targets = ["part", "row", "cell", "brick", "beat"]
  static values = { steps: Array, bpm: Number, beats: { type: Number, default: 4 } }

  connect() {
    this.step = 0
    this.beat = 0
    this.still = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.play()
  }

  disconnect() {
    clearInterval(this.clock)
  }

  play() {
    if (this.clock) return

    this.clock = setInterval(() => this.tick(), 60000 / this.bpmValue)
  }

  stop() {
    clearInterval(this.clock)
    this.clock = null
  }

  // To the first chord of the part that was pressed, at once.
  jump(event) {
    const position = Number(event.currentTarget.dataset.position)
    this.step = this.stepsValue.findIndex((step) => step.position === position)
    this.beat = 0
    this.show()
  }

  tick() {
    this.beat = (this.beat + 1) % this.beatsValue
    if (this.beat === 0) this.step = (this.step + 1) % this.stepsValue.length
    this.show()
  }

  show() {
    const now = this.stepsValue[this.step]
    this.partTarget.textContent = now.part
    this.rowTargets.forEach((row) => { row.hidden = row.dataset.part !== now.part })
    this.cellTargets.forEach((cell) => {
      cell.classList.toggle("door-cell-now", cell.dataset.part === now.part && Number(cell.dataset.bar) === now.bar)
    })
    this.brickTargets.forEach((brick) => brick.classList.toggle("brick-now", Number(brick.dataset.position) === now.position))
    this.beatTargets.forEach((lamp, beat) => lamp.classList.toggle("lamp-on", beat === (this.still ? 0 : this.beat)))
  }
}
