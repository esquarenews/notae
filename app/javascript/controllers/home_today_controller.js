import { Controller } from "@hotwired/stimulus"
import { Turbo, cable } from "@hotwired/turbo-rails"

export default class extends Controller {
  static values = { workspaceId: String, url: String }

  connect() {
    this.subscription = cable.subscribeTo(
      { channel: "WorkspaceHomeChannel", workspace_id: this.workspaceIdValue },
      { connected: () => this.schedule(), received: () => this.schedule() }
    )
    // Also catch midnight, provider syncs and missed messages after sleep.
    this.fallback = setInterval(() => this.schedule(), 30000)
  }

  disconnect() {
    this.subscription.then(subscription => subscription.unsubscribe())
    clearInterval(this.fallback)
    clearTimeout(this.timer)
    this.timer = null
    this.request?.abort()
  }

  schedule() {
    if (document.hidden || !this.element.isConnected || this.timer) return
    this.timer = setTimeout(() => {
      this.timer = null
      this.refresh()
    }, 200)
  }

  async refresh() {
    if (document.hidden || this.element.querySelector("form[aria-busy=true]")) return
    if (this.request) {
      this.refreshAgain = true
      return
    }

    const request = new AbortController()
    this.request = request
    try {
      const response = await fetch(this.urlValue, {
        headers: { "X-Home-Version": this.element.dataset.version },
        cache: "no-store",
        signal: request.signal
      })
      if (response.redirected || [401, 403, 404].includes(response.status)) {
        this.element.textContent = "Home is unavailable. Reload the page to check your access."
        delete this.element.dataset.version
        return
      }
      if (!response.ok || response.status === 204) return
      const html = await response.text()
      if (request.signal.aborted || !this.element.isConnected) return
      const next = new DOMParser().parseFromString(html, "text/html").querySelector(".notae-home-today")
      if (!next) return
      Turbo.morphElements(this.element, next)
      if (document.body.dataset.clockFormat !== next.dataset.clockFormat) {
        document.body.dataset.clockFormat = next.dataset.clockFormat
        window.dispatchEvent(new Event("notae:clock-changed"))
      }
    } catch (error) {
      // A temporary network failure leaves the current cards available until we reconnect.
      if (!request.signal.aborted) console.warn("Home refresh failed", error)
    } finally {
      this.request = null
      if (this.refreshAgain) this.schedule()
      this.refreshAgain = false
    }
  }

  async saveStatus({ target: select }) {
    const form = select.form
    if (form.hasAttribute("aria-busy")) return
    this.request?.abort()
    const feedback = form.querySelector("[role=status]")
    clearTimeout(feedback.hideTimer)
    form.setAttribute("aria-busy", "true")
    feedback.textContent = "Saving…"
    try {
      // Serialize changes to the same row while letting different rows save independently.
      do {
        const status = select.value
        const response = await fetch(form.action, {
          method: form.method,
          body: new FormData(form),
          headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content || "" },
          redirect: "error"
        })
        if (!response.ok || (await response.json()).status !== status) throw new Error("Status update failed")
        select.dataset.savedValue = status
      } while (select.value !== select.dataset.savedValue)
      feedback.textContent = "Saved"
    } catch {
      select.value = select.dataset.savedValue
      feedback.textContent = "Couldn’t save"
    } finally {
      form.removeAttribute("aria-busy")
      feedback.hideTimer = setTimeout(() => { feedback.textContent = "" }, 3000)
      this.schedule()
    }
  }
}
