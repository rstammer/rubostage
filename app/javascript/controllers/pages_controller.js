import { Controller } from "@hotwired/stimulus"

// Pages instead of scrolling: the items are dealt out over as many pages as
// the height of the list asks for, and two buttons turn them. It opens on
// the page that holds the current item, and deals again whenever the list
// changes its size or its items.
export default class extends Controller {
  static targets = ["list", "item", "pager", "count", "previous", "next"]

  connect() {
    this.page = null
    this.deal = this.deal.bind(this)
    this.observer = new ResizeObserver(this.deal)
    this.observer.observe(this.listTarget)
    document.addEventListener("turbo:morph", this.deal)
  }

  disconnect() {
    this.observer.disconnect()
    document.removeEventListener("turbo:morph", this.deal)
  }

  itemTargetConnected() {
    if (this.observer) requestAnimationFrame(this.deal)
  }

  previous() {
    this.turn(this.page - 1)
  }

  next() {
    this.turn(this.page + 1)
  }

  turn(page) {
    this.page = page
    this.deal()
  }

  deal() {
    const room = this.listTarget.clientHeight
    if (room === 0) return

    this.itemTargets.forEach((item) => { item.hidden = false })
    const pages = [[]]
    let used = 0
    this.itemTargets.forEach((item) => {
      const height = item.offsetHeight
      if (used + height > room && pages.at(-1).length > 0) {
        pages.push([])
        used = 0
      }
      pages.at(-1).push(item)
      used += height
    })

    if (this.page === null) {
      const current = pages.findIndex((items) => items.some((item) => item.querySelector("[aria-current], .is-current")))
      this.page = Math.max(current, 0)
    }
    this.page = Math.min(Math.max(this.page, 0), pages.length - 1)

    pages.forEach((items, index) => items.forEach((item) => { item.hidden = index !== this.page }))
    this.pagerTarget.style.visibility = pages.length > 1 ? "visible" : "hidden"
    this.countTarget.textContent = `${this.page + 1} / ${pages.length}`
    this.previousTarget.disabled = this.page === 0
    this.nextTarget.disabled = this.page === pages.length - 1
  }
}
