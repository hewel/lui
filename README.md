# lui

An idiomatic **Gleam** (JavaScript target) UI framework ported from [`@effect/ui`](../ui).

`lui` brings `@effect/ui`'s component architecture — typed state machines, fine-grained prop-equality skip boundaries, composable headless `parts`, scoped shared state (`shares`/`reads`), zero-marker SSR with in-place DOM hydration, and a three-tier DOM-free testing pyramid — into standalone Gleam with **only `gleam_stdlib`** as a runtime dependency.

> **Status (`0.1.0`)**: Targets Gleam `>= 1.14.0` on **`target = "javascript"`** only (no Erlang/BEAM target). Ports the core `@effect/ui` runtime and HTML host; companion packages (`@effect/ui-kit`, `@effect/ui-devtools`, `@effect/ui-opentui`, `@effect/ui-native`) are out of scope.

---

## Architecture

`lui` splits cleanly into pure Gleam algorithms (`src/lui/**`) and two thin JavaScript FFI modules (`src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`):

- **Pure Gleam core**: VDOM AST (`lui/view`), HTML/SVG DSL (`lui/html`), component definitions (`lui/component`), state transitions (`lui/step`), two-ended keyed reconciler with Longest Increasing Subsequence (LIS) moves (`lui/internal/kernel`), microtask-batched scheduler (`lui/internal/runtime`), SSR renderer (`lui/html/server`), in-place hydrator (`lui/html/hydrate`), and host-agnostic subsystems (`lui/route`, `lui/router`, `lui/query`, `lui/feature`, `lui/head`, `lui/validation`, `lui/virtualizer`).
- **Thin JS FFI**: Mutable containers (`Ref`, `Vec`, `Int32Vec`, `MutMap`, `MutSet`), SMI-bitflagged `LuiInstance` layout, `fast_equal`, `queueMicrotask` / `try-catch` wrappers, container-level capture-phase event delegation, IME-safe controlled input reconciliation, and `<dialog>` / `[popover]` commit ordering.
- **Tree-shakeable optional engines**: Commands, subscriptions, element mounts, shared state, keep-alive, and `document.head` patching register lazily via module hooks so unused subsystems are dropped by production bundlers.

### `@effect/ui` → `lui` Mapping

| `@effect/ui` Concept / Module | `lui` Module & Idiom | Idiomatic Shift in Gleam |
| --- | --- | --- |
| `@effect/ui` root barrel | `lui` (`src/lui.gleam`) | Convenience facade re-exporting core types & functions |
| `UiSchema` (`TaggedEnum`, `Schema`) | Native Gleam `pub type` ADTs + `component.with_state_codec` / `query.QueryCodec` | Native sum types replace `TaggedEnum`; explicit codecs replace runtime `Schema` JSON derivation |
| `Component` (`Html.component`, `logic`, `lazy`, `$`, `$.evolve`) | `lui/component` + `lui/step` (`new`, `simple`, `logic`, `lazy_load`, `step.stay`/`set`/`evolve`/`run`/`emit`/`send`) | Explicit `Step(model, msg, event)` pipeline instead of `$` method builders and `Effect` returns |
| Headless `parts` (`p.part("button", ...)`) | `component.new_headless`, `part_id`, `enhance`, `enhance_full`, `compose_parts`, `headless` / `headless_plain`, `html.with_part` | Gleam has no rank-2 record fields, so `parts` returns a record of opaque `view.Part` tokens applied via `html.with_part(node, part)` |
| `shares` / `reads` | `step.SharedKey(value, owner_msg)` + `component.with_shares*` / `with_read*` + `view.read` / `view.read_or` / `component.update_read` / `step.send` | Typed `SharedKey` tokens replace class-keyed context propagation |
| `Command` & `HtmlCommand` | `lui/command` (`task`, `task_cancellable`, `stream`, `fallible_task`, `with_mode`, `on_commit`, `on_work`, `after_refetch`, `interrupt`, `invalidate`) | Callback-driven cancellable tasks/streams replace `Effect` programs |
| `Subscription` & `HtmlSubscription` | `lui/subscription` + `lui/html/subscription` (`on_document`, `on_window`, `on_animation_frame`, `every`, `on_popstate`) | Keyed & in-place `DirectSub` subscriptions returning `Unsubscribe` |
| `Mount` | `lui/mount` (`make`, `make_live`, `before_commit`, `with_paint`) + `html.on_mount` | Scoped host-node lifecycle hooks |
| `View` & `Html` | `lui/view` + `lui/html` | Pipe-friendly builders (`node \|> html.class(...) \|> html.on_click(...)`); omits `Canvas` & `Markdown` |
| `Feature` (`Feature.Service` + `Layer`) | `lui/feature` (`define`, `provide`, `provide_async`, `with_features`, `render`, `render_plain`) | `FeatureKey` + `FeatureRegistry` replaces Effect `Layer` DI |
| `Head` & `HtmlHead` | `lui/head` (`Title`, `TitleTemplate`, `Meta`, `Link`, `Lang`, `Dir`, `JsonLd`, `HtmlClass`, `BodyClass`, `fold_head_tree`) | Attached via `component.with_head` / `with_head_reducer` |
| `BrowserHost` | `lui/html/browser_host` (`mount`, `mount_by_id`, `mount_selector`) | Capture-delegated events, plain-data `EventPayload`, synchronous `MountedRoot` handle |
| `HtmlServer` & `HtmlHydrate` | `lui/html/server` & `lui/html/hydrate` | Clean HTML + escaped `state_json` + `ResolvedHead`; omits HTTP/Vite server adapters |
| `Route`, `Router`, `BrowserRouter`, `RouterStack` | `lui/route` + `lui/router` | `lui/router` consolidates browser/memory/test routers, blockers, links, and `RouteStack` |
| `Query` & `QueryPersistence` | `lui/query` (`AsyncResult`, `QueryDef`, `QueryClient`, `QueryCodec`, `dehydrate` / `hydrate`) | SWR cache, dedup, optimistic rollback, and SSR hydration in one module |
| `Validation` | `lui/validation` | 1:1 pure `FieldState`, `Validator`, `ValidationMode`, `ErrorMode`, `FieldMeta`, checklists |
| `Virtualizer` | `lui/virtualizer` | 1:1 pure host-agnostic virtual list & multi-lane grid geometry/planner |
| `MessageLog` | `lui/renderer` (`LogEntry`, `LogKind`) + `play.log` | Built directly into the logged runtime |
| `testing/{Story,Scene,Play,TestHost,Locator,Case,Steps}` | `lui/testing/{story,scene,play,test_host}` | Consolidates locator/step helpers into `Story`, `Scene`, `Play`, and `TestHost` |

> **Intentionally omitted**: `UiAtom` / `UiStruct` (replaced by immutable Gleam records + `step.evolve`, `SharedKey`, and `QueryClient`), `Canvas` / `Markdown`, HTTP/Vite SSR adapters, and non-core packages (`@effect/ui-kit`, `@effect/ui-devtools`, `@effect/ui-opentui`, `@effect/ui-native`).

---

## Quick Start & Idiomatic Examples

### Prerequisites

- Gleam `>= 1.14.0` (verified with `1.19.2`)
- Node.js (for running tests and benchmarks) and a browser bundler (Vite / esbuild) for web apps

### 1. Counter (`component.simple` + `browser_host`)

```gleam
import gleam/int
import lui/component.{type Component}
import lui/html
import lui/html/browser_host
import lui/step

pub type Message {
  Increment
  Decrement
}

pub fn counter() -> Component(Nil, Int, Message, Nil) {
  component.simple(
    name: "Counter",
    init: fn() { step.stay(0) },
    update: fn(model, message) {
      case message {
        Increment -> step.stay(model + 1)
        Decrement -> step.stay(model - 1)
      }
    },
    view: fn(_ctx, model) {
      html.div([
        html.button([html.text("-")]) |> html.on_click(Decrement),
        html.span([html.text(int.to_string(model))]),
        html.button([html.text("+")]) |> html.on_click(Increment),
      ])
    },
  )
}

pub fn main() -> Nil {
  let _ = browser_host.mount_by_id(counter(), Nil, "app")
  Nil
}
```

### 2. Headless `parts` (`Disclosure`)

Headless components own state, ARIA semantics, scoped IDs, and event handlers without dictating markup. Callers attach opaque `Part` tokens with `html.with_part`:

```gleam
import lui/component.{type HeadlessComponent, type Part}
import lui/html
import lui/step
import lui/view.{type Node, Attribute, StaticHandler}

pub type DisclosureMsg {
  Toggle
}

pub type DisclosureParts {
  DisclosureParts(open: Bool, trigger: Part, panel: Part)
}

pub fn disclosure() -> HeadlessComponent(
  Bool,
  Bool,
  DisclosureMsg,
  Nil,
  DisclosureParts,
) {
  let click_toggle =
    StaticHandler(
      event: "click",
      options: view.default_event_options(),
      message: Toggle,
    )

  component.new_headless(
    name: "Disclosure",
    init: fn(initial_open) { step.stay(initial_open) },
    update: fn(open, msg, _props) {
      case msg {
        Toggle -> step.set(!open)
      }
    },
    parts: fn(p, open, _props) {
      let panel_id = component.part_id(p, "panel")
      let trigger =
        component.enhance(
          p,
          [
            Attribute("aria-expanded", case open {
              True -> "true"
              False -> "false"
            }),
            Attribute("aria-controls", panel_id),
          ],
          [click_toggle],
        )
      let panel_attrs = case open {
        True -> [Attribute("id", panel_id)]
        False -> [Attribute("id", panel_id), Attribute("hidden", "")]
      }
      DisclosureParts(
        open: open,
        trigger: trigger,
        panel: component.enhance(p, panel_attrs, []),
      )
    },
  )
}

pub fn faq_item(
  disc: HeadlessComponent(Bool, Bool, DisclosureMsg, Nil, DisclosureParts),
  id: String,
  question: String,
  answer: String,
) -> Node(parent_msg) {
  component.headless_plain(disc, id, False, fn(parts) {
    html.section([
      html.button([html.text(question)]) |> html.with_part(parts.trigger),
      html.div([html.text(answer)]) |> html.with_part(parts.panel),
    ])
  })
}
```

Use `component.headless` when handling emitted child events, `component.enhance_full` to attach classes/styles/mounts, and `component.compose_parts` to merge multiple parts onto one element.

### 3. Scoped Shared State (`shares` / `reads` / `step.send`)

Ancestors expose derived state via a typed `SharedKey(value, owner_msg)`. Only descendants subscribed with `with_read` / `with_read_on_change` re-render when the shared value changes (unrelated fields on the owner do not trigger reader updates), and any descendant can send typed messages back up to the nearest owner via `step.send`:

```gleam
import lui/component
import lui/html
import lui/step
import lui/view

pub type ThemeMsg {
  SetTheme(String)
}

pub type ToggleTheme {
  SwitchDark
}

pub fn theme_key() -> step.SharedKey(String, ThemeMsg) {
  step.shared_key("app:theme")
}

pub fn theme_badge(key: step.SharedKey(String, ThemeMsg)) {
  component.new(
    name: "ThemeBadge",
    init: fn(_) { step.stay(Nil) },
    update: fn(model, msg, _props) {
      case msg {
        SwitchDark -> step.stay(model) |> step.send(key, SetTheme("dark"))
      }
    },
    view: fn(ctx, _model, _props) {
      let current = view.read_or(ctx, key, "light")
      html.div([
        html.span([html.text("Theme: " <> current)]),
        html.button([html.text("Dark mode")]) |> html.on_click(SwitchDark),
      ])
    },
  )
  |> component.with_read(key)
}

pub fn theme_provider(key: step.SharedKey(String, ThemeMsg)) {
  let badge = theme_badge(key)
  component.new(
    name: "ThemeProvider",
    init: fn(initial: String) { step.stay(initial) },
    update: fn(_model, msg, _props) {
      case msg {
        SetTheme(next) -> step.set(next)
      }
    },
    view: fn(_ctx, _model, _props) {
      html.main([component.child_plain(badge, "badge", Nil)])
    },
  )
  |> component.with_shares(key, fn(model, _props) { model }, fn(msg) { msg })
}
```

Use `component.with_shares_readonly` for read-only context, `component.with_read_optional` when no ancestor is guaranteed, and `component.with_context_update` + `component.update_read` to read shared state inside `update`.

### 4. SSR + In-Place Hydration

`lui/html/server` renders clean HTML without comment markers plus a `<script>`-safe JSON state payload and folded `<head>` tags. Attach `component.with_state_codec` on any component whose model should survive SSR → client hydration (components without a codec re-run `init(props)` while still adopting existing DOM nodes in place):

```gleam
import gleam/int
import lui/component
import lui/html
import lui/html/hydrate
import lui/html/server
import lui/internal/ffi
import lui/step

pub type Msg {
  Inc
}

pub fn counter_ssr() {
  component.new(
    name: "Counter",
    init: fn(initial: Int) { step.stay(initial) },
    update: fn(count, msg, _props) {
      case msg {
        Inc -> step.set(count + 1)
      }
    },
    view: fn(_ctx, count, _props) {
      html.button([html.text(int.to_string(count))]) |> html.on_click(Inc)
    },
  )
  |> component.with_state_codec(
    fn(count) { Ok(ffi.unsafe_coerce(count)) },
    fn(raw) { Ok(ffi.unsafe_coerce(raw)) },
  )
}

// Server:
pub fn render_page(initial: Int) -> #(String, String, String, String, String) {
  let ssr = server.render_to_html(counter_ssr(), initial)
  let #(head_html, html_attrs, body_attrs) = server.render_head_tags(ssr.head)
  #(ssr.html, ssr.state_json, head_html, html_attrs, body_attrs)
}

// Client (adopts existing DOM nodes in-place inside #app):
pub fn boot_client(state_json: String) {
  hydrate.hydrate_by_id(counter_ssr(), 0, "app", state_json)
}
```

### 5. Testing Pyramid (`Story`, `Scene`, `Play`)

`lui` ships a three-tier DOM-free testing stack under `lui/testing/*`:

```gleam
import gleeunit/should
import lui/testing/play
import lui/testing/scene
import lui/testing/story

// 1. Story: pure state machine + BFS state-space invariant explorer
pub fn counter_story_test() {
  let s =
    story.start(counter(), Nil)
    |> story.send_all([Increment, Increment, Decrement])
  story.model(s) |> should.equal(1)

  // Explore reachable states up to depth 5, asserting count stays bounded
  let assert Ok(_visited) =
    story.explore(
      counter(),
      Nil,
      fn(m) {
        case m < 3 {
          True -> [Increment]
          False -> []
        }
      },
      fn(m) { m >= 0 && m <= 3 },
      5,
      32,
    )
}

// 2. Scene: pure single-component view rendering & event bubbling
pub fn counter_scene_test() {
  let sc = scene.render(counter(), Nil)
  let assert Ok(sc) = scene.click_by_text(sc, "+")
  scene.model(sc) |> should.equal(1)
  scene.text(sc) |> should.equal("-1+")
}

// 3. Play + TestHost: full multi-component tree, shared state, head & logs
pub fn counter_play_test() {
  let p = play.mount(counter(), Nil)
  let assert Ok(True) = play.click_by_text(p, "+")
  play.model(p) |> should.equal(1)
  play.dispose(p)
}
```

---

## Running Tests & Benchmarks

### Formatting, Strict Build, and Tests

```sh
gleam format --check src test
gleam build --warnings-as-errors
gleam test
```

The test suite runs **77 tests** under `gleeunit` (Node.js JS runtime) across four modules:
- `test/lui_test.gleam` — SSR + hydration over a Node DOM shim (normal, headless, shares/features, slots, lazy deferred adoption, keep-alive, head, error boundaries, router stack)
- `test/headless_ssr_test.gleam` — headless `parts` isolation/composition, `shares`/`reads`/`step.send`, SSR escaping, `TestHost` hydration, `Story`/`Scene`/`Play`
- `test/kernel_runtime_test.gleam` — keyed LIS diffing, `lazy`/`lazy2`, props equality, `on_emit`, slots, `KeepAlive`, `head`, error boundaries, `Command`/`Subscription`/`Mount` engines
- `test/subsystems_test.gleam` — `query`, `feature`, `route`, `router`, `validation`, `virtualizer`

### Benchmarks

The three benchmark suites live under `benchmark/` and resolve shared JS tooling (`esbuild`, `playwright`, `vite`, `happy-dom`, `react`, `react-dom`) and `@effect/ui` baselines from a sibling `../ui` checkout (`/home/hewel/Codes/ui` by default).

```sh
# 1. Keyed rows benchmark (timing + V8 heap memory + SSR/hydration vs @effect/ui & React 19)
#    Runs `gleam build --target javascript` automatically unless --skip-build is passed.
node benchmark/compare_rows.mjs --rounds 5 --out benchmark/results/final_rows.json

# 2. Headless rows benchmark (8 architectural variants, 1,000 rows vs @effect/ui)
#    Requires `gleam build` first.
gleam build
node benchmark/compare_headless.mjs 1000 5 --out benchmark/results/final_headless.json

# 3. Production bundle-size benchmark (Vite 8 / Rolldown + happy-dom verification vs @effect/ui)
#    Requires `gleam build` here and `pnpm build` in ../ui.
gleam build
node benchmark/compare_bundle_size.mjs --out benchmark/results/final_bundle_size.json --ui-repo ../ui
```

Pass `--chromium <path>` (or `CHROMIUM=<path>`) to override the Chromium binary path for the Playwright suites.

---

## Benchmark Results & Analysis

All results below are taken directly from the audited JSON artifacts in `benchmark/results/`:
- `benchmark/results/final_rows.json`
- `benchmark/results/final_headless.json`
- `benchmark/results/final_bundle_size.json`

**Measured environment**: Linux x64, Chromium `151.0.7922.34`, Node `v26.13.0`, Gleam `1.19.2`, Effect `4.1.6`, React / ReactDOM `19.3.1`, Vite `8.3.8` (`target: "es2023"`). All timing/memory numbers are **5-round medians** in rotating variant order; every Playwright operation enforces `hops === 0` (commit on the first microtask, excluding browser layout/paint) plus DOM correctness assertions, and every bundle-size build executes DOM assertions in `happy-dom`.

### 1. `rows` Benchmark (vs `@effect/ui` & React 19)

**Bundle sizes** (`esbuild` production IIFE, `minify: true`, `conditions: ["production"]`):

| Framework | Raw Bytes | Gzip Bytes | Relative to `@effect/ui` (gzip) |
| --- | ---: | ---: | ---: |
| **`lui`** | `153,395 B` | **`43,523 B`** | **0.24× (-75.7%)** |
| React 19 (`19.3.1`) | `227,820 B` | `70,977 B` | 0.40× (-60.4%) |
| `@effect/ui` | `526,490 B` | `179,433 B` | 1.00× |

#### Timing (ms median across 5 rounds; lower is better)

| Variant | create1k | replace1k | update10th | select | swap | remove | create10k | append1k | clear1k | Geomean (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 6.0 | 8.3 | 2.0 | 2.4 | 2.3 | 2.4 | 65.5 | 7.4 | 2.0 | 4.77 |
| `@effect/ui` `lazy` | 6.3 | 8.7 | 0.8 | 0.6 | 0.6 | 0.6 | 68.1 | 6.5 | 1.9 | 2.71 |
| `@effect/ui` `component` | 6.9 | 8.2 | 0.6 | 0.4 | 0.5 | 0.4 | 64.2 | 6.4 | 2.0 | 2.36 |
| `@effect/ui` `titled` | 7.1 | 8.6 | 0.6 | 0.4 | 0.5 | 0.4 | 65.9 | 5.8 | 2.1 | 2.37 |
| **`lui-plain`** | 6.4 | 7.9 | 2.6 | 2.3 | 2.3 | 2.6 | 81.2 | 8.1 | 2.0 | 5.11 |
| **`lui-lazy`** | 6.3 | 8.5 | 0.7 | 0.3 | 0.3 | 0.3 | **61.5** | 6.0 | **0.5** | **1.79** |
| **`lui-component`** | 7.0 | 9.1 | 1.0 | 0.5 | 0.5 | 0.5 | 71.7 | 6.8 | 2.1 | 2.72 |
| **`lui-titled`** | 6.9 | 8.9 | 1.0 | 0.5 | 0.5 | 0.5 | 71.1 | 6.9 | 2.2 | 2.72 |
| React 19 `react-plain` | 7.2 | 12.0 | 2.5 | 2.6 | 7.3 | 2.6 | 143.9 | 9.1 | 1.8 | 6.64 |
| React 19 `react-component` | 7.3 | 12.7 | 3.1 | 3.0 | 7.8 | 3.0 | 150.8 | 9.2 | 1.8 | 7.17 |
| React 19 `react-memo` | 7.5 | 13.3 | 1.0 | 0.5 | 4.2 | 0.6 | 150.1 | 7.7 | 3.5 | 4.31 |

#### V8 Heap Memory (MiB median after 3× GC; lower is better)

| Variant | `ready` | `1k` | `replace` (5×1k) | `cycle` (5×1k + clear) | `10k` | Component Overhead @ 10k |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 2.57 | 4.31 | 4.42 | 2.81 | 18.74 | — |
| `@effect/ui` `lazy` | 2.57 | 4.38 | 4.53 | 2.83 | 19.56 | — |
| `@effect/ui` `component` | 2.57 | 4.61 | 4.70 | 2.88 | 21.05 | `242 B/row` |
| `@effect/ui` `titled` | 2.60 | 4.64 | 4.77 | 2.98 | 21.14 | — |
| **`lui-plain`** | **1.49** | **3.03** | **3.20** | **1.89** | **14.84** | — |
| **`lui-lazy`** | **1.49** | **3.08** | **3.24** | **1.88** | **15.29** | — |
| **`lui-component`** | **1.49** | **3.15** | **3.34** | **1.98** | **15.45** | **`64 B/row`** |
| **`lui-titled`** | **1.50** | **3.16** | **3.36** | **2.01** | **15.48** | — |
| React 19 `react-plain` | 1.61 | 3.67 | 4.75 | 2.96 | 19.38 | — |
| React 19 `react-component` | 1.61 | 3.81 | 4.38 | 2.45 | 20.73 | `141 B/row` |
| React 19 `react-memo` | 1.61 | 3.81 | 4.39 | 2.45 | 20.74 | `142 B/row` |

#### SSR & Hydration (1,000 rows, ms median; lower is better)

| Variant | `render` (warm) | `firstHydrate` (cold page) | `hydrate` (warm) |
| --- | ---: | ---: | ---: |
| `@effect/ui` `plain` | 4.0 | **16.6** | **6.3** |
| `@effect/ui` `lazy` | 4.2 | **17.5** | **6.5** |
| `@effect/ui` `component` | 5.4 | 23.7 | 10.6 |
| `@effect/ui` `titled` | 5.4 | 26.0 | 10.7 |
| **`lui-plain`** | **3.8** | 20.4 | 6.4 |
| **`lui-lazy`** | **3.6** | 18.0 | 6.8 |
| **`lui-component`** | **4.3** | **21.1** | **7.9** |
| **`lui-titled`** | **4.2** | **20.7** | **8.0** |

### 2. `headless-rows` Benchmark (1,000 Rows, 8 Variants vs `@effect/ui`)

**Bundle sizes** (`esbuild` IIFE): `lui` **`158,228 B`** raw / **`44,825 B`** gzip vs `@effect/ui` `539,280 B` raw / `183,406 B` gzip (**-75.6% gzip**).

All 16 variants passed with `maxMountHops = 0` and `maxUpdateHops = 0`. Values are 5-round medians (21 measured repeats per round) in **ms** (`lui` vs `@effect/ui`):

| Variant | `mount` (lui / eui) | `hydrate` (lui / eui) | `toggle` (lui / eui) | `reverse` (lui / eui) | `click` (lui / eui) | `touch` (lui / eui) | `open` (lui / eui) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `plain` | **4.1** / 5.8 | **4.4** / 4.7 | **0.9** / 1.6 | **1.7** / 1.8 | **0.8** / 1.2 | — | — |
| `normal` | **6.3** / 7.2 | **6.0** / 8.4 | 0.2 / 0.2 | 0.9 / **0.7** | 0.0 / 0.0 | — | — |
| `headless` | **6.0** / 8.9 | **6.7** / 9.2 | **1.0** / 3.3 | **1.8** / 3.5 | 0.0 / 0.0 | — | — |
| `wrapped` | **8.9** / 9.3 | **7.3** / 17.4 | 0.2 / 0.2 | 0.9 / **0.7** | 0.0 / 0.0 | — | — |
| `owner-headless` | **7.4** / 9.9 | **6.7** / 9.4 | **1.0** / 3.7 | **1.8** / 3.4 | 0.0 / 0.0 | **0.9** / 2.8 | **0.9** / 2.8 |
| `owner-wrapped` | **9.3** / 9.4 | **7.8** / 16.3 | 0.2 / 0.2 | 0.9 / **0.8** | 0.0 / 0.0 | 0.1 / 0.1 | 0.1 / 0.1 |
| `owner-boundary` | **8.0** / 9.7 | **6.1** / 9.5 | **1.0** / 4.1 | **1.8** / 3.6 | 0.0 / 0.0 | 0.0 / 0.0 | 0.0 / 0.0 |
| `owner-readers` | **9.0** / 14.0 | **8.5** / 17.3 | **0.1** / 0.2 | 0.9 / **0.7** | 0.0 / 0.0 | 0.1 / 0.1 | **1.9** / 4.2 |

> **`0.0` ms entries**: On `click` (all non-`plain` variants) and `owner-boundary`'s `touch`/`open`, single-row O(1) or boundary-skipped updates complete faster than Chromium's `0.1 ms` `performance.now()` timer resolution for both frameworks; the JSON artifact records `null` for `0 / 0` speedup ratios rather than `NaN`.

### 3. `bundle-size` Benchmark (Vite 8 / Rolldown, Gzip Level 9)

All 6 built bundles (3 `lui` + 3 `@effect/ui`) passed `happy-dom` DOM execution verification (`verified: true`). `@effect/ui`'s Effect-only baseline is **`26,780 B`** gzip (`effect@4.1.6`).

| App | `lui` Raw | `lui` Gzip | `@effect/ui` Raw | `@effect/ui` Gzip | `@effect/ui` Added Gzip (over Effect) | Chunks (lui / eui) | Total Gzip Delta |
| --- | ---: | ---: | ---: | ---: | ---: | :---: | ---: |
| `counter` | `98,949 B` | **`27,674 B`** | `180,751 B` | `61,782 B` | `35,002 B` | 1 / 1 | **-55.2%** (`0.448×`) |
| `features` | `110,548 B` | **`31,284 B`** | `190,168 B` | `65,196 B` | `38,416 B` | 1 / 1 | **-52.0%** (`0.480×`) |
| `routing` | `163,080 B` | **`45,701 B`** | `363,560 B` | `124,759 B` | `97,979 B` | 1 / 2 | **-63.4%** (`0.366×`) |

### Honest Analysis of Tradeoffs & Methodological Caveats

#### Where `lui` excels
- **Memory footprint & per-component overhead**: At 10k rows, `lui-component` uses **15.45 MiB** vs **21.05 MiB** for `@effect/ui` `component` (-26.6%) and **20.73 MiB** for React 19 (-25.5%). Its incremental per-row component cost is **`64 B/row`** vs **`242 B/row`** in `@effect/ui` (3.8× lower) and **`141–142 B/row`** in React 19, driven by `LuiInstance`'s flat bitflagged object with lazily allocated subsystem storage.
- **Bundle size**: Standalone `lui` bundles are **52–63% smaller** gzipped than `@effect/ui` (and **39% smaller** than React 19 in `rows`) because `lui` does not pull in the Effect v4 runtime (`26.8 KB` gzip baseline) or runtime `Schema` derivation, and tree-shakes unused engines. Even `lui`'s entire `counter` app (`27.7 KB` gzip) is smaller than `@effect/ui`'s *incremental* gzip over Effect (`35.0 KB`).
- **Memoized `lazy` throughput & component SSR/hydration**: `lui-lazy` posts the lowest 9-op geomean in `rows` (**1.79 ms** vs `2.71 ms` `@effect/ui` `lazy` and `4.31 ms` `react-memo`), and `lui-component` / `lui-titled` beat `@effect/ui` on warm SSR render (`4.2–4.3 ms` vs `5.4 ms`), cold `firstHydrate` (`20.7–21.1 ms` vs `23.7–26.0 ms`), and warm `hydrate` (`7.9–8.0 ms` vs `10.6–10.7 ms`).

#### Where `@effect/ui` (or React) leads
- **Unmemoized and per-row component steady-state updates (`rows`)**: `@effect/ui`'s `component` (**2.36 ms** geomean) and `titled` (**2.37 ms**) are ~1.15× faster than `lui-component` / `lui-titled` (**2.72 ms**), and `@effect/ui` `plain` (**4.77 ms**, `create10k` `65.5 ms`) beats `lui-plain` (**5.11 ms**, `create10k` `81.2 ms`). Gleam's persistent linked `List` allocation and immutable record wrappers add constant-factor overhead on bulk unmemoized traversals and component prop checks.
- **Keyed reorder (`reverse`) on wrapped rows**: On `normal`, `wrapped`, `owner-wrapped`, and `owner-readers` in `headless-rows`, `@effect/ui` reverses 1,000 keyed component rows in `0.7–0.8 ms` vs `0.9 ms` in `lui`.
- **Cold `firstHydrate` on `plain`/`lazy` & React `clear1k`**: `@effect/ui` `plain` (`16.6 ms`) and `lazy` (`17.5 ms`) beat `lui-plain` (`20.4 ms`) and `lui-lazy` (`18.0 ms`) on cold first hydration (partly due to where `JSON.parse` is timed; see below), and React 19 `clear1k` (`1.8 ms`) edges out `lui-component` (`2.1 ms`).

#### Important benchmark caveats & asymmetries
To read the tables fairly, keep four harness details in mind:
1. **`headless-rows` production condition asymmetry**: `compare_rows.mjs` passes `conditions: ["production"]` to `esbuild`, but `compare_headless.mjs` (mirroring upstream `packages/ui/benchmark/headless-rows/run.mjs`) omits it. Because `@effect/ui`'s `package.json` gates `#dev` structural assertions and `#hot` hooks on the `"production"` export condition rather than `NODE_ENV`, `@effect/ui`'s `headless-rows` numbers include dev checks that inflate both its bundle (`183.4 KB` vs `179.4 KB` gzip) and its `headless` / `owner-*` timings.
2. **SSR state codec asymmetries**:
   - In `headless-rows`, none of `lui`'s 8 variants attach `with_state_codec` (emitting `states: {}` and re-running `init` during hydration), whereas `@effect/ui` attaches `Schema` codecs on `App`, `NormalRow`, `Disclosure`, and `Provider` (serializing/deserializing all 1,000 rows + 1,000 child booleans). That substantially favors `lui`'s `hydrate` column in `headless-rows` (e.g., `7.3 ms` vs `17.4 ms` on `wrapped`).
   - In `rows`, both frameworks serialize all 1,000 rows losslessly, but `lui` uses a hand-written flat tuple-array codec while `@effect/ui` uses `Schema.Array(Row)`. Conversely, `lui` executes `JSON.parse` *inside* the timed `hydrateTable` window, whereas `@effect/ui` parses JSON *before* `performance.now()`.
3. **`bundle-size` `routing` asymmetry**: `@effect/ui`'s `routing` app imports `@effect/ui-kit`'s `NavigationLinks` and code-splits `PeoplePage` via dynamic `import()` (`2` chunks), whereas `lui`'s `routing_app` renders plain HTML nav links and loads `people_page` inline inside `component.lazy_load` (`1` chunk).
4. **Runtime & ergonomic tradeoffs of `lui`**:
   - **JS-only & internal type erasure**: `gleam.toml` targets JavaScript only, and heterogeneous component trees/shared state/codecs cross an internal `Erased` (`unsafe_coerce`) boundary guarded by public Gleam wrapper types.
   - **Explicit `StateCodec`**: SSR state persistence is opt-in per component (`with_state_codec`) rather than derived automatically via runtime schemas.
   - **Reference-equality `view.lazy`**: `html.lazy` / `lazy2` / `lazy3` compare arguments with JS `Object.is`, so freshly allocated Gleam records will miss memoization unless reference identity is preserved (whereas child component `props_equal` defaults to structural `fast_equal`).
   - **Declarative events only**: `EventPayload` extracts plain structured fields and does not expose raw DOM `Event` objects or `stopPropagation` / `capture` / `passive` flags.
   - **Benchmarks in `src/lui/bench/`**: At `0.1.0`, the benchmark/demo apps still live under `src/lui/bench/` inside the main package source tree.
