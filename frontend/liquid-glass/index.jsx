import { createPortal, flushSync } from "react-dom"
import { createRoot } from "react-dom/client"
import { getGlassEngine } from "./upstream/engine"
import { GlassLayer } from "./upstream/glass-layer"
import { GlassTabs } from "./upstream/glass-tabs"
import { GlassSelect } from "./upstream/glass-select"
import { createToaster, GlassToaster } from "./upstream/glass-toast"
import { GlassButtonGroup, GlassButtonGroupItem, GlassButtonGroupText } from "./upstream/glass-button-group"
import { GlassDropdownMenu, GlassDropdownMenuContent, GlassDropdownMenuItem, GlassDropdownMenuTrigger } from "./upstream/glass-dropdown-menu"
import { RangeSlider } from "./upstream/controls/RangeSlider"
import { Switch } from "./upstream/controls/Switch"
import { getGlassRuntime } from "./upstream/controls/glass/runtime"

function appearance() {
  const body = document.body
  const dark = body.classList.contains("notae-theme-dark") ||
    (body.classList.contains("notae-theme-system") && matchMedia("(prefers-color-scheme: dark)").matches)
  const intensity = body.style.getPropertyValue("--notae-glass-preview") ||
    body.style.getPropertyValue("--notae-glass-intensity") || "55"
  return {
    amount: Number(intensity) / 100,
    theme: dark ? "dark" : "light",
    color: dark ? "#a8c5f7" : "#315eaa"
  }
}

function iconOf(element) {
  const path = element.querySelector("svg path")
  if (!path) return null

  return (
    <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor"
      strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={path.getAttribute("d")} />
    </svg>
  )
}

function labelOf(input) {
  return Array.from(input.labels, label => label.textContent.trim()).find(Boolean) || input.getAttribute("aria-label")
}

export function mountGlassToaster(body, signal) {
  const slot = document.createElement("div")
  slot.setAttribute("data-turbo-temporary", "")
  body.append(slot)
  const root = createRoot(slot)
  const toast = createToaster()
  const { amount } = appearance()
  signal.addEventListener("abort", () => {
    toast.dismiss()
    root.unmount()
    slot.remove()
  }, { once: true })

  // Mount the live region before adding the first message. Keep the document
  // still on autosave, including while the user is typing or scrolling.
  flushSync(() => root.render(
    <GlassToaster toaster={toast} aria-label="Notifications" className="notae-toaster"
      gather={false} tint={1 - 0.4 * amount} blur={10.25 * amount} optics={{ refraction: amount }} />
  ))
  return (message, alert) => {
    const type = alert ? "error" : "success"
    const previous = toast.toasts().find(item => item.type === type && item.title === message)
    toast[type](message, { id: previous?.id, duration: alert ? 10000 : 5000 })
  }
}

function surfaceFor(container, amount) {
  const shellSurface = container.dataset.notaeGlassSurface
  if (!shellSurface) {
    return <GlassLayer disabled={amount === 0} swell={false}
      tint={0.78} blur={16 * amount} backdrop=".notae-main"
      optics={{ refraction: amount, rim: amount, dispersion: 0, dark: { tint: 0.86 } }} />
  }

  // A sharper rounded bezel shows the page slipping under these floating surfaces.
  // The tint stays strong enough for labels in both themes.
  return <GlassLayer disabled={amount === 0} swell={false} restHeight={64}
    backdrop={shellSurface === "toolbar" ? ".notae-main" : ".notae-shell"}
    tint={0.92 - 0.26 * amount} blur={9 - 6 * amount}
    optics={{
      bendMode: "bezel",
      bendDepth: 0.38,
      refraction: 3 * amount,
      rimShine: 0.8 * amount,
      dispersion: 0.1 * amount,
      frostEdge: 0.6,
      saturation: 1 + 0.28 * amount,
      light: 0.8,
      borderColor: "#ffffff",
      borderAlpha: 0.24 * amount,
      dark: { tint: 0.94 - 0.19 * amount, tintColor: "#222226", borderColor: "#ffffff", borderAlpha: 0.32 * amount }
    }} />
}

function controlFor(container, kind, sources) {
  const { amount, theme, color } = appearance()
  const [first] = sources

  switch (kind) {
    case "surface":
      return createPortal(surfaceFor(container, amount), container)
    case "select":
      return (
        <GlassSelect label={labelOf(first)} value={first.value} disabled={first.disabled} tempo="quick"
          options={Array.from(first.options, option => ({
            label: option.label, value: option.value, disabled: option.disabled
          }))}
          onValueChange={value => {
            if (value == null || value === first.value || first.disabled) return
            first.value = value
            first.dispatchEvent(new Event("input", { bubbles: true }))
            first.dispatchEvent(new Event("change", { bubbles: true }))
          }} />
      )
    case "range":
      return (
        <RangeSlider label={labelOf(first)} value={first.valueAsNumber} min={0} max={100} step={1}
          showValue={false} color={color} theme={theme} size="sm" lensScale={0.8} refraction={37 * amount}
          onChange={value => {
            first.value = String(value)
            first.dispatchEvent(new Event("input", { bubbles: true }))
          }} />
      )
    case "switch":
      return (
        <Switch label={labelOf(first)} checked={first.checked} size="sm" theme={theme} color={color}
          refraction={26 * amount}
          onChange={checked => {
            first.checked = checked
            first.dispatchEvent(new Event("change", { bubbles: true }))
          }} />
      )
    case "segments": {
      const options = sources.map(link => ({
        label: link.getAttribute("aria-label") || link.textContent.trim(),
        value: link.href
      }))
      return (
        <GlassTabs aria-label={container.getAttribute("aria-label")} options={options}
          value={sources.find(link => link.hasAttribute("aria-current"))?.href ?? null}
          onValueChange={href => sources.find(link => link.href === href)?.click()}
          highlightClassName="notae-upstream-selection" size="lg" />
      )
    }
    case "button-group":
      return (
        <GlassButtonGroup material="clear" size="md" aria-label={container.getAttribute("aria-label")}>
          {sources.map((item, index) => item instanceof HTMLAnchorElement ? (
            <GlassButtonGroupItem asChild key={index}>
              <a href={item.href} aria-label={item.getAttribute("aria-label") || undefined}
                data-turbo-preload={item.dataset.turboPreload}>
                {iconOf(item) || item.textContent.trim()}
              </a>
            </GlassButtonGroupItem>
          ) : <GlassButtonGroupText key={index}>{item.textContent.trim()}</GlassButtonGroupText>)}
        </GlassButtonGroup>
      )
    case "menu": {
      const trigger = first.querySelector("summary")
      return (
        <GlassDropdownMenu tempo="quick">
          <GlassDropdownMenuTrigger className="notae-upstream-menu-trigger">
            {iconOf(trigger)}<span className="notae-template-label">{trigger.textContent.trim()}</span>
          </GlassDropdownMenuTrigger>
          <GlassDropdownMenuContent align="end" className="notae-upstream-menu">
            {Array.from(first.querySelectorAll("form button[type=submit]"), button => (
              <GlassDropdownMenuItem key={button.textContent}
                onSelect={() => button.form.requestSubmit(button)}>
                {button.textContent.trim()}
              </GlassDropdownMenuItem>
            ))}
          </GlassDropdownMenuContent>
        </GlassDropdownMenu>
      )
    }
  }
}

function inputsFor(element, kind) {
  switch (kind) {
    case "range": return [element.querySelector("input[type=range]")]
    case "switch": return [element.querySelector("input[type=checkbox]")]
    case "select": return [element.querySelector("select:not([multiple], [size])")]
    case "segments":
    case "button-group": return Array.from(element.children).filter(child => child.matches("a, .notae-kalendarium-date-label"))
    case "menu": return [element.querySelector("details")]
    default: return []
  }
}

function hasPaint(canvas) {
  const context = canvas?.getContext("2d")
  if (!context || !canvas.width || !canvas.height) return false

  const pixels = context.getImageData(Math.floor(canvas.width / 2), 0, 1, canvas.height).data
  return pixels.some((channel, index) => index % 4 === 3 && channel > 0)
}

function waitForReady(slot, usesControlRenderer, signal) {
  return new Promise(resolve => {
    const started = performance.now()
    function check() {
      if (signal.aborted) return resolve(false)
      if (usesControlRenderer ? hasPaint(slot.querySelector("canvas")) : slot.firstElementChild) return resolve(true)
      if (performance.now() - started > 10000) return resolve(false)
      setTimeout(check, 100)
    }
    requestAnimationFrame(check)
  })
}

export async function mountLiquidGlass(element, kind, signal) {
  if (signal.aborted || !getGlassEngine()) return

  const usesControlRenderer = kind === "range" || kind === "switch"
  if (usesControlRenderer) getGlassRuntime()
  const sources = inputsFor(element, kind)
  if (sources.some(source => !source) || (kind !== "surface" && sources.length === 0)) return
  if (kind === "select" && (!labelOf(sources[0]) || sources[0].options.length > 20)) return

  const isSurface = kind === "surface"
  const slot = document.createElement("div")
  slot.className = `notae-upstream-widget notae-upstream-${kind}`
  slot.inert = true
  if (isSurface) element.setAttribute("data-glass-host", "")
  else element.append(slot)

  const root = createRoot(slot)
  const render = () => root.render(controlFor(element, kind, sources))
  const fallbacks = sources.map(source => kind === "switch" ? source.closest("label") || source : source)
  const bodyObserver = new MutationObserver(render)
  const sourceObserver = new MutationObserver(render)
  const systemTheme = matchMedia("(prefers-color-scheme: dark)")

  const dispose = () => {
    bodyObserver.disconnect()
    sourceObserver.disconnect()
    systemTheme.removeEventListener("change", render)
    sources.forEach(source => source.removeEventListener("change", render))
    root.unmount()
    slot.remove()
    element.removeAttribute("data-notae-glass-active")
    if (isSurface) element.removeAttribute("data-glass-host")
    fallbacks.forEach(fallback => fallback.removeAttribute("data-notae-glass-fallback"))
  }

  signal.addEventListener("abort", dispose, { once: true })
  bodyObserver.observe(document.body, { attributes: true, attributeFilter: ["class", "style"] })
  if (kind === "select") {
    const [select] = sources
    sourceObserver.observe(select, { attributes: true, childList: true, subtree: true,
      attributeFilter: ["disabled", "selected", "label", "value"] })
    for (const label of select.labels) {
      label.addEventListener("click", event => {
        if (slot.inert) return
        event.preventDefault()
        slot.querySelector('[role="combobox"]')?.focus()
      }, { signal })
    }
  }
  if (kind === "segments" || kind === "button-group") {
    sources.forEach(source => sourceObserver.observe(source, {
      attributes: true, attributeFilter: ["href", "aria-current"], childList: true
    }))
  }
  systemTheme.addEventListener("change", render)
  sources.forEach(source => source.addEventListener("change", render))
  render()

  if (isSurface) return

  const ready = await waitForReady(slot, usesControlRenderer, signal)
  if (signal.aborted) return
  if (!ready) {
    signal.removeEventListener("abort", dispose)
    dispose()
    return
  }

  const activate = () => {
    if (fallbacks.some(fallback => fallback.contains(document.activeElement))) return

    element.removeEventListener("focusout", activateAfterFocus)
    fallbacks.forEach(fallback => fallback.setAttribute("data-notae-glass-fallback", ""))
    slot.inert = false
    element.setAttribute("data-notae-glass-active", kind)
  }
  const activateAfterFocus = () => queueMicrotask(() => { if (!signal.aborted) activate() })
  element.addEventListener("focusout", activateAfterFocus, { signal })
  activate()
}
