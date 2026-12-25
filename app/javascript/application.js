// Entry point bundled by esbuild (see package.json "build").
import "@hotwired/turbo-rails"
import "./controllers"
import "./form_checks"

// Busy state: the button that submitted a form shows a spinner until the server answers.
document.addEventListener("turbo:submit-start", ({ detail }) => {
  const button = detail.formSubmission.submitter
  if (!button) return
  button.classList.add("is-busy")
  button.setAttribute("aria-busy", "true")
})

document.addEventListener("turbo:submit-end", ({ detail }) => {
  const button = detail.formSubmission.submitter
  if (!button) return
  button.classList.remove("is-busy")
  button.removeAttribute("aria-busy")
})

// Live updates (Turbo Streams): briefly highlight what changed, e.g. a request just confirmed.
document.addEventListener("turbo:before-stream-render", (event) => {
  const render = event.detail.render
  event.detail.render = async (stream) => {
    await render(stream)
    const target = document.getElementById(stream.target)
    const changed = ["prepend", "append"].includes(stream.action)
      ? target?.[stream.action === "prepend" ? "firstElementChild" : "lastElementChild"]
      : target
    if (!changed) return
    changed.classList.remove("highlight-change")
    void changed.offsetWidth // restart the animation
    changed.classList.add("highlight-change")
  }
})

// Signing out clears pages saved for offline use (shared phones).
document.addEventListener("submit", (event) => {
  if (event.target.matches("form[data-forget-offline]")) {
    navigator.serviceWorker?.controller?.postMessage("forget-pages")
  }
})
