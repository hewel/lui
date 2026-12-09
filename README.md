# lui

An idiomatic **Gleam** (JavaScript target) UI framework ported from [`@effect/ui`](../ui).

`lui` brings `@effect/ui`'s component architecture — typed state machines, `Logic`-first component composition, fine-grained prop-equality skip boundaries, composable headless `parts` via `PartBuilder`, scoped shared state (`ReadKey` / `SharedKey`), declarative `query.with_view`, zero-marker SSR with typed `Codec` hydration, and a three-tier DOM-free testing pyramid — into standalone Gleam with **only `gleam_stdlib` and `gleam_json`** as runtime dependencies.

> **Status (`0.2.0`)**: Targets Gleam `>= 1.14.0` on **`target = "javascript"`** only (no Erlang/BEAM target). Ports the core `@effect/ui` runtime and HTML host; companion packages (`@effect/ui-kit`, `@effect/ui-devtools`, `@effect/ui-opentui`, `@effect/ui-native`) are out of scope.

---

## Architecture

`lui` splits cleanly into pure Gleam modules (`src/lui/**`) and three focused JavaScript FFI modules (`src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`, `src/lui_hydrate_ffi.mjs`), with benchmark apps cleanly separated under `dev/lui/bench/`:

- **Pure Gleam core**: Opaque VDOM AST (`lui/view`) with pattern-matched projections, HTML/SVG DSL (`lui/html`), `Logic`-first component composition (`lui/component`), typed `PartBuilder` (`lui/part`), typed JSON codecs (`lui/codec`), state transitions (`lui/step`), two-ended keyed reconciler with LIS moves (`lui/internal/kernel`), separate tree-shakeable hydration reconciler (`lui/internal/kernel_hydrate` + `lui/internal/dom_adoption`), microtask-batched scheduler (`lui/internal/runtime`), centralized policy/validation/namespaces (`lui/internal/policy`, `lui/internal/attribute`, `lui/internal/path_ns`), transactional SSR renderer (`lui/html/server` with `SubtreeJournal` rollback), in-place hydrator (`lui/html/hydrate`), and host-agnostic subsystems (`lui/route`, `lui/router`, `lui/query`, `lui/feature`, `lui/head`, `lui/validation`, `lui/virtualizer`).
- **Thin JS FFI (100% Gleam v1.13+ official interop)**: Mutable runtime containers (`Ref`, `Vec`, `Int32Vec`, `MutMap`, `MutSet`), unified `LuiInstance` + lazy `LuiExtra` + `ABSENT` sentinel (`lui/internal/instance`), validated JSON wire codecs, capture-delegated bubbling events + direct per-node non-bubbling listeners (12 centralized `DIRECT_EVENTS`), IME-safe controlled input reconciliation, native versioned `window.history` stamps, and `<dialog>` / `[popover]` commit ordering. Interacts with Gleam values exclusively through documented Gleam v1.13+ generated interop APIs (`List$*`, `Result$*`, `Option$*`, `TypeName$*`) — zero private `CustomType` field access, zero `panic`, zero `let assert`, and zero `throw_error` in `src/`.
- **27-subpath `package.json` `exports` & verified physical ESM isolation**: `pnpm run build` compiles Gleam, exports `package-interface.json`, bundles 27 public subpaths plus standalone `dist/lui.min.js` with Rolldown (`treeshake: { moduleSideEffects: false }`, public-value-only entry wrappers), and runs `scripts/verify_dist.mjs` to enforce:
  - **Zero `@internal` or opaque-constructor JS exports** across all 27 `package.json` subpaths.
  - **`dist/server.js`** physical native-ESM closure contains **zero** `lui_dom_ffi`, `lui_hydrate_ffi`, `dom_adoption`, `kernel`, or `kernel_hydrate`.
  - **`dist/lui.js`, `dist/browser_host.js`, `dist/component.js`** physical native-ESM closures contain **zero** `server`, `route`, `codec`, `gleam_json`, `gleam/dynamic/decode`, `dom_adoption`, `lui_hydrate_ffi`, or `kernel_hydrate`.

### `@effect/ui` → `lui` Mapping

| `@effect/ui` Concept / Module | `lui 0.2.0` Module & Idiom | Idiomatic Shift in Gleam |
| --- | --- | --- |
| `@effect/ui` root barrel | `lui` (`src/lui.gleam`) | Slim convenience facade for client apps (`simple`, `component`, `stay`, `mount_by_id`, `dispose`, core re-exports) |
| `UiSchema` (`TaggedEnum`, `Schema`) | Native Gleam ADTs + `lui/codec` (`int`, `string`, `bool`, `float`, `list`, `option`, `json`) | Native sum types replace `TaggedEnum`; zero-FFI typed `Codec(a)` replaces runtime `Schema` derivation |
| `Component` (`Html.component`, `logic`, `lazy`, `$`, `$.evolve`) | `lui/component` + `lui/step` (`logic`, `with_view`, `with_parts`, `simple`, `new`, `lazy_load`, `keep_alive_child*`, `step.stay`/`set`/`evolve`/`run`/`emit`/`send`) | `Logic`-first pipeline lets one state machine drive `with_view`, `with_parts`, `query.with_view`, and `story.start_logic` |
| Headless `parts` (`p.part("button", ...)`) | `lui/part` (`part.new() \|> ... \|> part.bind(p)`) + `component.with_parts`, `component.headless_child*`, `html.with_part` | Typed `PartBuilder` distinguishes ARIA `"false"` from omitted HTML presence attributes and binds once via `part.bind(p)` |
| `shares` / `reads` | `step.ReadKey(v)` / `step.SharedKey(v, msg)` + `component.with_shares*` / `with_shares_self*` / `with_shares_readonly` / `with_read*` + `view.read` / `view.read_or` / `step.send` | Separate read-only and bidirectional opaque runtime-ID keys prevent name collisions and enforce write boundaries |
| `Command` & `HtmlCommand` | `lui/command` (`task`, `task_cancellable`, `stream`, `fallible_task`, `with_mode`, `on_commit`, `on_work`, `after_refetch`, `interrupt`, `invalidate`) | Callback-driven cancellable tasks/streams replace `Effect` programs |
| `Subscription` & `HtmlSubscription` | `lui/subscription` (`SubKey`, `DirectKey`, `make`, `make_keyed`, `direct`) + `lui/html/subscription` (`on_document`, `on_window`, `on_animation_frame`, `every`) | Opaque `SubKey`/`DirectKey` resource families guarantee type-safe in-place updates vs teardown/restart |
| `Mount` | `lui/mount` (`MountKey`, `make`, `make_keyed`, `make_live`, `make_live_keyed`, `before_commit`, `with_paint`) + `html.on_mount` | Opaque `MountKey` resource families with provenanced fallible host-node downcasts |
| `View` & `Html` | `lui/view` + `lui/html` | Pipe-friendly builders with opaque `Node`, `ChildSpec`, `HeadlessSpec`, `EventHandler`, and `KeepAlivePolicy` |
| `Feature` (`Feature.Service` + `Layer`) | `lui/feature` (`FeatureKey`, `define`, `provide`, `provide_async`, `with_features`, `render`, `render_plain`) | Runtime-ID `FeatureKey` + `FeatureRegistry` replaces Effect `Layer` DI |
| `Head` & `HtmlHead` | `lui/head` (`Title`, `TitleTemplate`, `Meta`, `Link`, `Lang`, `Dir`, `JsonLd`, `HtmlClass`, `BodyClass`, `fold_head_tree`) | Attached via `component.with_head` / `with_head_reducer`; rendered to `HeadMarkup` on SSR |
| `BrowserHost` | `lui/html/browser_host` (`mount`, `mount_by_id`, `mount_selector`, `to_dom_node`) | Capture-delegated bubbling + direct non-bubbling listeners, plain-data `EventPayload`, fallible `Result` mount/downcast |
| `HtmlServer` & `HtmlHydrate` | `lui/html/server` (`render_to_html`, `render_head_markup` → `HeadMarkup`) & `lui/html/hydrate` (`hydrate_by_id`, `hydrate_selector`, `hydrate_with`) | Transactional `SubtreeJournal` SSR rollback + isolated adoption hydration; omits HTTP/Vite adapters |
| `Route`, `Router`, `BrowserRouter`, `RouterStack` | `lui/route` (`PrintError` fallible printers) + `lui/router` (`HistoryMode`, `patch_search_command`, `browser_*` helpers, blockers, links, `RouteStack`) | Native async `history_traversal` driver (no shadow URL array) with lineage rollover at `MAX_SAFE_INTEGER` |
| `Query` & `QueryPersistence` | `lui/query` (`AsyncResult`, opaque `QueryDef`, `QueryClient`, `QueryBinding`, `query.with_view`, `register_codec`, `dehydrate` / `hydrate`) | Definition-isolated SWR cache, `query_settlement` waiter containment, declarative view binding, and SSR persistence |
| `Validation` | `lui/validation` | Pure `FieldState`, `Validator`, `ValidationMode`, `ErrorMode`, `FieldMeta`, checklists with safe numeric parsing |
| `Virtualizer` | `lui/virtualizer` | Pure host-agnostic virtual list & multi-lane grid geometry/planner |
| `testing/{Story,Scene,Play,TestHost,Locator,Case,Steps}` | `lui/testing/{story,scene,play,test_host}` | Unified 3-tier pyramid (`Story` → `Scene` → `Play` with `play.with_mounted`, fallible `play.model`, and logged `play.hydrate`) |

> **Intentionally omitted**: `UiAtom` / `UiStruct` (replaced by immutable Gleam records + `step.evolve`, `ReadKey`/`SharedKey`, and `QueryClient`), `Canvas` / `Markdown`, HTTP/Vite SSR adapters, and non-core packages (`@effect/ui-kit`, `@effect/ui-devtools`, `@effect/ui-opentui`, `@effect/ui-native`).

---

## Quick Start & Idiomatic `0.2.0` Examples

### Prerequisites

- Gleam `>= 1.14.0` (verified with `1.19.2`)
- Node.js (verified with `v26.13.0`) and `pnpm` (for Rolldown library bundling, `verify:dist`, tests, and benchmarks)

### 1. Counter (`lui.simple` + fallible `lui.mount_by_id`)

```gleam
import gleam/int
import gleam/io
import lui
import lui/component.{type Component}
import lui/html

pub type Message {
  Increment
  Decrement
}

pub fn counter() -> Component(Nil, Int, Message, Nil) {
  lui.simple(
    name: "Counter",
    init: fn() { lui.stay(0) },
    update: fn(model, message) {
      case message {
        Increment -> lui.stay(model + 1)
        Decrement -> lui.stay(model - 1)
      }
    },
    view: fn(_ctx, model) {
      html.div([
        html.button([html.text("-")]) |> html.id("dec") |> html.on_click(Decrement),
        html.span([html.text(int.to_string(model))]) |> html.id("count"),
        html.button([html.text("+")]) |> html.id("inc") |> html.on_click(Increment),
      ])
    },
  )
}

pub fn main() -> Nil {
  case lui.mount_by_id(counter(), Nil, "app") {
    Ok(_root) -> Nil
    Error(reason) -> io.println_error("Mount failed: " <> reason)
  }
}
```

### 2. Headless `Disclosure` (`part.new()` + `component.headless_child_plain`)

Headless components own state, ARIA semantics, scoped IDs, and event handlers without dictating markup. Build each part with `lui/part` and bind it once with `part.bind(p)`:

```gleam
import lui/component.{type HeadlessComponent}
import lui/html
import lui/part
import lui/step
import lui/view.{type Node, type Part}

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
  component.logic(
    name: "Disclosure",
    init: fn(initial_open) { step.stay(initial_open) },
    update: fn(_ctx, open, msg) {
      case msg {
        Toggle -> step.stay(!open)
      }
    },
  )
  |> component.with_parts(fn(p, open, _props) {
    let panel_id = component.part_id(p, "panel")
    DisclosureParts(
      open: open,
      trigger: part.new()
        |> part.aria_expanded(open)
        |> part.aria_controls(panel_id)
        |> part.on_click(Toggle)
        |> part.bind(p),
      panel: part.new()
        |> part.id(panel_id)
        |> part.hidden(!open)
        |> part.bind(p),
    )
  })
}

// Construct `disc` once (outside `view`) so child identity stays stable across re-renders:
pub fn faq_item(
  disc: HeadlessComponent(Bool, Bool, DisclosureMsg, Nil, DisclosureParts),
  id: String,
  title: String,
  body: String,
) -> Node(parent_msg) {
  use parts <- component.headless_child_plain(disc, id, False)
  html.section([
    html.button([html.text(title)])
      |> html.class("faq-trigger")
      |> html.with_part(parts.trigger),
    html.div([html.text(body)])
      |> html.class("faq-panel")
      |> html.with_part(parts.panel),
  ])
}
```

### 3. Scoped Shared State (`ReadKey` / `SharedKey`, `with_shares_self`, `with_shares_readonly`)

`SharedKey(value, owner_msg)` grants both reading and sending messages to the owning ancestor; `ReadKey(value)` (via `step.to_read_key` or `step.read_key`) grants read-only reactive access. Only declared readers re-render when the derived value changes:

```gleam
import lui/component.{type Component}
import lui/html
import lui/step.{type ReadKey, type SharedKey}
import lui/view

pub type Theme {
  Light
  Dark
}

pub type ThemeMsg {
  ToggleTheme
}

pub fn theme_badge(is_dark: ReadKey(Bool)) -> Component(Nil, Nil, Nil, Nil) {
  component.logic(
    name: "ThemeBadge",
    init: fn(_) { step.stay(Nil) },
    update: fn(_ctx, m, _) { step.stay(m) },
  )
  |> component.with_read(is_dark)
  |> component.with_view(fn(ctx, _m, _p) {
    let label = case view.read_or(ctx, is_dark, False) {
      True -> "dark"
      False -> "light"
    }
    html.span([html.text("Theme: " <> label)])
  })
}

pub fn theme_toggle(
  theme_key: SharedKey(Theme, ThemeMsg),
) -> Component(Nil, Nil, Nil, Nil) {
  component.simple(
    name: "ThemeToggle",
    init: fn() { step.stay(Nil) },
    update: fn(m, _click) { step.stay(m) |> step.send(theme_key, ToggleTheme) },
    view: fn(_ctx, _m) { html.button([html.text("Switch")]) |> html.on_click(Nil) },
  )
}

pub fn theme_provider() -> Component(Nil, Theme, ThemeMsg, Nil) {
  let theme_key: SharedKey(Theme, ThemeMsg) = step.shared_key("theme")
  let is_dark: ReadKey(Bool) = step.read_key("theme:is_dark")
  let badge = theme_badge(is_dark)
  let toggle = theme_toggle(theme_key)

  component.logic(
    name: "ThemeProvider",
    init: fn(_) { step.stay(Light) },
    update: fn(_ctx, theme, msg) {
      case msg {
        ToggleTheme ->
          step.stay(case theme {
            Light -> Dark
            Dark -> Light
          })
      }
    },
  )
  |> component.with_shares_self(theme_key)
  |> component.with_shares_readonly(is_dark, fn(theme, _props) { theme == Dark })
  |> component.with_view(fn(_ctx, _theme, _props) {
    html.div([
      component.child_plain(badge, "badge", Nil),
      component.child_plain(toggle, "toggle", Nil),
    ])
  })
}
```

### 4. SSR + Hydration (`lui/codec` + `server.render_head_markup`, zero FFI)

Attach typed `Codec(model)` values (`codec.int()`, `codec.json(...)`, etc.) with `component.with_state_codec`. On the server, `server.render_to_html` emits clean HTML, script-safe `state_json`, and a folded `ResolvedHead` rendered via `server.render_head_markup` into `HeadMarkup`:

```gleam
import gleam/dynamic/decode
import gleam/int
import gleam/json
import lui/codec.{type Codec}
import lui/component.{type Component}
import lui/head
import lui/html
import lui/html/hydrate
import lui/html/server
import lui/step

pub type Profile {
  Profile(id: Int, name: String)
}

pub fn profile_codec() -> Codec(Profile) {
  codec.json(
    encode: fn(p: Profile) {
      json.object([#("id", json.int(p.id)), #("name", json.string(p.name))])
    },
    decode: {
      use id <- decode.field("id", decode.int)
      use name <- decode.field("name", decode.string)
      decode.success(Profile(id:, name:))
    },
  )
}

pub fn persisted_counter() -> Component(Int, Int, Int, Nil) {
  component.logic(
    name: "PersistedCounter",
    init: fn(initial) { step.stay(initial) },
    update: fn(_ctx, count, delta) { step.stay(count + delta) },
  )
  |> component.with_state_codec(codec.int())
  |> component.with_head(fn(count, _props) {
    [head.Title("Count: " <> int.to_string(count)), head.Lang("en")]
  })
  |> component.with_view(fn(_ctx, count, _props) {
    html.button([html.text(int.to_string(count))]) |> html.on_click(1)
  })
}

// Server: zero DOM / browser FFI in `dist/server.js`
pub fn render_page(initial: Int) -> String {
  let ssr = server.render_to_html(persisted_counter(), initial)
  let server.HeadMarkup(head_html:, html_attrs:, body_attrs:) =
    server.render_head_markup(ssr.head)
  "<!doctype html><html "
  <> html_attrs
  <> "><head>"
  <> head_html
  <> "</head><body "
  <> body_attrs
  <> "><div id=\"app\">"
  <> ssr.html
  <> "</div><script id=\"__LUI_STATE__\" type=\"application/json\">"
  <> ssr.state_json
  <> "</script></body></html>"
}

// Client: adopt existing DOM in place & restore validated codec state
pub fn boot_client(initial: Int, state_json: String) {
  hydrate.hydrate_by_id(persisted_counter(), initial, "app", state_json)
}
```

### 5. Declarative `query.with_view`

Bind a `QueryDef` directly to a `component.Logic` definition so renders read cached `AsyncResult` values synchronously and re-render only when that `(QueryDef, key)` revision changes:

```gleam
import gleam/option.{Some}
import lui/component.{type Component}
import lui/html
import lui/query.{type QueryClient, type QueryDef}
import lui/step

pub fn user_card(
  client: QueryClient,
  user_query: QueryDef(String, String, String),
) -> Component(String, Nil, Nil, Nil) {
  let logic =
    component.logic(
      name: "UserCard",
      init: fn(_user_id: String) { step.stay(Nil) },
      update: fn(_ctx, model, _msg: Nil) { step.stay(model) },
    )
  let binding = query.binding(client, user_query, fn(_model, user_id) { user_id })

  use _ctx, _model, _user_id, result <- query.with_view(logic, binding)
  case result {
    query.Initial | query.Loading -> html.p([html.text("Loading...")])
    query.Success(value: name, waiting: True, ..) ->
      html.p([html.text(name <> " (refreshing...)")])
    query.Success(value: name, ..) -> html.h2([html.text(name)])
    query.Failure(error: err, previous: Some(prev), ..) ->
      html.p([html.text(prev <> " (stale: " <> err <> ")")])
    query.Failure(error: err, ..) -> html.p([html.text("Error: " <> err)])
  }
}
```

### 6. Three-Tier DOM-Free Testing (`story` / `scene` / `play`)

```gleam
import gleeunit/should
import lui/testing/play
import lui/testing/scene
import lui/testing/story

pub fn counter_three_tiers_test() {
  // Tier 1 (Story): pure state machine + bounded BFS invariant exploration
  let s = story.start(counter(), Nil) |> story.send(Increment)
  story.model(s) |> should.equal(1)

  story.explore(
    counter(),
    Nil,
    fn(_model) { [Increment] },
    fn(model) { model >= 0 },
    max_depth: 5,
    max_states: 32,
  )
  |> should.be_ok

  // Tier 2 (Scene): single-component rendered view & locator assertions
  let assert Ok(sc) = scene.render(counter(), Nil) |> scene.click_by_id("inc")
  scene.model(sc) |> should.equal(1)

  // Tier 3 (Play): full multi-component live runtime with scoped disposal
  use app <- play.with_mounted(counter(), Nil)
  play.click_by_id(app, "inc") |> should.equal(Ok(True))
  play.model(app) |> should.equal(Ok(1))
  play.text(app) |> should.equal("-1+")
}
```

---

## `0.1` → `0.2` Breaking Changes & Deep-Module Highlights

### Breaking Changes & Public API Ergonomics

- **Typed JSON codecs (`lui/codec`)**: Replaced raw `StateCodec` / `QueryCodec` erased functions with typed `Codec(a)` (`codec.int()`, `codec.string()`, `codec.bool()`, `codec.float()`, `codec.list()`, `codec.option()`, `codec.json(encode:, decode:)`), strict wire validation, and privacy-safe `CodecDiagnostic` (`state[N]` / `query[N]` targets with no raw keys or values).
- **Composable `PartBuilder` (`lui/part`)**: Added `part.new() |> part.aria_expanded(...) |> part.bind(ctx)` and replaced `headless` / `headless_plain` with `component.headless_child` / `component.headless_child_plain` / `component.headless_child_with`.
- **`Logic`-first `component` API**: Unified modifiers (`with_view`, `with_parts`, `with_head`, `with_read`, `with_shares`, `with_shares_self`, `with_shares_readonly`, `with_state_codec`, `with_subscriptions`, `with_observer`) on `component.Logic`, plus typed `keep_alive_child` / `keep_alive_child_plain` / `keep_alive_child_with` and sealed `ChildOptions`.
- **Separated `ReadKey` / `SharedKey` / `FeatureKey`**: Keys carry fresh runtime IDs (not display names); `step.to_read_key` narrows a `SharedKey` to a read-only `ReadKey`.
- **Definition-isolated `QueryDef` & `query.with_view`**: `QueryDef` is opaque with its own runtime identity (two same-named definitions never alias live entries or codecs), `query.with_view` binds cached reads declaratively, and `dehydrate` filters staged rows against final redacted/ambiguous sets after all callbacks complete.
- **Typed persistent resource keys (`SubKey`, `DirectKey`, `MountKey`)**: `subscription.direct` now requires a typed `DirectKey(state, msg)`, and persistent mapped subscriptions/mounts use `subscription.make_keyed` / `mount.make_keyed` / `mount.make_live_keyed` so incompatible resource families tear down and restart safely.
- **Fallible public contracts & opaque AST**: `view.Node`, `ChildSpec`, `HeadlessSpec`, `EventHandler`, `KeepAlivePolicy`, `MountedRoot`, `MountOptions`, `ServerOptions`, `HydrateOptions`, and `ParsedState` are opaque; `route.print_url` / `print_path` return `Result(String, PrintError)` (including `InvalidUriEncoding`); `browser_host.mount_selector*` / `hydrate.hydrate_selector` return `Error` on invalid CSS selectors; `browser_host.to_dom_node`, `test_host.to_test_node`, and `play.model` return `Result(..., String)`; `router.patch_search_command` returns structured `PatchOutcome` with explicit `HistoryMode`.
- **Scoped testing & slim root facade**: Added `play.with_mounted` / `with_mounted_options`, labeled `story.explore(..., max_depth:, max_states:)`, logged `play.hydrate`, and slimmed `src/lui.gleam` to a clean client facade while moving benchmark apps to `dev/lui/bench/`.

### Architecture Review Deep-Modules (Candidates #1–#7)

1. **#1 Native Async History Traversal (`lui/internal/history_traversal`)**: Owns stamp/revision/phase/queued-delta state without a shadow URL array; `router.browser_*` helpers route through the `HistoryPort`, and `history_push` rolls over to a fresh lineage at index `0` at `Number.MAX_SAFE_INTEGER`.
2. **#2 Unified Instance Owner (`lui/internal/instance`)**: Consolidates all `inst_*` FFI bindings, SMI flags, `ABSENT` sentinel (preserving valid `Ok(Nil)` models), lazy `LuiExtra`, and component `def_id` reconciliation identity.
3. **#3 Isolated Hydration Adoption (`lui/internal/dom_adoption`, `lui/internal/kernel_hydrate`, `src/lui_hydrate_ffi.mjs`)**: Keeps browser cursor adoption, dirty-control capture, preflighted single-pass attr/style reconciliation, and custom-element foreign-child preservation physically outside mount-only ESM closures.
4. **#4 Single-Owner Query Settlement (`lui/internal/query_settlement`)**: Revokes run identity before callback delivery, isolates throwing live and warm waiters individually, and preserves `None` vs `Error(FetchCancelled)` / `Error(FetchFailed)`.
5. **#5 Centralized Host Policy (`lui/internal/policy`)**: Single source of truth for the 12 direct events (including native per-node `mouseenter`/`mouseleave`), 23 HTML boolean attributes, 5 controlled properties, namespace-aware URL sanitization, HTML escaping, and head link filtering.
6. **#6 Unified Path/Namespace & Testing Seam (`lui/internal/path_ns`, `lui/testing/*`)**: Eliminates duplicate path/namespace logic; `Scene` delegates state to `Story` and HTML/locators to `TestNode`; tests use public `play` seams (`play.mount_with_schedule`, `play.mount_on_host`, logged `play.hydrate`) with zero `lui/internal/runtime` imports.
7. **#7 Transactional SSR Rollback (`SubtreeJournal` in `lui/html/server`)**: Atomic 4-stream checkpoint/rollback (HTML, deferred paths, head stack, state undo log) across normal, headless, and fallback evaluation, distinguishing JSON `null` from missing keys.

---

## Companion Styling Package: `lusx`

`lusx` ([`packages/lusx/`](packages/lusx/README.md)) is an independent companion package in this repository providing StyleX-style compile-time atomic CSS with Tailwind CSS v4 (`tailwindcss@4.3.5`) utilities for `lui`, with **zero dependencies or runtime bytes added to `lui` core or `dist/lui.min.js`**:

- **Pure Gleam atomic core & extraction planner** (`packages/lusx/src/lusx/internal/*`) paired with a thin Rolldown adapter (`packages/lusx/plugin/rolldown.mjs` using built-in `rolldown/utils` `parseSync`) that folds static `lusx.style` / `lusx.inline` / `lusx.part_inline`, lowers dynamic expressions to scoped `var(--x-*)` atoms, and tree-shakes `lusx/s` and `lusx/internal/*` to `0` rendered bytes.
- **Offline single-source Gleam generators** (`dev/lusx_gen.gleam`, `dev/lusx_sync_tw4.gleam`) keeping `lusx/c`, `lusx/s`, and compiler metadata synced with pinned Tailwind v4 `@theme` tokens.
- **Docs & examples:** [`packages/lusx/README.md`](packages/lusx/README.md), [`packages/lusx-ts/README.md`](packages/lusx-ts/README.md), [`docs/lusx-v1-contract.md`](docs/lusx-v1-contract.md), [`docs/lusx-v4-migration.md`](docs/lusx-v4-migration.md), Gleam `lui` example [`examples/lusx/`](examples/lusx/), React example [`examples/lusx-react/`](examples/lusx-react/), `@effect/ui` example [`examples/lusx-effect-ui/`](examples/lusx-effect-ui/), and vanilla TS example [`examples/lusx-vite-ts/`](examples/lusx-vite-ts/).

```sh
pnpm --filter lusx run test       # 38 Gleam tests + 25 Rolldown E2E tests
pnpm --dir examples/lusx run build && pnpm --dir examples/lusx run preview
```

---

## Running Tests & Benchmarks

### Formatting, Strict Build, Distribution Gate, and Tests

```sh
gleam format --check src dev test
gleam build --warnings-as-errors
gleam test
pnpm run build   # runs build:gleam (incl. package-interface.json) + Rolldown + scripts/verify_dist.mjs
```

The test suite runs **159 tests** under `gleeunit` (Node.js JS runtime) across six modules:
- `test/lui_test.gleam` — SSR + hydration over a Node DOM shim (normal, headless, shares/features, slots, lazy deferred adoption, keep-alive, head, error boundaries, router stack)
- `test/headless_ssr_test.gleam` — headless `parts` isolation/composition, `shares`/`reads`/`step.send`, SSR escaping, `TestHost` hydration, `Story`/`Scene`/`Play`
- `test/kernel_runtime_test.gleam` — keyed LIS diffing, `lazy`/`lazy2`, props equality, `on_emit`, slots, `KeepAlive`, `head`, error boundaries, `Command`/`Subscription`/`Mount` engines (migrated completely off `lui/internal/runtime`)
- `test/subsystems_test.gleam` — `query`, `feature`, `route`, `router`, `validation`, `virtualizer`
- `test/review_regressions_test.gleam` — P1/P2 correctness, v3 fast-path, and audit regressions (attribute/URL/head validation, custom-element hydration, native history lineage, blocked-pop reentrant traversal, `LuiExtra` exact `Option(Nil)` semantics, nested `KeepAlive`)
- `test/v020_api_test.gleam` — `0.2.0` API contracts & sign-off P1 regressions (`codec` wire/diagnostics, `PartBuilder`, `query.with_view` & definition isolation & post-callback redaction & tombstone cleanup, `history_traversal`, direct `mouseenter`/`mouseleave` & SVG animation URL policy, `SubtreeJournal` rollback, typed `ReadKey`/`SharedKey`/`FeatureKey` & unregistered feature switch teardown, typed `keep_alive_child*` & same-name/key definition remount, `SubKey`/`DirectKey`/`MountKey` family restarts & simultaneous same-name mount cleanup, provenanced host downcast & uninitialized `play.model` `Result` safety, safe numeric/DOM/history-overflow ingress, fallible selector & URI encoding errors, logged `play.hydrate`)

### Benchmarks

The three benchmark suites live under `benchmark/` and resolve shared JS tooling (`esbuild`, `playwright`, `vite`, `happy-dom`, `react`, `react-dom`) and `@effect/ui` baselines from a sibling `../ui` checkout (`/home/hewel/Codes/ui` by default; override with `EFFECT_UI_ROOT` / `UI_REPO`, or `--ui-repo` on `compare_rows.mjs` / `compare_bundle_size.mjs`).

```sh
# Build Gleam + Rolldown dist/ outputs first (headless and bundle-size drivers do not rebuild inputs)
pnpm run build

# 1. Keyed rows benchmark (timing + V8 heap memory + SSR/hydration vs @effect/ui & React 19)
pnpm run bench:rows

# 2. Headless rows benchmark (8 architectural variants, 1,000 rows vs @effect/ui, aligned production conditions)
pnpm run bench:headless

# 3. Production bundle-size benchmark (Vite 8 / direct Rolldown + dist/ inspection + happy-dom verification)
pnpm run bench:bundle
```

The `pnpm run bench:*` scripts write to git-ignored paths under `benchmark/out/` (`rows.json`, `headless.json`, `bundle_size.json`) so local runs never overwrite the committed `v020_*.json`, `v3_*.json`, `v2_*.json`, or `final_*.json` artifacts. Pass `CHROMIUM=<path>` to override the Chromium binary path.

---

## Benchmark Results & Analysis (`v0.2.0` Production Run)

All `0.2.0` numbers below come directly from the committed `benchmark/results/v020_*.json` artifacts recorded at **`lui@1f06d23`** vs **`@effect/ui@9a74c82`** and **React `19.3.1`**, compared against the historical **`v3`** baseline (`v3_rows.json` / `v3_headless.json` at `lui@28a30d7`; `v3_bundle_size.json` at `lui@b549f24`).

**Summary**: The standalone `dist/lui.min.js` facade is **19.1% smaller gzip** than `v3` (`51,133 → 41,368 B`), while the three measured consumer apps are **8.1%–9.0% larger** than `v3`. Timings are mixed across operations and variants, and no across-the-board speedup or zero-regression claim is supported.

**Measured environment**: Linux x64, Chromium `151.0.7922.34`, Node `v26.13.0`, Gleam `1.19.2`, Effect `4.1.6`, React / ReactDOM `19.3.1`, Vite `8.3.8`, Rolldown `1.4.0`, `target: "es2023"`, `conditions: ["production"]`, `NODE_ENV="production"`, gzip level 9. All Playwright timing and memory values are **5-round medians** in rotating variant order measuring DOM-observable completion (excluding layout and paint; 5 rounds do not establish statistical significance for narrow margins).

### 1. `rows` Benchmark (`v020_rows.json` vs `v3`, `@effect/ui`, & React 19)

**Harness bundle sizes** (`esbuild` production IIFE, `minify: true`, `conditions: ["production"]`, gzip level 9):

| Framework | `v3` Raw / Gzip | `v0.2.0` Raw / Gzip | `v3` → `v0.2.0` Gzip Delta | Relative to `@effect/ui` (`v0.2.0` gzip) |
| --- | ---: | ---: | ---: | ---: |
| **`lui`** | `187,345 B` / `53,580 B` | `210,428 B` / **`58,561 B`** | `+4,981 B` (`+9.3%`) | **0.327× (−67.3%)** |
| React 19 (`19.3.1`) | `227,820 B` / `70,834 B` | `227,820 B` / `70,834 B` | `0 B` | 0.395× (−60.5%) |
| `@effect/ui` | `526,490 B` / `179,239 B` | `526,490 B` / `179,239 B` | `0 B` | 1.000× |

#### Timing (`v0.2.0` ms median across 5 rounds, lower is faster)

| Variant | create1k | replace1k | update10th | select | swap | remove | create10k | append1k | clear1k | `v0.2.0` Geomean | `v3` → `v0.2.0` Geomean |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 7.0 | 9.2 | 2.7 | 2.4 | 2.3 | 2.4 | 67.5 | 8.0 | 0.5 | 4.40 | 4.82 → 4.40 |
| `@effect/ui` `lazy` | 7.0 | 9.8 | 0.9 | 0.7 | 0.6 | 0.7 | 71.0 | **6.4** | **0.4** | 2.46 | 2.28 → 2.46 |
| `@effect/ui` `component` | 7.2 | 10.0 | **0.7** | 0.4 | 0.5 | 0.5 | 69.1 | 6.9 | 2.3 | 2.61 | 2.36 → 2.61 |
| `@effect/ui` `titled` | 6.9 | 9.5 | 0.8 | 0.4 | 0.5 | 0.5 | 70.0 | 6.8 | 2.3 | 2.62 | 2.56 → 2.62 |
| **`lui-plain`** | **6.5** | 9.4 | 3.2 | 2.9 | 3.1 | 2.9 | 82.5 | 8.2 | 2.1 | 5.78 | 4.62 → 5.78 |
| **`lui-lazy`** | 6.6 | **8.2** | 1.0 | **0.3** | **0.4** | **0.4** | **65.3** | 6.9 | 2.1 | **2.38** | 2.17 → 2.38 |
| **`lui-component`** | 8.2 | 10.3 | 1.7 | 1.0 | 1.0 | 1.0 | 78.8 | 8.5 | 2.5 | 3.96 | 3.77 → 3.96 |
| **`lui-titled`** | 8.4 | 9.9 | 1.8 | 0.9 | 1.2 | 1.2 | 81.8 | 8.5 | 2.3 | 4.08 | 3.61 → 4.08 |
| React 19 `react-plain` | 7.4 | 12.9 | 2.9 | 2.7 | 8.3 | 2.8 | 150.5 | 9.0 | 1.9 | 7.08 | 6.65 → 7.08 |
| React 19 `react-component` | 7.7 | 13.8 | 3.2 | 3.2 | 8.6 | 3.2 | 159.6 | 9.7 | 3.0 | 8.03 | 7.70 → 8.03 |
| React 19 `react-memo` | 7.5 | 14.6 | 1.0 | 0.6 | 5.2 | 0.7 | 158.7 | 7.7 | 3.0 | 4.57 | 4.28 → 4.57 |

*(Note: `clear1k` varies between `0.4 ms` and `2.5 ms` across variants/runs depending on Chromium GC/DOM teardown timing, noticeably shifting the 9-operation geometric mean. Unchanged `@effect/ui` and React controls also shifted between runs.)*

#### V8 Heap Memory (`v0.2.0` MiB median after 3× GC, lower is smaller)

| Variant | `ready` | `1k` | `replace` (5×1k) | `cycle` (5×1k + clear) | `v0.2.0` `10k` | `v3` → `v0.2.0` `10k` | Inferred Component Overhead @ 10k |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 2.57 | 4.31 | 4.42 | 2.81 | 18.74 | 18.74 → 18.74 | — |
| `@effect/ui` `lazy` | 2.57 | 4.38 | 4.53 | 2.83 | 19.56 | 19.57 → 19.56 | — |
| `@effect/ui` `component` | 2.57 | 4.61 | 4.70 | 2.88 | 21.05 | 21.05 → 21.05 | `242 B/row` |
| `@effect/ui` `titled` | 2.60 | 4.64 | 4.78 | 2.98 | 21.14 | 21.14 → 21.14 | — |
| **`lui-plain`** | **1.61** | **3.16** | **3.35** | **2.10** | **14.46** | 14.34 → 14.46 | — |
| **`lui-lazy`** | **1.61** | **3.21** | **3.39** | **2.10** | **14.92** | 14.80 → 14.92 | — |
| **`lui-component`** | 1.62 | **3.39** | **3.62** | **2.25** | **15.89** | 15.70 → 15.89 | **`151 B/row`** (`v3`: `142`) |
| **`lui-titled`** | 1.63 | **3.41** | **3.64** | **2.29** | **15.93** | 15.74 → 15.93 | — |
| React 19 `react-plain` | 1.61 | 3.67 | 4.75 | 2.96 | 19.38 | 19.38 → 19.38 | — |
| React 19 `react-component` | 1.61 | 3.81 | 4.38 | 2.45 | 20.73 | 20.73 → 20.73 | **`141 B/row`** |
| React 19 `react-memo` | 1.61 | 3.81 | 4.39 | 2.45 | 20.74 | 20.74 → 20.74 | `142 B/row` |

*(Inferred component overhead is `(median 10k component V8 heap − median 10k plain V8 heap) / 10,000`; it is a workload-level V8 JS heap difference, not an isolated object size or process RSS measurement.)*

#### SSR & Hydration (1,000 rows, `v0.2.0` ms median, lower is faster)

| Variant | `render` (warm) | `v3` → `v0.2.0` `render` | `firstHydrate` (cold) | `hydrate` (warm) | `v3` → `v0.2.0` `hydrate` |
| --- | ---: | ---: | ---: | ---: | ---: |
| `@effect/ui` `plain` | 4.1 | 3.9 → 4.1 | 18.3 | **6.5** | 6.5 → 6.5 |
| `@effect/ui` `lazy` | 4.4 | 4.1 → 4.4 | **17.3** | 6.7 | 6.5 → 6.7 |
| `@effect/ui` `component` | 5.7 | 5.0 → 5.7 | 25.7 | 11.2 | 10.2 → 11.2 |
| `@effect/ui` `titled` | 5.5 | 5.3 → 5.5 | 29.8 | 10.9 | 10.1 → 10.9 |
| **`lui-plain`** | **3.1** | 2.6 → 3.1 | 25.5 | 9.6 | 8.3 → 9.6 |
| **`lui-lazy`** | **4.2** | 3.3 → 4.2 | 24.5 | 9.1 | 7.9 → 9.1 |
| **`lui-component`** | **4.2** | 3.7 → 4.2 | 28.3 | 11.2 | 9.7 → 11.2 |
| **`lui-titled`** | **3.9** | 3.6 → 3.9 | **29.7** | 11.5 | 10.0 → 11.5 |

*(Workload note: in `0.2.0`, `dev/lui/bench/rows_bench.gleam` serializes `{id,label}` JSON objects through `lui/codec` with a record decoder and strict wire validation rather than `v3`'s flat tuple-array codec, and `lui` executes `JSON.parse` inside the timed `hydrateTable` window while `@effect/ui` parses JSON before `performance.now()`.)*

### 2. `headless-rows` Benchmark (`v020_headless.json`, 1,000 Rows, 8 Variants)

- **Harness bundle sizes (`esbuild` production IIFE, gzip level 9)**:
  - `lui`: **`219,301 B`** raw / **`60,837 B`** gzip (`v3`: `197,592 B` / `56,299 B`, `+8.1%` gzip)
  - `@effect/ui`: `526,459 B` raw / `178,810 B` gzip
  - Relative (`lui` vs `@effect/ui`): **`0.340×` (−66.0% gzip)**

All 16 variants recorded `0/0` hops (`maxMountHops = 0`, `maxUpdateHops = 0`) across the measured windows. Values are 5-round medians in **ms** (`lui` / `@effect/ui`; in this run `lui` wins **5/8 mounts** and **5/8 hydrations**):

| Variant | `mount` (lui / eui) | `hydrate` (lui / eui) | `toggle` (lui / eui) | `reverse` (lui / eui) | `click` (lui / eui) | `touch` (lui / eui) | `open` (lui / eui) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `plain` | **4.6** / 4.8 | 8.0 / **4.5** | **1.0** / 1.7 | 1.8 / **1.7** | **0.9** / 1.1 | — | — |
| `normal` | **7.2** / 7.3 | 9.9 / **9.7** | 0.2 / 0.2 | 1.1 / **0.7** | 0.0 / 0.0 | — | — |
| `headless` | 9.2 / **7.3** | **9.8** / 11.0 | **1.3** / 3.1 | **2.1** / 3.7 | 0.0 / 0.0 | — | — |
| `wrapped` | 11.3 / **9.0** | **12.1** / 18.8 | 0.3 / **0.1** | 1.0 / **0.7** | 0.0 / 0.0 | — | — |
| `owner-headless` | **8.4** / 9.4 | **10.3** / 10.8 | **1.2** / 4.0 | **2.1** / 3.4 | 0.0 / 0.0 | **1.0** / 2.7 | **1.0** / 2.7 |
| `owner-wrapped` | 10.7 / **9.4** | **11.8** / 16.6 | 0.2 / 0.2 | 1.1 / **0.7** | 0.0 / 0.0 | 0.1 / 0.1 | 0.1 / 0.1 |
| `owner-boundary` | **7.7** / 11.4 | 9.9 / **9.2** | **1.9** / 4.0 | **2.2** / 3.6 | 0.0 / 0.0 | 0.0 / 0.0 | 0.0 / 0.0 |
| `owner-readers` | **9.8** / 13.3 | **12.4** / 14.3 | 0.1 / 0.1 | 1.1 / **0.7** | 0.0 / 0.0 | 0.1 / 0.1 | **2.4** / 4.2 |

*(Workload & timing notes: `dev/lui/bench/headless_rows_bench.gleam` exercises `lui/part`'s `PartBuilder` in `0.2.0`; none of `lui`'s 8 variants attach `with_state_codec` during hydration whereas `@effect/ui` serializes/restores app and child state. A reported `0.0 ms` reflects Chromium's `0.1 ms` `performance.now()` resolution, not proof of zero cost.)*

### 3. `bundle-size` Benchmark & Rolldown `dist/` Outputs (`v020_bundle_size.json`, Gzip Level 9)

All 6 `lui` consumer builds (3 Vite 8 + 3 direct Rolldown) passed identical `happy-dom` DOM verification assertions. Note that consumer apps import compiled Gleam modules directly (`benchmark/bundle-size/*.mjs`), whereas `scripts/verify_dist.mjs` separately gates the physical native-ESM closures and public exports of `dist/`.

| App | `lui` Vite (`v3` → `v0.2.0` Gzip) | `lui` Direct Rolldown (`v0.2.0` Raw / Gzip) | `@effect/ui` Vite Total (Raw / Gzip) | `@effect/ui` Added Gzip (over `26,780 B` Effect) | Same-Bundler Vite Total vs `@effect/ui` |
| --- | ---: | ---: | ---: | ---: | ---: |
| `counter` | `33,448` → **`36,468 B`** (`+9.0%`) | `135,751 B` / `36,001 B` | `180,751 B` / `61,782 B` | `35,002 B` | **−41.0%** (`0.590×`) |
| `features` | `37,416` → **`40,518 B`** (`+8.3%`) | `150,018 B` / `40,233 B` | `190,168 B` / `65,196 B` | `38,416 B` | **−37.9%** (`0.621×`) |
| `routing` | `53,096` → **`57,396 B`** (`+8.1%`) | `212,900 B` / `57,075 B` | `363,560 B` / `124,759 B` (2 chunks) | `97,979 B` | **−54.0%** (`0.460×`) |

- **Total vs marginal comparison**: On same-bundler Vite totals, `lui` is **41.0%, 37.9%, and 54.0% smaller** than `@effect/ui`. If the **`26,780 B`** `effect@4.1.6` runtime baseline is already on the page, `@effect/ui`'s marginal increments for `counter` (`35,002 B`) and `features` (`38,416 B`) are slightly smaller than `lui`'s standalone totals (`36,468 B` / `40,518 B`), while `routing` remains much smaller in `lui` (`57,396 B` vs `97,979 B` marginal). Note also that `routing` compares inline/plain navigation in `lui` (`1` chunk) with `@effect/ui-kit` navigation and a dynamically split `PeoplePage` (`2` chunks).

#### Library `dist/` Outputs (`v020_bundle_size.json`, Rolldown `1.4.0`, Gzip Level 9)

| Artifact / Native-ESM Closure | Files | Raw Bytes | Gzip Bytes | Isolation & Notes |
| --- | :---: | ---: | ---: | --- |
| `dist/lui.min.js` (standalone root facade) | 1 | `156,628 B` | **`41,368 B`** | **−19.1%** vs `v3` (`51,133 B`); minified ESM facade, zero hydration/decode/server/route |
| `dist/lui.js` physical ESM closure | 17 | `764,042 B` | `145,254 B` | Unminified split ESM; zero `server`, `route`, `codec`/`decode`, `dom_adoption`, `kernel_hydrate` |
| `dist/browser_host.js` physical ESM closure | 17 | `756,610 B` | `143,436 B` | Unminified split ESM; zero `server`, `route`, `codec`/`decode`, `dom_adoption`, `kernel_hydrate` |
| `dist/server.js` physical ESM closure | 19 | `500,536 B` | `105,558 B` | Unminified split ESM; **zero browser DOM / `lui_dom_ffi` / `lui_hydrate_ffi` / `kernel`** |
| `dist/testing.js` physical ESM closure | 29 | `943,258 B` | `189,464 B` | Unminified split ESM (`play`, `scene`, `story`, `test_host`; DOM-free) |
| Multi-entry `dist/` sum (27 entries + 29 chunks) | 56 | `1,296,471 B` | `266,010 B` | Sum of individually compressed unminified files across all 27 public subpaths (not a download size) |
| Full `dist/` directory sum (multi-entry + `lui.min.js`) | 57 | `1,453,099 B` | `307,378 B` | Sum across both alternative distribution outputs (not a download size) |

### Methodological Caveats & Runtime Notes

1. **Five-round DOM-completion medians**: Playwright timings measure DOM-observable completion (excluding layout/paint), `0/0` hops applies to the measured windows (not every setup/lifecycle operation), and `0.0 ms` reflects Chromium's `0.1 ms` timer resolution rather than zero cost.
2. **Workload asymmetries**: `headless-rows` `lui` reruns `init` without state codecs while `@effect/ui` serializes/restores app and child state; `rows` includes `JSON.parse` inside `lui`'s timed hydration window and outside `@effect/ui`'s; `routing` compares inline/plain navigation against `@effect/ui-kit` navigation + split page.
3. **Namespaces & head attributes**: `attribute.Namespace` tracks HTML and SVG (including `<foreignObject>` HTML re-entry and nested `<svg>`); MathML is not tracked. Use one consistent casing per `<html>`/`<body>` `data-*` head attribute.
4. **Direct events (`mouseenter` / `mouseleave`)**: Direct events attach native per-element listeners rather than container delegation; see [`DESIGN.md`](DESIGN.md) for the exact `mouseenter` / `mouseleave` hierarchy and `TestHost`/`Scene` behavior.
5. **Runtime & test environment tradeoffs**: `lui` targets JavaScript only; `StateCodec` is opt-in per component; `EventPayload` exposes structured plain data rather than raw DOM `Event` objects; `lui/html/subscription`'s legacy `push_state`/`replace_state`/`on_popstate` helpers bypass `lui/router` history stamps and must not be mixed with a live `Router`; the 159 `gleeunit` tests run against a Node DOM/history shim (`test/dom_shim_ffi.mjs`), while Chromium covers the benchmark harnesses.
