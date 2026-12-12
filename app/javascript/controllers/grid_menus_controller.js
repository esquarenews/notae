import { Controller } from "@hotwired/stimulus"

// The view bar can start below a tall cover or move up as the workspace scrolls.
// Size the open disclosure against the visible workspace, including the sticky header.
export default class extends Controller {
  connect() {
    this.shell = this.element.closest(".notae-shell")
    this.toolbar = this.shell.querySelector(".notae-topbar")
    this.workspace = this.element.closest(".notae-content-scroll")
    this.onToggle = event => {
      const menu = event.target
      if (!menu.querySelector(":scope > [data-notae-glass-surface='menu']")) return
      if (menu.open) this.open(menu)
      else if (menu === this.menu) this.reset()
    }
    this.schedule = () => {
      this.frame ||= requestAnimationFrame(() => this.position())
    }
    this.dismiss = event => {
      if (!this.element.contains(event.target)) this.menu.open = false
    }
    this.element.addEventListener("toggle", this.onToggle, true)
    const initial = this.element.querySelector("details[open]")
    if (initial) this.open(initial)
  }

  disconnect() {
    this.element.removeEventListener("toggle", this.onToggle, true)
    this.reset()
  }

  open(menu) {
    if (this.menu && this.menu !== menu) this.menu.open = false
    this.reset()
    this.menu = menu
    this.panel = menu.querySelector(":scope > [data-notae-glass-surface='menu']")
    if (!this.panel) return
    this.workspace.addEventListener("scroll", this.schedule, { passive: true })
    window.addEventListener("resize", this.schedule)
    document.addEventListener("click", this.dismiss)
    this.position()
  }

  position() {
    this.frame = null
    if (this.shell.classList.contains("is-mobile-viewport")) {
      this.clearPosition()
      return
    }

    const trigger = this.menu.getBoundingClientRect()
    const bounds = this.workspace.getBoundingClientRect()
    const top = Math.max(bounds.top, this.toolbar?.getBoundingClientRect().bottom || 0)
    const above = trigger.top - top
    const below = Math.min(bounds.bottom, window.innerHeight) - trigger.bottom
    const opensUp = above > below
    // Leave 8px next to the trigger and a 16px gutter at the viewport edge.
    const available = Math.max(0, Math.floor(Math.max(above, below)) - 24)
    this.panel.classList.toggle("opens-up", opensUp)
    this.panel.style.setProperty("--grid-menu-room", `${available}px`)
  }

  escape(event) {
    if (!this.menu || event.defaultPrevented) return
    event.preventDefault()
    this.menu.open = false
    this.menu.querySelector("summary").focus({ preventScroll: true })
  }

  clearPosition() {
    this.panel?.classList.remove("opens-up")
    this.panel?.style.removeProperty("--grid-menu-room")
  }

  reset() {
    cancelAnimationFrame(this.frame)
    this.frame = null
    this.workspace.removeEventListener("scroll", this.schedule)
    window.removeEventListener("resize", this.schedule)
    document.removeEventListener("click", this.dismiss)
    this.clearPosition()
    this.panel = null
    this.menu = null
  }
}
