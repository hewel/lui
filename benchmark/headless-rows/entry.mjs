import {
  dispose_root,
  headless,
  hydrate_component,
  is_adopted,
  mount_component,
  normal,
  on_adopted,
  owner_boundary,
  owner_headless,
  owner_readers,
  owner_wrapped,
  plain,
  render_component_to_html,
  send_reverse,
  send_toggle,
  wrapped
} from "../../build/dev/javascript/lui/lui/bench/headless_rows_bench.mjs"
import {
  SsrResult$SsrResult$html,
  SsrResult$SsrResult$state_json,
} from "../../build/dev/javascript/lui/lui/html/server.mjs"

const plainComp = plain()
const normalComp = normal()
const headlessComp = headless()
const wrappedComp = wrapped()
const ownerHeadlessComp = owner_headless()
const ownerWrappedComp = owner_wrapped()
const ownerBoundaryComp = owner_boundary()
const ownerReadersComp = owner_readers()

const variants = {
  "lui-plain": plainComp,
  "lui-normal": normalComp,
  "lui-headless": headlessComp,
  "lui-wrapped": wrappedComp,
  "lui-owner-headless": ownerHeadlessComp,
  "lui-owner-wrapped": ownerWrappedComp,
  "lui-owner-boundary": ownerBoundaryComp,
  "lui-owner-readers": ownerReadersComp,
  plain: plainComp,
  normal: normalComp,
  headless: headlessComp,
  wrapped: wrappedComp,
  "owner-headless": ownerHeadlessComp,
  "owner-wrapped": ownerWrappedComp,
  "owner-boundary": ownerBoundaryComp,
  "owner-readers": ownerReadersComp
}

const task = () =>
  new Promise((resolve) => {
    const channel = new MessageChannel()
    channel.port1.onmessage = () => resolve()
    channel.port2.postMessage(0)
  })

let hops = 0

/**
 * When `done` first held: after one microtask, or else after as few tasks as it takes. A figure
 * that needed a task has a failed read of the DOM and the wait for the task in it, so `hops`
 * counts those and an update that needed one fails the run.
 */
const settle = async (done, label = "") => {
  await Promise.resolve()
  let end = performance.now()
  if (done()) return end
  for (let i = 0; i < 200; i++) {
    await task()
    hops++
    end = performance.now()
    if (done()) return end
  }
  throw new Error(
    "bench: the change never rendered: " + label + " :: " +
      document.body.innerHTML.slice(0, 600)
  )
}

const check = (condition, message) => {
  if (!condition) throw new Error("bench check failed: " + message)
}

const median = (values) =>
  values.sort((a, b) => a - b)[Math.floor(values.length / 2)]

const waitAdopted = (root) =>
  is_adopted(root)
    ? Promise.resolve()
    : new Promise((resolve) => on_adopted(root, resolve))

const pass = async (name, count, repeats) => {
  const App = variants[name]
  if (!App) throw new Error("bench: unknown variant: " + name)

  hops = 0
  const container = document.body.appendChild(document.createElement("div"))
  const rows = () => container.querySelectorAll("li.row")
  const done = () => container.querySelectorAll("li.row[data-done]").length

  let start = performance.now()
  const root = mount_component(App, count, container)
  const mount = (await settle(() => rows().length === count, name + " mount")) -
    start
  const mountHops = hops
  hops = 0

  const toggle = []
  for (let i = 0; i < repeats; i++) {
    const id = "r" + ((i * 37) % count)
    const before = done()
    start = performance.now()
    send_toggle(root, id)
    toggle.push(
      (await settle(() => Math.abs(done() - before) === 1, name + " toggle")) -
        start
    )
  }

  const reverse = []
  for (let i = 0; i < repeats; i++) {
    const first = rows()[0]
    start = performance.now()
    send_reverse(root)
    reverse.push(
      (await settle(() => rows()[count - 1] === first, name + " reverse")) -
        start
    )
    check(rows().length === count, "every row is still there")
  }

  // A click on one row's button: the child's own state everywhere but in the plain list.
  const click = []
  for (let i = 0; i < repeats; i++) {
    const row = rows()[(i * 53) % count]
    const before = row.outerHTML
    start = performance.now()
    row.querySelector("button").click()
    click.push(
      (await settle(() => row.outerHTML !== before, name + " click")) - start
    )
  }

  // A Provider update from the Poker: one that keeps what it shares, then one that changes it.
  const touch = []
  const open = []
  const poke = container.querySelector("button.poke-touch")
  if (poke !== null) {
    const touches = () => container.querySelector(".touches").textContent
    const opened = () => container.querySelector(".open").textContent
    for (let i = 0; i < repeats; i++) {
      const before = touches()
      start = performance.now()
      poke.click()
      touch.push(
        (await settle(() => touches() !== before, name + " touch")) - start
      )
    }
    for (let i = 0; i < repeats; i++) {
      const before = opened()
      start = performance.now()
      container.querySelector("button.poke-open").click()
      open.push(
        (await settle(() => opened() !== before, name + " open")) - start
      )
      if (name === "lui-owner-readers" || name === "owner-readers") {
        check(
          container.querySelectorAll("li.row[data-open]").length ===
            (opened() === "r0" ? 1 : 0),
          "readers follow"
        )
      }
    }
  }

  const updateHops = hops
  check(
    updateHops === 0,
    name + ": an update rendered later than the first microtask"
  )
  dispose_root(root)
  container.remove()

  const rendered = render_component_to_html(App, count)
  const target = document.body.appendChild(document.createElement("div"))
  target.innerHTML = SsrResult$SsrResult$html(rendered)
  check(
    target.querySelectorAll("li.row").length === count,
    "the server rendered every row"
  )
  const firstRow = target.querySelector("li.row")
  start = performance.now()
  const hydrated = hydrate_component(
    App,
    count,
    target,
    SsrResult$SsrResult$state_json(rendered)
  )
  await waitAdopted(hydrated)
  const hydrate = performance.now() - start
  check(
    target.querySelector("li.row") === firstRow &&
      target.querySelectorAll("li.row").length === count,
    "adopted"
  )
  // Live after hydration: the first row's button answers.
  const before = firstRow.outerHTML
  firstRow.querySelector("button").click()
  await settle(() => firstRow.outerHTML !== before, name + " hydrated click")
  dispose_root(hydrated)
  target.remove()

  return {
    mount,
    hydrate,
    toggle: median(toggle),
    reverse: median(reverse),
    click: median(click),
    touch: touch.length === 0 ? undefined : median(touch),
    open: open.length === 0 ? undefined : median(open),
    mountHops,
    updateHops
  }
}

window.bench = async (name, count) => {
  await pass(name, count, 5)
  return pass(name, count, 21)
}
