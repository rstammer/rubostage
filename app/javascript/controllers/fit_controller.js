import { Controller } from "@hotwired/stimulus"

// The whole text at once, as large as the room allows: no pages and no
// scrolling, because the hands are on the guitar. The stanzas stand in
// columns; for every number of columns the largest type is worked out at
// which no line breaks and nothing runs past the bottom, and the number
// that gives the largest type wins.
const GAP = 2.5 // em between the columns, as in the stylesheet

export default class extends Controller {
  static targets = ["item"]
  static values = {min: {type: Number, default: 13}, max: {type: Number, default: 80}, columns: {type: Number, default: 6}}

  connect() {
    this.fit = this.fit.bind(this)
    this.later = () => requestAnimationFrame(this.fit)
    this.observer = new ResizeObserver(this.later)
    this.observer.observe(this.element.parentElement)
    const header = document.querySelector("header")
    if (header) this.observer.observe(header)
    window.addEventListener("resize", this.later)
    document.addEventListener("turbo:morph", this.later)
    this.fit()
  }

  disconnect() {
    this.observer.disconnect()
    window.removeEventListener("resize", this.later)
    document.removeEventListener("turbo:morph", this.later)
  }

  fit() {
    const box = this.element
    box.classList.remove("lyrics-focus-flow")
    const top = box.getBoundingClientRect().top + window.scrollY
    box.style.height = `${Math.max(window.innerHeight - top - 20, 160)}px`

    const widest = this.widestLine()
    const width = box.clientWidth
    let best = null
    for (let columns = 1; columns <= this.columnsValue; columns++) {
      box.style.columnCount = columns
      // No line may be wider than its column.
      let high = Math.min(this.maxValue, width / (columns * widest + GAP * (columns - 1)))
      let low = this.minValue
      if (high < low || !this.holds(low)) continue

      if (this.holds(high)) {
        low = high
      } else {
        while (high - low > 0.5) {
          const size = (low + high) / 2
          if (this.holds(size)) low = size
          else high = size
        }
      }
      if (!best || low > best.size) best = {size: low, columns}
    }

    // A text too long for the window at any size, as on a phone, runs down
    // the page in one column instead.
    if (!best) {
      box.classList.add("lyrics-focus-flow")
      box.style.height = "auto"
      best = {size: Math.max(this.minValue, Math.min(20, width / widest)), columns: 1}
    }
    box.style.columnCount = best.columns
    box.style.fontSize = `${best.size}px`
  }

  // Whether the text stays within the height at this size: what does not
  // fit goes into a further column, past the right edge.
  holds(size) {
    this.element.style.fontSize = `${size}px`
    return this.element.scrollWidth <= this.element.clientWidth + 1
  }

  // The longest line, in em.
  widestLine() {
    const probe = document.createElement("span")
    probe.style.cssText = "position:absolute;visibility:hidden;white-space:pre;font-size:100px"
    probe.textContent = this.itemTargets.map((item) => item.textContent).join("\n")
    this.element.append(probe)
    const width = probe.offsetWidth / 100
    probe.remove()
    return Math.max(width, 1)
  }
}
