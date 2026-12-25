// Mandatory fields on every form:
//  • a red star on the label of every required field (added automatically, also for fields that
//    become required, e.g. phone when WhatsApp updates are chosen);
//  • a message right under a field as soon as it's left empty or invalid (keyup, input, change, blur);
//  • submitting is blocked until every required field is filled, with the first problem focused.
// The server checks the same rules. Forms with their own checks opt out with data-form-checks="off".
//
// Extra rules, set on the input:
//   data-required-unless-checked="id1,id2"  required unless one of these checkboxes is ticked
//   data-required-unless="field name=value"  required unless that field has that value
//   data-required-one-of="group"             at least one field of the group must be filled
// Every phone box (type="tel") must hold a valid number: India +91 and 10 digits starting 6-9,
// other countries + code and 7-15 digits. "98765 43210" becomes "+91 98765 43210" when you leave the box.

const FIELDS = "input:not([type=hidden]):not([type=submit]):not([type=button]), select, textarea"
const touched = new WeakSet()

function text(key) {
  return document.body?.dataset[key] || ""
}

function managed(form) {
  return form && form.dataset.formChecks !== "off"
}

// Where to put the star (and the message) for a field.
function labelFor(field) {
  if (field.type === "radio" || field.type === "checkbox") {
    const group = field.closest("[role=radiogroup]")
    if (group?.getAttribute("aria-labelledby")) return document.getElementById(group.getAttribute("aria-labelledby"))
    if (field.type === "radio") {
      let node = field.parentElement
      for (let i = 0; i < 5 && node; i++, node = node.parentElement) {
        const heading = node.querySelector(":scope > .label, :scope > legend")
        if (heading) return heading
      }
    }
  }
  return field.id ? document.querySelector(`label[for="${CSS.escape(field.id)}"]`) : null
}

function errorAnchor(field) {
  if (field.type === "radio") {
    return field.closest("[role=radiogroup]") || field.closest(".grid, fieldset") || field.parentElement
  }
  return field
}

// Conditional rules switch the `required` attribute on and off.
function applyConditions(root = document) {
  root.querySelectorAll("[data-required-unless-checked], [data-required-unless]").forEach((field) => {
    let required = true
    const ids = field.dataset.requiredUnlessChecked
    if (ids) required = !ids.split(",").some((id) => document.getElementById(id.trim())?.checked)
    const rule = field.dataset.requiredUnless
    if (required && rule) {
      const [ name, value ] = rule.split("=")
      const form = field.form || document
      const other = [ ...form.querySelectorAll(`[name="${CSS.escape(name)}"]`) ]
      const current = other.find((o) => (o.type === "radio" || o.type === "checkbox") ? o.checked : true)?.value
      required = current !== value
    }
    field.required = required
  })
}

function markLabels(root = document) {
  applyConditions(root)
  root.querySelectorAll("form").forEach((form) => {
    if (!managed(form)) return
    if (form.querySelector("[required], [data-required-one-of]")) form.setAttribute("novalidate", "")
  })
  document.querySelectorAll(".is-required").forEach((label) => label.classList.remove("is-required"))
  document.querySelectorAll("[required], [data-required-one-of]").forEach((field) => {
    if (field.type === "hidden" || field.disabled || field.closest("[hidden]")) return
    labelFor(field)?.classList.add("is-required")
  })
}

const INDIA = /^\+91[6-9]\d{9}$/
const WORLD = /^\+[1-9]\d{6,14}$/

function compact(value) {
  let phone = value.replace(/[\s\-().]/g, "")
  if (phone.startsWith("00")) phone = `+${phone.slice(2)}`
  let match = phone.match(/^0?([6-9]\d{9})$/) || phone.match(/^91([6-9]\d{9})$/)
  return match ? `+91${match[1]}` : phone
}

// Tidy the number the way the server stores it, but readable: "+91 98765 43210".
function tidyPhone(field) {
  const phone = compact(field.value)
  if (INDIA.test(phone)) field.value = `+91 ${phone.slice(3, 8)} ${phone.slice(8)}`
  else if (phone !== field.value.replace(/[\s\-().]/g, "")) field.value = phone
}

function phoneProblem(value) {
  const phone = compact(value)
  if (phone === "") return null
  if (phone.startsWith("+91")) return INDIA.test(phone) ? null : text("formPhoneIndia")
  if (!phone.startsWith("+")) return text("formPhoneCode")
  return WORLD.test(phone) ? null : text("formPhone")
}

function problem(field) {
  if (field.disabled) return null
  const group = field.dataset.requiredOneOf
  if (group && field.form) {
    const members = [ ...field.form.querySelectorAll(`[data-required-one-of="${CSS.escape(group)}"]`) ]
    if (!members.some((m) => m.value.trim() !== "")) return text("formOneOf")
  }
  if (field.type === "radio" && field.required) {
    const options = field.form ? [ ...field.form.querySelectorAll(`[name="${CSS.escape(field.name)}"]`) ] : [ field ]
    return options.some((o) => o.checked) ? null : text("formRequired")
  }
  if (field.required && field.type !== "checkbox" && field.value.trim() === "") return text("formRequired")
  if (field.type === "tel") return phoneProblem(field.value)
  if (field.validity.valid) return null
  if (field.validity.valueMissing) return text("formRequired")
  if (field.validity.typeMismatch && field.type === "email") return text("formEmail")
  return field.validationMessage
}

function show(field, message) {
  const anchor = errorAnchor(field)
  if (!anchor) return
  const id = `${field.id || field.name.replace(/\W+/g, "_")}-check`
  let box = document.getElementById(id)
  if (!message) {
    box?.remove()
    if (field.type !== "radio") field.classList.remove("ring-2", "ring-red-400")
    field.removeAttribute("aria-invalid")
    return
  }
  if (!box) {
    box = document.createElement("p")
    box.id = id
    box.className = "field-check mt-1 text-sm font-medium text-red-600"
    box.setAttribute("aria-live", "polite")
    anchor.insertAdjacentElement("afterend", box)
  }
  box.textContent = message
  if (field.type !== "radio") field.classList.add("ring-2", "ring-red-400")
  field.setAttribute("aria-invalid", "true")
  const described = new Set((field.getAttribute("aria-describedby") || "").split(" ").filter(Boolean))
  described.add(id)
  field.setAttribute("aria-describedby", [ ...described ].join(" "))
}

function check(field) {
  show(field, problem(field))
  // Fields in the same "one of" group share one message: clear the others when the group is fine.
  const group = field.dataset.requiredOneOf
  if (group && field.form && !problem(field)) {
    field.form.querySelectorAll(`[data-required-one-of="${CSS.escape(group)}"]`).forEach((m) => show(m, null))
  }
}

function onEdit(event) {
  const field = event.target
  if (!field.matches?.(FIELDS) || !managed(field.form)) return
  if (field.matches("[data-required-unless-checked] , input[type=checkbox], input[type=radio], select")) markLabels(field.form || document)
  if (field.type === "tel" && event.type === "focusout" && field.value.trim() !== "") tidyPhone(field)
  if (event.type === "focusout" || event.type === "change") touched.add(field)
  if (event.type === "keyup" || event.type === "input") touched.add(field)
  if (touched.has(field)) check(field)
}

function onSubmit(event) {
  const form = event.target
  if (!(form instanceof HTMLFormElement) || !managed(form)) return
  applyConditions(form)
  const fields = [ ...form.querySelectorAll(FIELDS) ].filter((f) => !f.closest("[hidden]"))
  let first = null
  fields.forEach((field) => {
    touched.add(field)
    const message = problem(field)
    show(field, message)
    if (message && !first) first = field
  })
  if (first) {
    event.preventDefault()
    event.stopImmediatePropagation()
    // Step-by-step forms open the step with the problem before we focus it.
    form.dispatchEvent(new CustomEvent("form-checks:invalid", { detail: { field: first } }))
    first.focus({ preventScroll: true })
    first.scrollIntoView({ behavior: "smooth", block: "center" })
  }
}

// For step-by-step forms: check only the fields of one step. Shows the messages and
// returns the first field with a problem (or null).
export function checkFields(container) {
  applyConditions(container.closest("form") || document)
  let first = null
  container.querySelectorAll(FIELDS).forEach((field) => {
    touched.add(field)
    const message = problem(field)
    show(field, message)
    if (message && !first) first = field
  })
  return first
}

export function refreshStars() {
  markLabels()
}

document.addEventListener("keyup", onEdit)
document.addEventListener("input", onEdit)
document.addEventListener("change", onEdit)
document.addEventListener("focusout", onEdit)
document.addEventListener("submit", onSubmit, true)
document.addEventListener("turbo:load", () => markLabels())
document.addEventListener("turbo:frame-load", (e) => markLabels(e.target))
document.addEventListener("turbo:render", () => markLabels())
// Forms that arrive later (Turbo Streams) get their stars too.
let pending = null
new MutationObserver(() => {
  clearTimeout(pending)
  pending = setTimeout(() => markLabels(), 100)
}).observe(document.documentElement, { childList: true, subtree: true })
