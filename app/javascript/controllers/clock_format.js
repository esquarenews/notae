export function clockLabel(instant, timeZone) {
  const use24 = document.body.dataset.clockFormat !== "12"
  return new Intl.DateTimeFormat("en-US", {
    hour: use24 ? "2-digit" : "numeric",
    hourCycle: use24 ? "h23" : "h12",
    minute: "2-digit",
    timeZone
  }).format(instant)
}
