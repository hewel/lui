// The keyed table of js-framework-benchmark (krausest), on lui (Gleam).
// Four variants render the exact same DOM as @effect/ui's entry.ts and run through
// the exact same harness.ts settle (`hops === 0`) and DOM assertions:
//
//   lui-plain      every row is plain keyed elements in Table's view
//   lui-lazy       plain, with each row behind `html.lazy2`
//   lui-component  a child Row component per row (props-equality skip + step.emit)
//   lui-titled     lui-component with `head.Title("Rows")` folded on render
import { install } from "../../../ui/packages/ui/benchmark/rows/harness.ts"
import {
  dispose_root,
  hydrate_ssr,
  mount_variant,
  on_root_adopted,
  render_ssr,
  send_add,
  send_clear,
  send_remove,
  send_run,
  send_select,
  send_swap,
  send_update,
} from "../../build/dev/javascript/lui/lui/bench/rows_bench.mjs"
import {
  SsrResult$SsrResult$html,
  SsrResult$SsrResult$state_json,
} from "../../build/dev/javascript/lui/lui/html/server.mjs"

const dispatch = (root, message) => {
  switch (message._tag) {
    case "Run":
      send_run(root, message.count)
      return
    case "Add":
      send_add(root, message.count)
      return
    case "Update":
      send_update(root)
      return
    case "Clear":
      send_clear(root)
      return
    case "Swap":
      send_swap(root)
      return
    case "Select":
      send_select(root, message.id)
      return
    case "Remove":
      send_remove(root, message.id)
      return
    default:
      throw new Error("bench: unknown message tag " + String(message._tag))
  }
}

const mount = (name) => async (container) => {
  const root = mount_variant(name, container)
  return {
    send: (message) => dispatch(root, message),
    close: async () => {
      dispose_root(root)
    },
  }
}

install({
  "lui-plain": mount("lui-plain"),
  "lui-lazy": mount("lui-lazy"),
  "lui-component": mount("lui-component"),
  "lui-titled": mount("lui-titled"),
})

// -- server rendering and hydration ---------------------------------------------------------------
// The same tables, starting with 1,000 rows. `renderTable` renders via `server.render_to_html`
// (producing HTML + serialized state_json), and `hydrateTable` hydrates via `hydrate.hydrate`
// until `adopted`, asserting exact DOM node adoption.

const check = (condition, message) => {
  if (!condition) throw new Error("bench check failed: " + message)
}

const renderTable = async (name, profile = false) => {
  if (profile) console.profile("render")
  const start = performance.now()
  const rendered = render_ssr(name)
  const render = performance.now() - start
  if (profile) console.profileEnd("render")
  return {
    html: SsrResult$SsrResult$html(rendered),
    json: SsrResult$SsrResult$state_json(rendered),
    render,
  }
}

const hydrateTable = async (name, { html, json }, profile = false) => {
  const container = document.body.appendChild(document.createElement("div"))
  container.innerHTML = html
  const first = container.querySelector("tr")
  check(
    container.querySelectorAll("tr").length === 1000,
    "the server rendered every row"
  )
  if (profile) console.profile("hydrate")
  const start = performance.now()
  const root = hydrate_ssr(name, container, json)
  await new Promise((resolve) => on_root_adopted(root, resolve))
  const hydrate = performance.now() - start
  if (profile) console.profileEnd("hydrate")
  check(
    container.querySelector("tr") === first &&
      container.querySelectorAll("tr").length === 1000,
    "adopted"
  )
  dispose_root(root)
  container.remove()
  return hydrate
}

window.renderTable = renderTable
window.hydrateTable = hydrateTable
window.ssr = async (name, profile = false) => {
  const fixture = await renderTable(name, profile)
  return {
    render: fixture.render,
    hydrate: await hydrateTable(name, fixture, profile),
  }
}
