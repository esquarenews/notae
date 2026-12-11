import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { kind: String }

  connect() {
    this.preferences = matchMedia("(prefers-reduced-transparency: reduce), (forced-colors: active)")
    this.sync = this.sync.bind(this)
    this.suspend = this.suspend.bind(this)
    this.resume = this.resume.bind(this)
    this.cached = false
    this.menuSurface = this.element.dataset.notaeGlassSurface === "menu"
    this.preferences.addEventListener("change", this.sync)
    document.addEventListener("turbo:before-cache", this.suspend)
    document.addEventListener("turbo:load", this.resume)

    if (!window.IntersectionObserver || !window.ResizeObserver || !window.WebGL2RenderingContext) return

    this.visibility = new IntersectionObserver(([entry]) => {
      this.visible = entry.isIntersecting
      if (!this.visible) {
        if (this.menuSurface) this.unmount()
        return
      }
      if (!this.menuSurface) this.visibility.disconnect()
      this.sync()
    })
    this.visibility.observe(this.element)
  }

  disconnect() {
    this.visible = false
    this.visibility?.disconnect()
    this.preferences.removeEventListener("change", this.sync)
    document.removeEventListener("turbo:before-cache", this.suspend)
    document.removeEventListener("turbo:load", this.resume)
    this.unmount()
  }

  suspend() {
    this.cached = true
    this.unmount()
  }

  resume() {
    this.cached = false
    this.sync()
  }

  unmount() {
    this.mount?.abort()
    this.mount = null
  }

  async sync() {
    if (this.preferences.matches) {
      this.unmount()
      return
    }
    if (this.cached || !this.visible || this.mount) return
    if (getComputedStyle(document.body).getPropertyValue("--notae-glass-intensity").trim() === "0") return

    this.mount = new AbortController()
    const { signal } = this.mount
    try {
      const { mountLiquidGlass } = await import("notae-liquid-glass")
      if (!signal.aborted) await mountLiquidGlass(this.element, this.kindValue, signal)
    } catch {
      if (!signal.aborted) this.unmount()
    }
  }
}
