import { Controller } from "@hotwired/stimulus"

// One queue per signed-in document. Turbo can replace any of the flash hosts
// without replacing the queue or replaying notifications on Back.
export default class extends Controller {
  static targets = ["stack"]

  connect() {
    this.listeners = new AbortController()
    const { signal } = this.listeners
    document.addEventListener("turbo:before-cache", () => this.clear(), { signal })
    window.addEventListener("pagehide", () => this.clear(), { signal })
    this.element.addEventListener("page-title:saved", event => {
      if (!this.enabled()) return
      const message = event.detail.resource === "database" ? "Grid saved" : "Page saved"
      this.present([{ message }], event.detail.status)
    }, { signal })
  }

  disconnect() {
    this.listeners.abort()
    this.clear()
  }

  clear() {
    this.session?.abort()
    this.session = null
    this.notify = null
  }

  enabled() {
    return !this.listeners.signal.aborted && this.element.style.getPropertyValue("--notae-glass-intensity").trim() !== "0" &&
      !matchMedia("(prefers-reduced-transparency: reduce), (forced-colors: active)").matches
  }

  stackTargetConnected(stack) {
    // Initial targets connect before the controller itself.
    queueMicrotask(() => {
      if (!stack.isConnected || !this.enabled()) return
      const messages = Array.from(stack.children, item => ({
        message: item.textContent.trim(), alert: item.getAttribute("role") === "alert"
      }))
      this.present(messages.reverse(), stack)
    })
  }

  async present(messages, fallback) {
    this.session ||= new AbortController()
    const { signal } = this.session
    if (fallback) fallback.hidden = true
    try {
      const { mountGlassToaster } = await import("notae-liquid-glass")
      if (signal.aborted || !this.element.isConnected) return
      const dialog = document.querySelector("dialog[open]")
      if (dialog) {
        dialog.addEventListener("close", () => this.present(messages, fallback), { once: true, signal })
        return
      }
      this.notify ||= mountGlassToaster(this.element, signal)
      for (const { message, alert } of messages) this.notify(message, alert)
    } catch {
      // Keep the original Rails feedback if the optional component cannot load.
      if (fallback) fallback.hidden = false
    }
  }
}
