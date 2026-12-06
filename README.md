# lui

An idiomatic **Gleam** (JavaScript target) UI framework ported from [`@effect/ui`](../ui).

`lui` brings `@effect/ui`'s component architecture — typed state machines, fine-grained prop-equality skip boundaries, composable headless `parts`, scoped shared state (`shares`/`reads`), zero-marker SSR with in-place DOM hydration, and a three-tier DOM-free testing pyramid — into standalone Gleam with **only `gleam_stdlib`** as a runtime dependency.

> **Status (`0.1.0`)**: Targets Gleam `>= 1.14.0` on **`target = "javascript"`** only (no Erlang/BEAM target). Ports the core `@effect/ui` runtime and HTML host; companion packages (`@effect/ui-kit`, `@effect/ui-devtools`, `@effect/ui-opentui`, `@effect/ui-native`) are out of scope.

---

## Architecture

`lui` splits cleanly into pure Gleam algorithms (`src/lui/**`) and two thin JavaScript FFI modules (`src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`):

- **Pure Gleam core**: VDOM AST (`lui/view`), HTML/SVG DSL (`lui/html`), component definitions (`lui/component`), state transitions (`lui/step`), two-ended keyed reconciler with Longest Increasing Subsequence (LIS) moves (`lui/internal/kernel`), microtask-batched scheduler (`lui/internal/runtime`), shared HTML/SVG attribute & URL validator (`lui/internal/attribute`), SSR renderer (`lui/html/server`), in-place hydrator (`lui/html/hydrate`), identity-plus-structural equality (`ffi.fast_equal`: `Object.is` fast path with Gleam native `==`), and host-agnostic subsystems (`lui/route`, `lui/router`, `lui/query`, `lui/feature`, `lui/head`, `lui/validation`, `lui/virtualizer`).
- **Thin JS FFI (Gleam v1.13+ official interop)**: Mutable containers (`Ref`, `Vec`, `Int32Vec`, `MutMap`, `MutSet`), SMI-bitflagged `LuiInstance` layout, `queueMicrotask` / `try-catch` / `try-finally` wrappers, validated SSR/query JSON wire codecs, container-level capture-phase event delegation, IME-safe controlled input reconciliation, native versioned `window.history` stamps, and `<dialog>` / `[popover]` commit ordering — interacting with Gleam values exclusively through Gleam v1.13+ documented functional interop APIs (`List$*`, `Result$*`, `Option$*`, `TypeName$*`).
- **Tree-shakeable optional engines & DOM-free SSR entry**: Commands, subscriptions, element mounts, shared state, keep-alive, and `document.head` patching register lazily via module hooks so unused subsystems are dropped by production bundlers, and the multi-entry Rolldown build isolates `dist/server.js` completely from `lui_dom_ffi.mjs`.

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
- Node.js (verified with `v26.13.0`) and `pnpm` (for Rolldown library bundling via `pnpm run build`, tests, and benchmarks)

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
    fn(raw) { ffi.decode_json_int(raw) },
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

## Building with Rolldown (`pnpm run build`)

`lui` ships a workspace build configured in [`rolldown.config.mjs`](rolldown.config.mjs) and [`package.json`](package.json) (using Rolldown `1.4.0` locked in `pnpm-lock.yaml`):

```sh
# Compile Gleam with --warnings-as-errors, then bundle all ESM targets into dist/
pnpm run build

# Or run the two stages individually (build:bundle assumes build/dev/javascript/lui exists):
pnpm run build:gleam
pnpm run build:bundle
```

`rolldown.config.mjs` produces two ESM build outputs under `dist/` (which is git-ignored):

1. **Multi-entry split ESM build** (`platform: "browser"`, `treeshake: true`, shared chunks in `dist/chunks/`):
   - `dist/lui.js` — root convenience facade (re-exports core, HTML, SSR, and hydration)
   - `dist/html.js` — HTML/SVG builders and view helpers
   - `dist/server.js` — **DOM-free SSR entry**; its entire transitive chunk closure (`server.js` + `component`, `feature`, `kernel` chunks) contains zero `lui_dom_ffi.mjs` or browser DOM references. SSR-only consumers must import `server`, not the root `lui` facade.
   - `dist/hydrate.js` — browser hydration entry (pulls in `lui_dom_ffi.mjs` via the shared hydration chunk)
   - `dist/testing.js` — DOM-free testing barrel (`play`, `scene`, `story`, `test_host`) emitted via the virtual `virtual:lui/testing` plugin
2. **Standalone minified single-file ESM build**:
   - `dist/lui.min.js` — unsplit minified bundle of the root `lui` facade (`codeSplitting: false`, `minify: true`). Treat this as an alternative standalone build rather than mixing it with split entries in the same JS runtime (separate bundles duplicate Gleam custom-type constructors and module-global registries).

> **Packaging note**: `package.json` is currently a private workspace build (`"private": true`, no npm `exports` map yet).

---

## Official Gleam Conventions & Externals Alignment

`lui` is audited directly against Gleam's official documentation distilled in [`docs/gleam-reference.md`](docs/gleam-reference.md), tracked in [`docs/optimization-audit.md`](docs/optimization-audit.md), and independently signed off (`PASS`) by GPT Astra at `b549f24`:

- **Gleam v1.13+ official JS interop (`docs/gleam-reference.md` Part 2 §7.4)**: Hand-authored JavaScript in `src/lui_ffi.mjs` and `src/lui_dom_ffi.mjs` — as well as the JS benchmark adapters (`benchmark/rows/entry.mjs`, `benchmark/headless-rows/entry.mjs`) — uses exclusively documented functional interop APIs (`List$*`, `Result$*`, `Option$*`, `TypeName$*`) and documented primitive/tuple mappings, with zero pre-v1.13 internal class layouts, no `CustomType` field mutation, no counterfeit JS context/event classes, no unconstrained `Erased` object-key reflection, and explicit presence tracking (`ABSENT` / flags / `Map.has`) so `Some(Nil)` is never confused with `None`.
- **Library safety & conventions (`docs/gleam-reference.md` Part 1)**:
  - **0 `panic`**, **0 `let assert`**, **0 `Dynamic` FFI types**, **0 unqualified function/constant imports**, and **0 unannotated module functions** across production library modules (`src/lui/` excluding `src/lui/bench/`).
  - Fallible routing and wire-decoding operations return typed `Result`s (`route.try_print_url` / `try_print_path`, `router.push` / `replace` / `go` / `link_href` / `browser` / `make`, validated v2 `query.hydrate` snapshots, and runtime-type-checked `query.string_codec` / `int_codec` / `float_codec` / `bool_codec`).
  - `lui/virtualizer` remains 100% pure Gleam with zero JS FFI imports, including immutable `PreparedLayout` caching for $O(\log N)$ per-scroll planning.
- **Documented exceptions & tracked post-`0.1.0` hygiene items** (distinct from full Part 1 conformance; tracked in [`docs/optimization-audit.md`](docs/optimization-audit.md#L524-L527)):
  - Benchmark/demo apps still live under `src/lui/bench/*.gleam` (where the remaining 3 `panic` calls live) rather than `dev/lui/bench/`, and `src/lui/internal/ffi.gleam` still exports `throw_error` for tests/benchmarks.
  - Rolldown bundle configuration lives in `rolldown.config.mjs` (outside `gleam.toml`).
  - Sealing publicly reachable `Erased` representations (`view.Node`, `StateCodec` / `QueryCodec` → JSON string or typed JSON AST), splitting typed in-process `SharedKey`/`FeatureKey` tokens from serializable path names, renaming `as_dom_node`/`as_test_node` to `to_*`, and retiring legacy lossy `route.print_url`/`print_path`.

---

## Running Tests & Benchmarks

### Formatting, Strict Build, and Tests

```sh
gleam format --check src test
gleam build --warnings-as-errors
gleam test
pnpm run build
```

The test suite runs **117 tests** under `gleeunit` (Node.js JS runtime) across five modules:
- `test/lui_test.gleam` — SSR + hydration over a Node DOM shim (normal, headless, shares/features, slots, lazy deferred adoption, keep-alive, head, error boundaries, router stack)
- `test/headless_ssr_test.gleam` — headless `parts` isolation/composition, `shares`/`reads`/`step.send`, SSR escaping, `TestHost` hydration, `Story`/`Scene`/`Play`
- `test/kernel_runtime_test.gleam` — keyed LIS diffing, `lazy`/`lazy2`, props equality, `on_emit`, slots, `KeepAlive`, `head`, error boundaries, `Command`/`Subscription`/`Mount` engines
- `test/subsystems_test.gleam` — `query`, `feature`, `route`, `router`, `validation`, `virtualizer`
- `test/review_regressions_test.gleam` — P1/P2 correctness, v3 fast-path, and final Astra audit regressions (attribute/URL/head validation & reflected URL property clearing/replacement, feature swaps, cold `render_stack` keep-alive, structural fragment `KeepAlive` teardown, hydration stale-attr/custom-element root & foreign-comment preservation/dirty-input/`<select>`/`<foreignObject>`/SVG adoption, monotonic query redaction & throwing-callback containment, native browser history lineage, blocked-pop reentrant traversal & throwing-blocker/subscriber containment, `LuiExtra` exact `Option(Nil)` semantics, `PreparedLayout`, nested `KeepAlive` & root-isolated events)

### Benchmarks

The three benchmark suites live under `benchmark/` and resolve shared JS tooling (`esbuild`, `playwright`, `vite`, `happy-dom`, `react`, `react-dom`) and `@effect/ui` baselines from a sibling `../ui` checkout (`/home/hewel/Codes/ui` by default; override with `EFFECT_UI_ROOT` / `UI_REPO`, or `--ui-repo` on `compare_rows.mjs` / `compare_bundle_size.mjs`).

```sh
# Build Gleam + Rolldown dist/ outputs first (headless and bundle-size drivers do not rebuild inputs)
pnpm run build

# 1. Keyed rows benchmark (timing + V8 heap memory + SSR/hydration vs @effect/ui & React 19)
#    Runs `gleam build --target javascript` automatically unless --skip-build is passed.
pnpm run bench:rows

# 2. Headless rows benchmark (8 architectural variants, 1,000 rows vs @effect/ui, aligned production conditions)
pnpm run bench:headless

# 3. Production bundle-size benchmark (Vite 8 / direct Rolldown + dist/ inspection + happy-dom verification)
#    Requires `pnpm run build` here and `pnpm build` in ../ui.
pnpm run bench:bundle
```

The `pnpm run bench:*` scripts write to fresh git-ignored paths under `benchmark/out/` (`rows.json`, `headless.json`, `bundle_size.json`) so local reproduction never overwrites the committed `final_*.json`, `v2_*.json`, or `v3_*.json` benchmark artifacts. To override the Chromium binary path, pass `CHROMIUM=<path>` (supported by both Playwright suites; `--chromium <path>` is also accepted by `compare_rows.mjs`).

---

## Benchmark Results & Analysis (v3 Fair Production Run)

All current numbers below are taken directly from the **v3** audited JSON artifacts in `benchmark/results/`, shown alongside the historical **v1** and **v2** baselines:
- **v3 artifacts (current)**:
  - `benchmark/results/v3_rows.json` and `benchmark/results/v3_headless.json` — recorded at `lui@28a30d7` vs `@effect/ui@9a74c82`.
  - `benchmark/results/v3_bundle_size.json` — recorded at `lui@b549f24` vs `@effect/ui@9a74c82` (`b549f24` adds post-commit `router.listen` subscriber isolation and a `try/catch` guard inside `formatError`; `lui/router` is not imported by `rows` or `headless-rows`).
- **Historical v2 artifacts**: `benchmark/results/v2_rows.json`, `benchmark/results/v2_headless.json`, `benchmark/results/v2_bundle_size.json` (`lui@e86456a`, immediately after Gleam v1.13+ interop migration and P1 correctness hardening, before v3 hot-path optimizations).
- **Historical v1 artifacts**: `benchmark/results/final_rows.json`, `benchmark/results/final_headless.json`, `benchmark/results/final_bundle_size.json` (prior to Gleam v1.13+ interop migration, P1 correctness/validation hardening, and `headless-rows` production-condition alignment).

**Measured environment**: Linux x64, Chromium `151.0.7922.34`, Node `v26.13.0`, Gleam `1.19.2`, Effect `4.1.6`, React / ReactDOM `19.3.1`, Vite `8.3.8`, Rolldown `1.4.0`, `target: "es2023"`, `conditions: ["production"]`, `NODE_ENV="production"`, gzip level 9 (`v3_headless.json` uses gzip level 9 in its driver but omits `gzipLevel` from its JSON metadata). All Playwright timing/memory numbers are **5-round medians** in rotating variant order measuring DOM-observable completion (excluding browser layout/paint; 5 rounds do not establish statistical significance for narrow margins).

### 1. `rows` Benchmark (vs `@effect/ui` & React 19)

**Harness bundle sizes** (`esbuild` production IIFE, `minify: true`, `conditions: ["production"]`, gzip level 9):

| Framework | v1 Raw / Gzip | v2 Raw / Gzip | v3 Raw / Gzip | v2 → v3 Raw Delta | Relative to `@effect/ui` (v3 gzip) |
| --- | ---: | ---: | ---: | ---: | ---: |
| **`lui`** | `153,395 B` / `43,523 B` | `174,633 B` / `49,467 B` | `187,345 B` / **`53,580 B`** | `+12,712 B` (`+7.3%`) | **0.299× (-70.1%)** |
| React 19 (`19.3.1`) | `227,820 B` / `70,977 B` | `227,820 B` / `70,834 B` | `227,820 B` / `70,834 B` | `0 B` | 0.395× (-60.5%) |
| `@effect/ui` | `526,490 B` / `179,433 B` | `526,490 B` / `179,239 B` | `526,490 B` / `179,239 B` | `0 B` | 1.000× |

*(v2 switched `compare_rows.mjs` from default zlib compression to explicit gzip level 9, explaining the minor v1 → v2 gzip change on identical raw React/`@effect/ui` bundles; raw bytes are the cleanest cross-run size comparison.)*

#### Timing (v3 ms median across 5 rounds, with v1 → v2 → v3 geomean trajectory; lower is better)

| Variant | create1k | replace1k | update10th | select | swap | remove | create10k | append1k | clear1k | v3 Geomean | v1 → v2 → v3 Geomean |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | **6.2** | **8.1** | 2.4 | 2.3 | 2.3 | 2.4 | 65.3 | 7.8 | 1.8 | 4.82 | 4.77 → 4.75 → 4.82 |
| `@effect/ui` `lazy` | **6.2** | 8.4 | 0.9 | 0.6 | 0.6 | 0.6 | 67.8 | 6.0 | **0.4** | 2.28 | 2.71 → 2.70 → 2.28 |
| `@effect/ui` `component` | 6.5 | 9.0 | **0.7** | 0.4 | 0.4 | 0.4 | 64.8 | 6.0 | 2.2 | 2.36 | 2.36 → 2.41 → 2.36 |
| `@effect/ui` `titled` | 6.4 | 8.8 | 0.8 | 0.5 | 0.5 | 0.5 | 64.3 | 6.6 | 2.0 | 2.56 | 2.37 → 2.41 → 2.56 |
| **`lui-plain`** | 6.4 | **8.1** | 3.0 | 2.7 | 2.8 | 3.0 | 77.2 | 8.8 | **0.4** | 4.62 | 5.11 → 7.16 → **4.62** |
| **`lui-lazy`** | 6.4 | **8.0** | 0.8 | **0.3** | **0.3** | **0.4** | **62.3** | **5.8** | 2.0 | **2.17** | 1.79 → 2.66 → **2.17** |
| **`lui-component`** | 7.4 | 9.1 | 1.7 | 1.1 | 0.9 | 1.0 | 74.9 | 7.8 | 2.3 | 3.77 | 2.72 → 4.39 → **3.77** |
| **`lui-titled`** | 7.5 | 9.7 | 1.5 | 0.9 | 0.7 | 1.0 | 77.1 | 8.5 | 2.3 | 3.61 | 2.72 → 4.47 → **3.61** |
| React 19 `react-plain` | 6.9 | 11.8 | 2.6 | 2.6 | 7.2 | 2.6 | 144.8 | 9.0 | 1.9 | 6.65 | 6.64 → 6.59 → 6.65 |
| React 19 `react-component` | 7.1 | 14.1 | 3.2 | 3.1 | 7.7 | 3.1 | 149.9 | 9.6 | 2.8 | 7.70 | 7.17 → 7.75 → 7.70 |
| React 19 `react-memo` | 7.2 | 11.9 | 1.0 | 0.6 | 4.3 | 0.6 | 150.2 | 7.5 | 3.2 | 4.28 | 4.31 → 3.97 → 4.28 |

*(Note: `clear1k` varies between `0.4 ms` and `2.0–2.3 ms` across runs depending on Chromium GC/DOM teardown timing, which noticeably moves the 9-operation geometric mean on `plain` and `lazy`. Look at individual operations alongside the geomean.)*

#### V8 Heap Memory (v3 MiB median after 3× GC; lower is better)

| Variant | `ready` | `1k` | `replace` (5×1k) | `cycle` (5×1k + clear) | v3 `10k` | v1 → v2 → v3 `10k` | Inferred Component Overhead @ 10k |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 2.57 | 4.31 | 4.41 | 2.81 | 18.74 | 18.74 → 18.74 → 18.74 | — |
| `@effect/ui` `lazy` | 2.57 | 4.38 | 4.53 | 2.83 | 19.57 | 19.56 → 19.56 → 19.57 | — |
| `@effect/ui` `component` | 2.57 | 4.61 | 4.70 | 2.88 | 21.05 | 21.05 → 21.05 → 21.05 | `242 B/row` |
| `@effect/ui` `titled` | 2.60 | 4.64 | 4.77 | 2.98 | 21.14 | 21.14 → 21.14 → 21.14 | — |
| **`lui-plain`** | **1.54** | **3.07** | **3.24** | **1.98** | **14.34** | 14.84 → 19.45 → **14.34** | — |
| **`lui-lazy`** | **1.54** | **3.12** | **3.28** | **1.98** | **14.80** | 15.29 → 19.90 → **14.80** | — |
| **`lui-component`** | **1.54** | **3.28** | **3.48** | **2.09** | **15.70** | 15.45 → 22.27 → **15.70** | **`142 B/row`** (v1: `64`, v2: `295`) |
| **`lui-titled`** | 1.56 | **3.30** | **3.49** | **2.13** | **15.74** | 15.48 → 22.30 → **15.74** | — |
| React 19 `react-plain` | 1.61 | 3.67 | 4.75 | 2.96 | 19.38 | 19.38 → 19.38 → 19.38 | — |
| React 19 `react-component` | 1.61 | 3.81 | 4.38 | 2.45 | 20.73 | 20.73 → 20.73 → 20.73 | **`141 B/row`** |
| React 19 `react-memo` | 1.61 | 3.81 | 4.39 | 2.45 | 20.74 | 20.74 → 20.74 → 20.74 | `142 B/row` |

*(Inferred component overhead is `(median 10k component V8 heap − median 10k plain V8 heap) / 10,000`; it is a workload-level V8 JS heap difference, not an isolated object size, DOM memory, or total process RSS measurement.)*

#### SSR & Hydration (1,000 rows, v3 ms median with v1 → v2 → v3 trajectory; lower is better)

| Variant | `render` (warm) | v1 → v2 → v3 `render` | `firstHydrate` (cold) | `hydrate` (warm) | v1 → v2 → v3 `hydrate` |
| --- | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 3.9 | 4.0 → 3.8 → 3.9 | 17.8 | **6.5** | 6.3 → 6.2 → 6.5 |
| `@effect/ui` `lazy` | 4.1 | 4.2 → 4.1 → 4.1 | **17.7** | **6.5** | 6.5 → 6.5 → 6.5 |
| `@effect/ui` `component` | 5.0 | 5.4 → 5.0 → 5.0 | 24.9 | 10.2 | 10.6 → 10.3 → 10.2 |
| `@effect/ui` `titled` | 5.3 | 5.4 → 5.8 → 5.3 | 25.7 | 10.1 | 10.7 → 11.0 → 10.1 |
| **`lui-plain`** | **2.6** | 3.8 → 3.4 → **2.6** | 24.0 | 8.3 | 6.4 → 14.4 → **8.3** |
| **`lui-lazy`** | **3.3** | 3.6 → 3.3 → **3.3** | 21.0 | 7.9 | 6.8 → 13.3 → **7.9** |
| **`lui-component`** | **3.7** | 4.3 → 4.1 → **3.7** | **23.6** | **9.7** | 7.9 → 14.6 → **9.7** |
| **`lui-titled`** | **3.6** | 4.2 → 4.1 → **3.6** | **25.2** | **10.0** | 8.0 → 15.3 → **10.0** |

### 2. `headless-rows` Benchmark (1,000 Rows, 8 Variants, Aligned `conditions: ["production"]`)

`compare_headless.mjs` passes the **same** `esbuild` production configuration (`conditions: ["production"]`, `NODE_ENV="production"`, `target: "es2023"`) to both `@effect/ui` and `lui`:

- **Harness bundle sizes (`esbuild` IIFE)**:
  - `lui`: **`197,592 B`** raw / **`56,299 B`** gzip (v1: `158,228 B` / `44,825 B`; v2: `184,253 B` / `52,014 B`)
  - `@effect/ui`: `526,459 B` raw / `178,810 B` gzip (v1 without `"production"` condition: `539,280 B` / `183,406 B`)
  - Relative (`lui` vs `@effect/ui`): **`0.315×` (-68.5% gzip)**

All 16 variants recorded `maxMountHops = 0` and passed the `maxUpdateHops === 0` assertion. Values are 5-round medians in **ms** (`lui` / `@effect/ui`); **mount and hydrate run once per measured pass**, while the update operations (`toggle`, `reverse`, `click`, `touch`, `open`) run **21 measured repeats** per round:

| Variant | `mount` (lui / eui) | `hydrate` (lui / eui) | `toggle` (lui / eui) | `reverse` (lui / eui) | `click` (lui / eui) | `touch` (lui / eui) | `open` (lui / eui) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `plain` | **4.4** / 4.9 | 7.7 / **5.1** | **1.4** / 1.7 | 1.9 / **1.7** | **1.0** / 1.1 | — | — |
| `normal` | **7.0** / 7.7 | **9.0** / 11.0 | 0.2 / 0.2 | 0.9 / **0.7** | 0.0 / 0.0 | — | — |
| `headless` | 8.2 / **7.7** | **9.1** / 11.8 | **1.2** / 3.4 | **2.0** / 3.7 | 0.0 / 0.0 | — | — |
| `wrapped` | 10.0 / **8.8** | **11.2** / 19.4 | 0.2 / **0.1** | 1.0 / **0.7** | 0.0 / 0.0 | — | — |
| `owner-headless` | **7.1** / 9.0 | **9.1** / 10.6 | **1.2** / 4.0 | **2.0** / 3.8 | 0.0 / 0.0 | **1.1** / 3.1 | **1.0** / 3.1 |
| `owner-wrapped` | 10.0 / **9.2** | **11.1** / 17.7 | 0.2 / 0.2 | 1.0 / **0.8** | 0.0 / 0.0 | 0.1 / 0.1 | 0.1 / 0.1 |
| `owner-boundary` | **6.7** / 9.2 | **8.6** / 9.2 | **1.4** / 4.4 | **2.2** / 3.9 | 0.0 / 0.0 | 0.0 / 0.0 | 0.0 / 0.0 |
| `owner-readers` | **9.1** / 13.8 | **11.5** / 14.5 | 0.2 / 0.2 | 1.0 / **0.8** | 0.0 / 0.0 | 0.1 / 0.1 | **2.4** / 3.9 |

**Selected v1 → v2 → v3 `lui` trajectory (`mount` / `hydrate`)**:
- `lui-plain`: mount `4.1 → 12.1 → 4.4 ms`; hydrate `4.4 → 15.9 → 7.7 ms` (toggle regressed slightly `0.9 → 1.1 → 1.4 ms`)
- `lui-normal`: mount `6.3 → 13.1 → 7.0 ms`; hydrate `6.0 → 15.3 → 9.0 ms`
- `lui-headless`: mount `6.0 → 12.1 → 8.2 ms`; hydrate `6.7 → 14.6 → 9.1 ms`; toggle `1.0 → 1.7 → 1.2 ms`
- `lui-wrapped`: mount `8.9 → 12.7 → 10.0 ms`; hydrate `7.3 → 19.4 → 11.2 ms`
- `lui-owner-headless`: mount `7.4 → 12.4 → 7.1 ms`; hydrate `6.7 → 14.4 → 9.1 ms`; open `0.9 → 1.4 → 1.0 ms`
- `lui-owner-boundary`: mount `8.0 → 12.7 → 6.7 ms`; hydrate `6.1 → 14.8 → 8.6 ms`
- `lui-owner-readers`: mount `9.0 → 14.0 → 9.1 ms`; hydrate `8.5 → 16.7 → 11.5 ms`; open `1.9 → 2.8 → 2.4 ms`

> **`0.0` ms entries**: On `click` (all non-`plain` variants) and `owner-boundary`'s `touch`/`open`, updates complete below Chromium's `0.1 ms` `performance.now()` timer resolution for both frameworks; this does not mean zero elapsed cost or include browser paint.

### 3. `bundle-size` Benchmark & Rolldown `dist/` Outputs (Gzip Level 9)

All 6 `lui` builds (3 Vite 8 + 3 direct Rolldown) executed local `happy-dom` DOM verification assertions; the 3 `@effect/ui` Vite 8 measurements come from the sibling `../ui` benchmark runner (which runs its own checks, while the local aggregator stamps `verified: true` without inspecting a per-app flag). Note that Vite 8 already uses Rolldown under the hood (`rolldownOptions`), so `lui` direct Rolldown vs `lui` Vite 8 compares bundling configurations rather than independent engines, and `@effect/ui` was measured via Vite 8 only. `@effect/ui`'s Effect-only baseline (`26,780 B` gzip for `effect@4.1.6`) and "Added Gzip" use a different denominator from total app gzip.

| App | `lui` Vite (v1 → v2 → v3 Gzip) | `lui` Direct Rolldown (v3 Raw / Gzip) | `@effect/ui` Vite (v3 Raw / Gzip) | `@effect/ui` Added Gzip (over Effect) | Rolldown vs Vite | Rolldown vs `@effect/ui` (Total Gzip) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `counter` | `27,674` → `32,276` → `33,448 B` | `116,509 B` / **`33,070 B`** | `180,751 B` / `61,782 B` | `35,002 B` | `-378 B` (-1.1%) | **-46.5%** (`0.535×`) |
| `features` | `31,284` → `35,821` → `37,416 B` | `130,081 B` / **`37,055 B`** | `190,168 B` / `65,196 B` | `38,416 B` | `-361 B` (-1.0%) | **-43.2%** (`0.568×`) |
| `routing` | `45,701` → `51,225` → `53,096 B` | `186,841 B` / **`52,791 B`** | `363,560 B` / `124,759 B` (2 chunks) | `97,979 B` | `-305 B` (-0.6%) | **-57.7%** (`0.423×`) |

#### Library `dist/` Outputs (`v3_bundle_size.json`, Rolldown `1.4.0`, Gzip Level 9)

| Artifact / Entry Closure | Files | Raw Bytes | Gzip Bytes | Notes |
| --- | :---: | ---: | ---: | --- |
| `dist/lui.min.js` (standalone root facade) | 1 | `183,317 B` | **`51,133 B`** | Minified unsplit ESM root facade (includes DOM host; not a minimal app) |
| `dist/server.js` transitive closure (`server` + `component`/`feature`/`kernel` chunks) | 4 | `420,632 B` | `81,135 B` | Unminified split ESM; **0 browser DOM / `lui_dom_ffi.mjs` references** (Astra-verified) |
| `dist/testing.js` transitive closure (`testing` + `component`/`kernel`/`runtime` chunks) | 4 | `548,634 B` | `104,571 B` | Unminified split ESM (`play`, `scene`, `story`, `test_host`; DOM-free) |
| Multi-entry `dist/` sum (5 entries + 5 shared chunks) | 10 | `695,493 B` | `136,598 B` | Sum of individually compressed unminified files (not a single download) |
| Full `dist/` directory sum (multi-entry + `lui.min.js`) | 11 | `878,810 B` | `187,731 B` | Sum across both alternative build outputs |

*(The `dist/` table records static file byte sizes collected from `dist/` — with gzip values summed across individually compressed files — and is not an execution test of every split entry.)*

### Honest Analysis: v1 → v2 → v3 Trajectory, Tradeoffs & Methodological Caveats

#### The v1 → v2 → v3 trajectory
- **v1 → v2**: Migrating all hand-authored JS FFI to Gleam v1.13+ documented interop (`List$*`/`Option$*`/`Result$*`/`TypeName$*`) and adding full attribute/URL/namespace/hydration/history hardening raised 10k-row V8 heap (`14.84–15.48 → 19.45–22.30 MiB`), warm `rows` hydration (`6.4–8.0 → 13.3–15.3 ms`), and `headless-rows` mount/hydrate (`4.1–9.0 → 12.1–14.0 ms`).
- **v2 → v3**: Keeping 100% Gleam v1.13+ interop compliance and all Astra-verified P1 fixes intact, v3 eliminated boxing and GC churn on the hot paths (monomorphic `LuiExtra` with `ABSENT` sentinels, unboxed browser hydration cursors, single-pass adopted attribute/style reconciliation, direct live `LuiBrowserEvents` binding, `ElementKey` without `Some` backing arrays, zero-closure live context accessors, and fused JS ASCII/Unicode validators):
  - **V8 10k-row heap** dropped below v1 on `lui-plain` (`14.34 MiB` vs v1 `14.84`, v2 `19.45`) and `lui-lazy` (`14.80 MiB` vs v1 `15.29`, v2 `19.90`), and fell from `22.27 → 15.70 MiB` on `lui-component` (cutting inferred component overhead `295 → 142 B/row`, matching React 19's `141–142 B/row` and staying **23.5–25.4% below `@effect/ui`** and **24.3–26.0% below React 19** at 10k rows).
  - **Warm `rows` hydration** dropped **33–42%** vs v2 (`13.3–15.3 → 7.9–10.0 ms`), surpassing `@effect/ui` on `component` (`9.7` vs `10.2 ms`) and `titled` (`10.0` vs `10.1 ms`), while warm SSR `render` improved to `2.6–3.7 ms` (vs `3.9–5.3 ms` in `@effect/ui`).
  - **`headless-rows`** recovered **5/8 mounts** and **7/8 hydrations** against `@effect/ui` (e.g., `plain` mount `12.1 → 4.4 ms`, `owner-readers` mount `14.0 → 9.1 ms`, `wrapped` hydrate `19.4 → 11.2 ms`), while preserving `lui`'s 1.6×–3.3× update leads on `headless`, `owner-headless`, `owner-boundary`, and `owner-readers` `open`.
  - **Bundle-size tradeoff**: Specialized fast paths grew consumer apps by `+1.1–1.9 KB` gzip over v2 (`+4.3 KB` gzip on `dist/lui.min.js`, `+4.1 KB` gzip on `rows` harness). Direct Rolldown consumer apps remain **43.2–57.7% smaller** total gzip than `@effect/ui` Vite builds (and **-70.1%** in `rows` / **-68.5%** in `headless-rows`).

#### Where `@effect/ui` (or React 19) still leads in v3
- **`rows` per-row component updates & `plain` updates**: `@effect/ui` leads on `rows` `component` (`2.36` vs `3.77 ms` geomean; `select`/`swap`/`remove` `0.4` vs `0.9–1.1 ms`), `titled` (`2.56` vs `3.61 ms` geomean), and `plain` per-row updates (`update10th`/`select`/`swap`/`remove` `2.3–2.4` vs `2.7–3.0 ms` and `create10k` `65.3` vs `77.2 ms`). `lui-lazy` (`2.17` vs `2.28 ms`) and `lui-plain` (`4.62` vs `4.82 ms`) hold modest geomean edges partly influenced by `clear1k` variance.
- **Warm `plain`/`lazy` hydration & wrapped-row `headless-rows`**: `@effect/ui` leads `rows` warm hydration on `plain` (`6.5` vs `8.3 ms`) and `lazy` (`6.5` vs `7.9 ms`), `headless-rows` `plain` hydration (`5.1` vs `7.7 ms`), `headless`/`wrapped`/`owner-wrapped` mounts, and wrapped-row `reverse` (`0.7–0.8` vs `0.9–1.0 ms`).

#### Remaining benchmark asymmetries & runtime caveats
1. **Benchmark `hops === 0` scoping**: In `rows`, all three saved harnesses assert `hops === 0` for timed operations only (not every setup, heap checkpoint, or hydration). In `headless-rows`, `maxMountHops` is recorded as `0` and `maxUpdateHops === 0` is asserted before the post-hydration click verification.
2. **SSR state codec asymmetries**:
   - In `headless-rows`, none of `lui`'s 8 variants attach `with_state_codec` (re-running `init` during hydration), whereas `@effect/ui` attaches `Schema` codecs on `App`, `NormalRow`, `Disclosure`, and `Provider` (serializing/deserializing 1,000 rows + 1,000 child booleans). That lighter payload favors `lui` on `headless-rows` hydration.
   - In `rows`, both frameworks serialize all 1,000 rows losslessly, but `lui` uses a hand-written flat tuple-array codec while `@effect/ui` uses `Schema.Array(Row)`. Conversely, `lui` executes `JSON.parse` *inside* the timed `hydrateTable` window, whereas `@effect/ui` parses JSON *before* `performance.now()`.
3. **`bundle-size` `routing` asymmetry**: `@effect/ui`'s `routing` app imports `@effect/ui-kit`'s `NavigationLinks` and code-splits `PeoplePage` via dynamic `import()` (`2` chunks), whereas `lui`'s `routing_app` renders plain HTML nav links and loads `people_page` inline inside `component.lazy_load` (`1` chunk).
4. **HTML & SVG namespaces only**: `attribute.Namespace` tracks `Html` and `Svg` (including `<foreignObject>` HTML re-entry and nested `<svg>` re-entry); **MathML is not tracked**.
5. **Head `data-*` attribute casing**: Use a single consistent spelling per `<html>` or `<body>` `data-*` head attribute. The browser head writer normalizes keys via ASCII lowercasing while `lui/html/server` emits keys verbatim, so emitting both `data-X` and `data-x` with different values resolves first-wins in HTML parsing vs last-wins on the client.
6. **Router subscriber error containment**: `router.listen` isolates synchronous subscriber exceptions after a location commits (preventing browser/router history desync on accepted pops and allowing subsequent subscribers to run), without reporting those exceptions to the navigation caller.
7. **Custom-element class & retained-node semantics**: Widget-owned classes on an SSR custom element survive hydration only when the application declares no `class` on that element (declaring a class asserts whole-class ownership). Delegated-only event handlers skip per-element teardown on bulk clear: unreachable detached subtrees are GC-collectible, but externally retaining a detached DOM node keeps its `LuiBrowserEvents` handler reference reachable until GC.
8. **`view.lazy` equality semantics**: `view.lazy` / `lazy2` / `lazy3` (and `html.lazy*`) compare arguments with `ffi.fast_equal_erased` (`Object.is` reference-equality fast path falling back to Gleam structural `==`). Freshly constructed structurally equal Gleam records hit memoization, though preserving reference identity avoids structural traversal.
9. **Runtime, verification & packaging tradeoffs of `lui`**:
   - **JS-only & internal type erasure**: `gleam.toml` targets JavaScript only, and heterogeneous component trees/shared state/codecs cross an internal `Erased` (`unsafe_coerce`) boundary guarded by public Gleam wrapper types.
   - **Explicit `StateCodec`**: SSR state persistence is opt-in per component (`with_state_codec`) rather than derived automatically via runtime schemas.
   - **Declarative events only**: `EventPayload` extracts plain structured fields and does not expose raw DOM `Event` objects or `stopPropagation` / `capture` / `passive` flags.
   - **DOM-shim vs real-browser coverage**: The 117 `gleeunit` tests run against a Node DOM/history shim (`test/dom_shim_ffi.mjs`), while Chromium runs cover the benchmark workloads rather than an end-to-end real-browser regression matrix for edge cases (such as foreign history recovery, throwing-subscriber native Back, native `<select>` defaults, custom-element upgrades, or modal teardown).
   - **Benchmarks in `src/lui/bench/`**: At `0.1.0`, the benchmark/demo apps still live under `src/lui/bench/` inside the main package source tree.
