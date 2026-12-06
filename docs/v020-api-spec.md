# `lui 0.2.0` Public API & Deep-Module Architecture Specification (FROZEN)

> **Status:** FROZEN for Phase 2 parallel execution (3 strictly disjoint tracks, zero file overlap).
> **Authors:** Joint architecture & API freeze by Antigravity + GPT Astra (`openai-codex/gpt-6.2-astra`, `xhigh`).
> **Baseline Commit:** `bd900d7` (`gleam 1.19.2`, `target = "javascript"`, `gleam_stdlib 1.3.0`, `gleam_json 3.1.0`).
> **Normative References:** [`docs/gleam-reference.md`](./gleam-reference.md), [`docs/optimization-audit.md`](./optimization-audit.md), and the Architecture Review (Candidates #1–#7 accepted, #8 deferred).

---

## 1. Pre-Check Findings & Environmental Ground Truth

All pre-checks were verified directly against `gleam 1.19.2` before freezing this spec:

1. **`gleam_json v3.1.0` installs and compiles cleanly** (`gleam add gleam_json` resolves `>= 3.1.0 and < 4.0.0`, compiles in 0.02s).
   - Verified in `gleam_json_ffi.mjs`: on the JavaScript target, `gleam/json.Json` is a native JS JSON value (`Object.fromEntries`, plain JS array, primitive, `null`; `to_string` is `JSON.stringify`). `gleam/dynamic/decode.Decoder(a)` operates directly on parsed JS JSON `Dynamic` — **zero double `JSON.parse` / `JSON.stringify`** when embedding in SSR state envelopes or Query v2 snapshots.
   - Verified in `gleam_stdlib/gleam/dynamic/decode.mjs`:
     - `decode.int` uses `Number.isInteger(x)` (accepts `Number.MAX_SAFE_INTEGER + 1`) and `decode.float` uses `typeof x === "number"` (accepts `NaN`/`Infinity`). Therefore `codec.int()` and `codec.float()` enforce `Number.isSafeInteger` and `Number.isFinite` directly.
     - **Critical tree-shaking finding:** `decode.mjs` contains 3 unannotated top-level class instantiations (`Lookup$Missing$const = new Missing()`, `InvalidIndex`, `InvalidKey`). Therefore **no mount-only module (`component`, `runtime`, `kernel`, `browser_host`, `lui`) may have a JS value import of `lui/codec.mjs`**.
2. **`dev/` compilation & formatting verified:**
   - `dev/lui/bench/*.gleam` compiles to `build/dev/javascript/lui/lui/bench/*.mjs` (identical output path to `src/lui/bench/*.gleam` — all `benchmark/` import paths stay valid unchanged).
   - Companion `.mjs` files placed in `dev/lui/bench/` (e.g., `dev/lui/bench/bench_ffi.mjs`) are copied automatically to `build/dev/javascript/lui/lui/bench/`.
   - `gleam format --check src dev test` exits `0`.
3. **Gleam 1.19.2 `@internal` + nullary discriminant codegen verified:**
   - `@internal pub type NodeKind` + `@internal pub fn node_kind(n: Node(msg)) -> NodeKind` compiles with zero warnings under `gleam build --warnings-as-errors` and `internal_modules = ["lui/internal", "lui/internal/*"]`.
   - Nullary `NodeKind` constructors emit module-level `$const` singletons (zero allocation on `node_kind(n)`), and field projections emit a single `instanceof` + field read (zero wrapper allocation on `view.Node(msg)`).
4. **Unowned Phase 2 modules verified safe:**
   - `src/lui/command.gleam`, `src/lui/subscription.gleam`, `src/lui/mount.gleam`, `src/lui/html/subscription.gleam`, `src/lui/validation.gleam`, and `src/lui/virtualizer.gleam` do NOT construct or pattern-match `view.Node`, `Component`, `Logic`, `MountOptions`, `MountedRoot`, `ServerOptions`, or `HydrateOptions`.
   - **Sealing scope note:** `src/lui/mount.gleam:14–36` (`MountRunner`, `Mount`) and `src/lui/subscription.gleam:25–40` (`Sub`, `DirectSub`) are outside Phase 2's file ownership list and retain transparent `Erased` fields during Phase 2; they are explicitly tracked for trivial Phase 3 sealing (0 tests construct them directly).

---

## 2. Accepted Architecture Deepening Candidates (#1–#7) & Constraints

Distilled from `/tmp/architecture-review-20261206-182752.html`:

| # | Candidate | Rating | Track | New / Target Module(s) | Hard Constraints (Non-Negotiable) |
|---|---|---|---|---|---|
| **#1** | **Deepen native history traversal** (Top Rec) | Strong | 2A | `src/lui/internal/history_traversal.gleam`, `src/lui/router.gleam` | Keep native traversal asynchronous; **NEVER** add a shadow URL array; route all `browser_*` helpers through `HistoryPort` / `Router`. |
| **#2** | **Hide `Instance` storage behind one internal module** | Strong | 2B | `src/lui/internal/instance.gleam`, `kernel`, `runtime`, `{keep_alive,share,cmd,sub}_engine` | Preserve lazy `LuiExtra`, hidden `ABSENT` sentinel (`Some(Nil)` vs `None`), unboxed hot reads (`last_parts_unchecked`), and acyclic imports (`instance` imports ONLY `gleam/option` + `internal/ffi`). Delete 4× duplicated bitmasks and 34+ duplicated `@external inst_*`. |
| **#3** | **Consolidate DOM adoption & preservation rules** | Strong | 2B | `src/lui/internal/dom_adoption.gleam`, `browser_host`, `hydrate`, `kernel`, `runtime`, `lui_dom_ffi.mjs` | Replace 4-tuple `make_browser_adoption` with one `AdoptionAdapter(h)` beside `Host`. Keep unboxed browser cursor (parent-as-end sentinel), write-free fast-path decline, custom-element light-DOM preservation across hydrate/patch/dispose, and **100% exclusion from `mount_with` bundles**. |
| **#4** | **Give query settlement one owner** | Strong | 2A | `src/lui/internal/query_settlement.gleam`, `src/lui/query.gleam` | Share one run-identity, cancel-before-callback, and single guarded terminal delivery/throw policy across warm hits and live fetches. Preserve distinct command cancellation outcomes (`fetch_command` -> `None`, `fallible_fetch_command` -> `Error(FetchCancelled)`). |
| **#5** | **Unify host-neutral HTML, event, and head policy** | Worth exploring | 2B (+2C) | `src/lui/internal/policy.gleam`, `internal/attribute.gleam`, `lui_ffi.mjs`, `lui_dom_ffi.mjs`, `kernel`, `head`, `server`, `renderer`, `test_host`, `scene` | Single source of truth for direct events (12), HTML boolean attrs (23), controlled props (5), namespace-aware URL policy (remove `renderer.is_blocked_url_attr` hardcoding `Svg`!), HTML escaping, and head sanitization (including `on*` rejection). Keep JS-backed validators, O(1) `mounted_live == 0` release skips, and zero-alloc live events. |
| **#6a** | **Extract kernel pure leaf helpers** | Worth exploring | 2B (+2C) | `src/lui/internal/path_ns.gleam`, `kernel`, `server`, `story`, `scene` | Move the 7 pure path/namespace helpers from `kernel.gleam:690–752` so `server`, `story`, and `scene` drop their 6.3k-LOC `kernel` import edge. |
| **#6b** | **Collapse test-harness duplication + `Host` hydration seam** | Worth exploring | 2C (+2B) | `src/lui/testing/{test_host,story,scene,play}.gleam`, `renderer`, `hydrate` | Share ONE `TestNode` DOM/locator/serializer engine across `test_host`, `scene`, and `play` (delete `scene`'s `FlatNode` serializer/locator & duplicated runner). Expose `renderer.HydrationHost(h)` + `hydrate.hydrate_on_host` + `play.hydrate` so tests stop importing `lui/internal/runtime`. Keep `test/dom_shim_ffi.mjs` narrow. |
| **#7** | **Deepen SSR subtree rollback** | Worth exploring | 2B | Private `SubtreeJournal` in `src/lui/html/server.gleam` | Own all 4 streams (`buf`, `deferred`, `head_stack`, `state_journal` unwind) with in-place `vec_truncate`; never allocate per-subtree buffer copies; eliminate 4-int positional checkpoints across all 3 callers. |

**Explicitly Left Alone (Do NOT Modify):**
- **Defer #8** (per-document head localization — speculative).
- **Keep keyed LIS reconciler** intact in `src/lui/internal/kernel.gleam`.
- **Keep thin JS-backed `src/lui/internal/attribute.gleam`** intact (do not port validators to pure Gleam).
- **Keep global `*_engine` registration pattern** intact for Rolldown tree-shaking.

---

## 3. Strictly Disjoint Phase 2 File Ownership (ZERO Overlap)

| Track | Exclusively Owned Files | Forbidden |
|---|---|---|
| **Track 2A — GPT Sol (`openai-codex/gpt-6.2-sol`, `high`)** | `src/lui/codec.gleam` (NEW), `src/lui/part.gleam` (NEW), `src/lui/internal/history_traversal.gleam` (NEW), `src/lui/internal/query_settlement.gleam` (NEW), `src/lui/query.gleam`, `src/lui/route.gleam`, `src/lui/router.gleam`, `src/lui/feature.gleam` | All Track 2B/2C/unowned/`test/` files. Do NOT run `gleam build`/`gleam test` during parallel Phase 2. |
| **Track 2B — Core Engineer** | `src/lui/internal/path_ns.gleam` (NEW), `src/lui/internal/policy.gleam` (NEW), `src/lui/internal/instance.gleam` (NEW), `src/lui/internal/dom_adoption.gleam` (NEW), `src/lui/internal/attribute.gleam`, `src/lui/step.gleam`, `src/lui/view.gleam`, `src/lui/component.gleam`, `src/lui/head.gleam`, `src/lui/html.gleam`, `src/lui/renderer.gleam`, `src/lui/html/server.gleam`, `src/lui/html/hydrate.gleam`, `src/lui/html/browser_host.gleam`, `src/lui/internal/ffi.gleam`, `src/lui/internal/kernel.gleam`, `src/lui/internal/runtime.gleam`, `src/lui/internal/share_engine.gleam`, `src/lui/internal/keep_alive_engine.gleam`, `src/lui/internal/cmd_engine.gleam`, `src/lui/internal/sub_engine.gleam`, `src/lui/internal/mount_engine.gleam`, `src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`, `src/lui.gleam` | All Track 2A/2C/unowned/`test/` files. Do NOT run `gleam build`/`gleam test` during parallel Phase 2. |
| **Track 2C — Testing, Hygiene & `dev/` Engineer** | `src/lui/testing/test_host.gleam`, `src/lui/testing/story.gleam`, `src/lui/testing/scene.gleam`, `src/lui/testing/play.gleam`, migrate `src/lui/bench/*.gleam` → `dev/lui/bench/*.gleam` (+ `dev/lui/bench/bench_ffi.mjs` if needed; delete `src/lui/bench/`), `gleam.toml`, `package.json`, `rolldown.config.mjs` | All Track 2A/2B/unowned/`test/` files. Do NOT run `gleam build`/`gleam test` during parallel Phase 2. |
| **Phase 3 Integration (Post-Merge)** | `manifest.toml` (resolved via `gleam build`), `test/*.gleam`, `test/dom_shim_ffi.mjs`, `README.md`, optional sealing of `src/lui/mount.gleam` & `src/lui/subscription.gleam`, build/test/bundle/benchmark gates | Runs only after Tracks 2A + 2B + 2C land cleanly. |

---

## 4. Frozen Cross-Track Seams (Exact Gleam Signatures)

Every signature below is an exact compiler contract across track boundaries. **No track may alter parameter order, label names, or return types on any seam.**

### 4.1 Seam A: Track 2A → Track 2B & Track 2C (`lui/codec`, `lui/feature`, `lui/query`, `lui/router`, `lui/part`)

```gleam
// === src/lui/codec.gleam (Track 2A owns; 2B/2C consume) ===
pub opaque type Codec(a)

pub type CodecPhase {
  Encode
  Decode
}

pub type CodecDiagnostic {
  CodecDiagnostic(target: String, phase: CodecPhase, message: String)
}

pub fn int() -> Codec(Int)
pub fn string() -> Codec(String)
pub fn float() -> Codec(Float)
pub fn bool() -> Codec(Bool)
pub fn list(item: Codec(a)) -> Codec(List(a))
pub fn option(inner: Codec(a)) -> Codec(Option(a))
pub fn json(
  encode encode: fn(a) -> json.Json,
  decode decoder: decode.Decoder(a),
) -> Codec(a)

pub fn to_json(codec: Codec(a), value: a) -> Result(json.Json, String)
pub fn from_dynamic(codec: Codec(a), value: Dynamic) -> Result(a, String)
pub fn to_json_string(codec: Codec(a), value: a) -> Result(String, String)
pub fn from_json_string(codec: Codec(a), raw: String) -> Result(a, String)

// === src/lui/feature.gleam (Track 2A owns; 2B/2C consume) ===
pub opaque type FeatureKey(props, event)
pub opaque type FeatureRegistry

pub fn define(name: String) -> FeatureKey(props, event)
pub fn id(key: FeatureKey(props, event)) -> String       // unique per-call runtime ID
pub fn name(key: FeatureKey(props, event)) -> String     // human & SSR path name
pub fn shared_key() -> step.ReadKey(FeatureRegistry)     // monomorphic singleton key

// === src/lui/query.gleam (Track 2A owns; 2B/2C consume) ===
pub fn client_key() -> step.ReadKey(QueryClient)         // monomorphic singleton key

// === src/lui/router.gleam (Track 2A owns; 2B/2C consume) ===
pub fn shared_key(name: String) -> step.ReadKey(Router(a)) // fresh unique ID per call!
```

**Mount-Only Zero-Leakage Rule (CRITICAL):**
- `component.gleam`, `kernel.gleam`, `runtime.gleam`, `browser_host.gleam`, and `lui.gleam` MUST ONLY import `lui/codec.{type Codec, type CodecDiagnostic}` **type-only** (ZERO value imports from `lui/codec`, `gleam/json`, or `gleam/dynamic/decode`).
- Only `server.gleam` (SSR), `hydrate.gleam` (hydration), `query.gleam` (query persistence), and `play.gleam` (`play.snapshot`) import value functions from `lui/codec`.

---

### 4.2 Seam B: Track 2B → Track 2A (`lui/internal/ffi`, `lui/step`, `lui/view`, `lui/component`, `lui/renderer`, `lui_dom_ffi.mjs`)

```gleam
// === src/lui/internal/ffi.gleam & src/lui_ffi.mjs (Track 2B owns; 2A consumes) ===
// All existing retained FFI helpers consumed by 2A (Erased, Ref, MutMap, Vec, next_uid,
// now_ms, new_ref/get_ref/set_ref, map_*, try_call, try_finally, object_identity_token,
// encode_uri_component, decode_uri_component, is_blocked_url, escape_json_for_script,
// encode_query_snapshot, decode_query_snapshot, decode_json_int, decode_json_float,
// decode_json_string, decode_json_bool, json_parse, json_stringify) PLUS NEW:

// Validates that a parsed/produced JS value is a strict acyclic JSON wire graph
// (primitives incl. null, finite numbers, dense arrays, plain/null-proto data objects;
// rejects cycles, undefined, functions, symbols, bigints, getters/setters, non-plain instances).
@external(javascript, "../../lui_ffi.mjs", "is_json_wire")
pub fn is_json_wire(value: Dynamic) -> Bool

// Strict safe-integer check (Number.isSafeInteger) and finite number check (Number.isFinite)
@external(javascript, "../../lui_ffi.mjs", "is_safe_int")
pub fn is_safe_int(value: Int) -> Bool

@external(javascript, "../../lui_ffi.mjs", "is_finite_float")
pub fn is_finite_float(value: Float) -> Bool

// Monomorphic package-instance lazy-once singleton slots (NO generic string-to-key cache!)
@external(javascript, "../../lui_ffi.mjs", "feature_registry_key_once")
pub fn feature_registry_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "query_client_key_once")
pub fn query_client_key_once(make: fn() -> a) -> a

// === src/lui_dom_ffi.mjs (Track 2B owns; 2A's router.gleam binds directly) ===
// Retain existing 6 native history exports unchanged:
//   history_open, history_current, history_push, history_replace, history_go, history_listen

// === src/lui/step.gleam (Track 2B owns; 2A consumes) ===
pub opaque type ReadKey(value)
pub opaque type SharedKey(value, owner_msg)

pub fn read_key(name: String) -> ReadKey(value)
pub fn shared_key(name: String) -> SharedKey(value, owner_msg)
pub fn to_read_key(key: SharedKey(value, owner_msg)) -> ReadKey(value)
pub fn read_key_name(key: ReadKey(value)) -> String
pub fn shared_key_name(key: SharedKey(value, owner_msg)) -> String

@internal
pub fn read_key_id(key: ReadKey(value)) -> String
@internal
pub fn shared_key_id(key: SharedKey(value, owner_msg)) -> String

// === src/lui/view.gleam (Track 2B owns; 2A consumes) ===
pub opaque type Node(msg)
pub opaque type Part
pub opaque type EventHandler(msg)
pub opaque type ViewContext(msg)

pub fn on(
  event: String,
  options: EventOptions,
  handler: fn(EventPayload) -> Option(msg),
) -> EventHandler(msg)

pub fn static_handler(
  event: String,
  options: EventOptions,
  message: msg,
) -> EventHandler(msg)

pub fn empty() -> Node(msg)
pub fn slot(name: String) -> Node(msg)
pub fn default_event_options() -> EventOptions
pub fn with_attr(node: Node(msg), name: String, value: String) -> Node(msg)
pub fn with_event(node: Node(msg), handler: EventHandler(msg)) -> Node(msg)
pub fn keep_alive(key: String, child: Node(msg)) -> Node(msg)
pub fn keep_alive_when(key: String, keep: fn(String) -> Bool, child: Node(msg)) -> Node(msg)
pub fn read(ctx: ViewContext(msg), key: step.ReadKey(value)) -> Option(value)
pub fn read_or(ctx: ViewContext(msg), key: step.ReadKey(value), default: value) -> value

// === src/lui/component.gleam (Track 2B owns; 2A consumes) ===
pub opaque type Logic(props, model, msg, event)
pub opaque type Component(props, model, msg, event)
pub opaque type HeadlessComponent(props, model, msg, event, parts)
pub opaque type LazyComponent(props, model, msg, event)
pub opaque type ChildOptions(parent_msg, child_event)
pub opaque type PartContext(msg)

pub type Observer {
  Observer(
    key: String,
    revision: Int,
    current_revision: fn() -> Int,
    subscribe: fn(fn() -> Nil) -> fn() -> Nil,
  )
}

pub fn new(
  name name: String,
  init init: fn(props) -> step.Step(model, msg, event),
  update update: fn(model, msg, props) -> step.Step(model, msg, event),
  view view: fn(view.ViewContext(msg), model, props) -> view.Node(msg),
) -> Component(props, model, msg, event)

pub fn logic(
  name name: String,
  init init: fn(props) -> step.Step(model, msg, event),
  update update: fn(UpdateContext(props), model, msg) -> step.Step(model, msg, event),
) -> Logic(props, model, msg, event)

pub fn with_view(
  logic: Logic(props, model, msg, event),
  view: fn(view.ViewContext(msg), model, props) -> view.Node(msg),
) -> Component(props, model, msg, event)

pub fn with_observer(
  logic: Logic(props, model, msg, event),
  make: fn(model, props) -> Observer,
) -> Logic(props, model, msg, event)

pub fn with_read_optional(
  logic: Logic(props, model, msg, event),
  key: step.ReadKey(value),
) -> Logic(props, model, msg, event)

pub fn with_shares_readonly(
  logic: Logic(props, model, msg, event),
  key: step.ReadKey(value),
  compute: fn(model, props) -> value,
) -> Logic(props, model, msg, event)

pub fn lazy_load(
  name: String,
  loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) -> Nil,
) -> LazyComponent(props, model, msg, event)
pub fn preload(lazy_comp: LazyComponent(props, model, msg, event)) -> Nil

pub fn child_options(key: String) -> ChildOptions(parent_msg, child_event)
pub fn on_child_event(
  opts: ChildOptions(parent_msg, child_event),
  map: fn(child_event) -> parent_msg,
) -> ChildOptions(parent_msg, child_event)
pub fn on_child_event_maybe(
  opts: ChildOptions(parent_msg, child_event),
  map: fn(child_event) -> Option(parent_msg),
) -> ChildOptions(parent_msg, child_event)
pub fn with_fallback(
  opts: ChildOptions(parent_msg, child_event),
  fallback: fn(String) -> view.Node(parent_msg),
) -> ChildOptions(parent_msg, child_event)
pub fn with_loading(
  opts: ChildOptions(parent_msg, child_event),
  loading: fn() -> view.Node(parent_msg),
) -> ChildOptions(parent_msg, child_event)

pub fn enhance_full(
  ctx: PartContext(msg),
  class_name: String,
  attrs: List(view.Attr),
  styles: List(#(String, String)),
  events: List(view.EventHandler(msg)),
  mounts: List(mount.Mount(msg)),
) -> view.Part

// Package-internal bridges for lui/feature (never import lui/feature in component/renderer!):
@internal
pub fn provided_child(
  contract_name: String,
  token: Int,
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> view.Node(parent_msg)

@internal
pub fn provided_lazy_child(
  contract_name: String,
  token: Int,
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> view.Node(parent_msg)

@internal
pub fn feature_child(
  feature_id: String,
  contract_name: String,
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> view.Node(parent_msg)

@internal
pub fn loading_or_empty(opts: ChildOptions(parent_msg, child_event)) -> view.Node(parent_msg)

// === src/lui/renderer.gleam (Track 2B owns; 2A consumes) ===
pub opaque type MountOptions

// Composes NEW callback then PREVIOUS callback (never overwrites!)
pub fn add_on_invalidate(
  opts: MountOptions,
  on_invalidate: fn(List(String)) -> Nil,
) -> MountOptions

// Package-internal feature map setter (replaces by exact feature_id)
@internal
pub fn put_feature(
  opts: MountOptions,
  feature_id: String,
  comp: ffi.Erased,
) -> MountOptions
```

---

### 4.3 Seam C: Track 2B → Track 2C (`path_ns`, `policy`, `view`, `component`, `step`, `renderer`, `hydrate`, `runtime`)

```gleam
// === src/lui/internal/path_ns.gleam (Track 2B owns; 2C's story/scene/test_host consume) ===
pub fn same_namespace(a: attribute.Namespace, b: attribute.Namespace) -> Bool
pub fn resolve_element_namespace(parent_ns: attribute.Namespace, tag: String) -> attribute.Namespace
pub fn child_namespace_for(el_ns: attribute.Namespace, tag: String) -> attribute.Namespace
pub fn is_html_custom_element(ns: attribute.Namespace, tag: String) -> Bool
pub fn escape_segment(segment: String) -> String
pub fn child_segment(name: String, key: String) -> String
pub fn slot_path_prefix(receiver_path: String, slot_name: String) -> String

// === src/lui/internal/policy.gleam (Track 2B owns; 2C's test_host/scene consume) ===
pub fn is_direct_event(name: String) -> Bool
pub fn is_html_boolean_attr(name: String) -> Bool
pub fn is_controlled_prop(name: String) -> Bool
pub fn blocked_url_attr(ns: attribute.Namespace, name: String, value: String) -> Bool
pub fn escape_text(raw: String) -> String
pub fn escape_attr(raw: String) -> String
pub fn allow_head_link_attr(name: String, value: String) -> Bool
pub fn allow_head_data_attr(name: String) -> Bool
pub fn escape_script_json(json_str: String) -> String

// === src/lui/view.gleam (@internal zero-alloc projections for kernel, server, scene) ===
@internal
pub type NodeKind {
  ElementKind
  TextKind
  FragmentKind
  LazyKind
  ChildKindNode
  HeadlessKind
  SlotKind
  KeepAliveKind
  EmptyKind
}

@internal pub fn node_kind(node: Node(msg)) -> NodeKind
@internal pub fn element_tag(node: Node(msg)) -> String
@internal pub fn element_key(node: Node(msg)) -> Option(String)
@internal pub fn element_class(node: Node(msg)) -> String
@internal pub fn element_attrs(node: Node(msg)) -> List(Attr)
@internal pub fn element_styles(node: Node(msg)) -> List(#(String, String))
@internal pub fn element_events(node: Node(msg)) -> List(EventHandler(msg))
@internal pub fn element_mounts(node: Node(msg)) -> List(MountHook(msg))
@internal pub fn element_children(node: Node(msg)) -> List(Node(msg))
@internal pub fn text_content(node: Node(msg)) -> String
@internal pub fn fragment_nodes(node: Node(msg)) -> List(Node(msg))
@internal pub fn lazy_render(node: Node(msg)) -> fn() -> Node(msg)
@internal pub fn child_spec(node: Node(msg)) -> ChildSpec(msg)
@internal pub fn headless_spec(node: Node(msg)) -> HeadlessSpec(msg)
@internal pub fn slot_name(node: Node(msg)) -> String
@internal pub fn kept_child(node: Node(msg)) -> Node(msg)
@internal pub fn child_name(spec: ChildSpec(msg)) -> String
@internal pub fn child_key(spec: ChildSpec(msg)) -> String
@internal pub fn headless_name(spec: HeadlessSpec(msg)) -> String
@internal pub fn headless_key(spec: HeadlessSpec(msg)) -> String

// Package-internal unbound event inspection for lui/testing/scene:
@internal pub fn event_name(handler: EventHandler(msg)) -> String
@internal pub fn event_options(handler: EventHandler(msg)) -> EventOptions
@internal pub fn scene_message(handler: EventHandler(msg), payload: EventPayload) -> Option(msg)

// Package-internal ViewContext factory for lui/testing/scene:
@internal
pub fn make_context(
  instance_id: Int,
  get_path: fn() -> String,
  read_shared: fn(String) -> Option(ffi.Erased),
  is_running_cmd: fn(String, Option(String)) -> Bool,
) -> ViewContext(msg)

// === src/lui/step.gleam (Track 2B owns; 2C's story/scene consume) ===
pub fn owner_message_for(
  send: OwnerSend,
  key: SharedKey(value, owner_msg),
) -> Option(owner_msg)

// === src/lui/component.gleam (@internal accessors for story/scene) ===
@internal
pub type LogicData(props, model, msg, event) {
  LogicData(
    name: String,
    init: fn(props) -> step.Step(model, msg, event),
    update: fn(UpdateContext(props), model, msg) -> step.Step(model, msg, event),
    props_equal: Option(fn(props, props) -> Bool),
    subscriptions: Option(fn(model, props) -> subscription.Subscription(msg)),
    observers: List(fn(model, props) -> Observer),
    head: Option(fn(model, props) -> List(head.HeadEntry)),
    head_reducer: Option(fn(model, props, head.ResolvedHead) -> head.ResolvedHead),
    reads: List(ReadSpec(msg)),
    shares: List(ShareSpec(props, model, msg)),
    restore: Bool,
    state_codec: Option(codec.Codec(model)),
  )
}

@internal pub fn component_logic(comp: Component(p, m, msg, e)) -> Logic(p, m, msg, e)
@internal pub fn headless_logic(comp: HeadlessComponent(p, m, msg, e, parts)) -> Logic(p, m, msg, e)
@internal pub fn logic_data(logic: Logic(p, m, msg, e)) -> LogicData(p, m, msg, e)
@internal pub fn render_view(comp: Component(p, m, msg, e), ctx: view.ViewContext(msg), model: m, props: p) -> view.Node(msg)
@internal pub fn read_change(spec: ReadSpec(msg), key_id: String, value: ffi.Erased) -> Option(msg)
@internal pub fn make_update_context(props: props, read_shared: fn(String) -> Option(ffi.Erased)) -> UpdateContext(props)

// === src/lui/renderer.gleam & src/lui/html/hydrate.gleam (Host-parameterized hydration seam) ===
// In lui/renderer:
pub type HydrationHost(h) {
  HydrationHost(
    host: Host(h),
    is_svg_element: fn(h) -> Bool,
    get_attr: fn(h, String) -> Option(String),
    capture_dirty_control: fn(h, String) -> Nil,
    reconcile_adopted_attrs: fn(h, String, List(view.Attr), List(#(String, String))) -> Nil,
  )
}

// In lui/html/hydrate:
pub fn hydrate_on_host(
  host: renderer.HydrationHost(h),
  container: h,
  comp: component.Component(props, model, msg, event),
  props: props,
  opts: HydrateOptions,
) -> renderer.MountedRoot(msg)

// === src/lui/internal/runtime.gleam (package-internal lane for lui/testing/play) ===
pub fn mount_root_logged(
  host: renderer.Host(h),
  container: h,
  comp: component.Component(p, m, msg, e),
  props: p,
  opts: renderer.MountOptions,
) -> renderer.MountedRoot(msg)
pub fn set_root_props(root: renderer.MountedRoot(msg), next_props: p) -> Nil
pub fn get_root_model(root: renderer.MountedRoot(msg)) -> ffi.Erased
pub fn get_emitted(root: renderer.MountedRoot(msg)) -> List(ffi.Erased)
pub fn get_log(root: renderer.MountedRoot(msg)) -> List(renderer.LogEntry)
pub fn get_pending_commands(root: renderer.MountedRoot(msg)) -> List(renderer.PendingCommandInfo)
pub fn snapshot_tree(
  root: renderer.MountedRoot(msg),
  encode: fn(codec.Codec(ffi.Erased), ffi.Erased) -> Result(json.Json, String),
) -> renderer.TreeSnapshot
```

*(Note: `renderer.TreeSnapshot` / `renderer.SnapshotNode` hold `json.Json` for `encoded_state`, `states`, and `kept` instead of `Erased`! `renderer.gleam` imports `gleam/json.{type Json}` **type-only** — ZERO JS import!)*

---

## 5. Track 2A Specification (GPT Sol — `openai-codex/gpt-6.2-sol`, `high`)

**Owned Files:** `src/lui/codec.gleam`, `src/lui/part.gleam`, `src/lui/internal/history_traversal.gleam`, `src/lui/internal/query_settlement.gleam`, `src/lui/query.gleam`, `src/lui/route.gleam`, `src/lui/router.gleam`, `src/lui/feature.gleam`.

### 5.1 `src/lui/codec.gleam` (NEW)
- **Zero `Erased` in public API.** Uses `gleam/json.{type Json}`, `gleam/dynamic.{type Dynamic}`, and `gleam/dynamic/decode.{type Decoder}`.
- Internal representation: `Codec(encode: fn(a) -> Result(Json, String), decode: fn(Dynamic) -> Result(a, String))` (opaque).
- **Exact codec semantics:**
  - `int()`: both directions enforce `ffi.is_safe_int` (`Number.isSafeInteger`). Accepts JSON `1` and `1.0`; rejects `1.5`, unsafe integers, `NaN`, `Infinity`, non-numbers.
  - `float()`: both directions enforce `ffi.is_finite_float` (`Number.isFinite`). Accepts JSON `1` as `Float`; rejects `NaN`/`Infinity`.
  - `string()`, `bool()`: exact JS primitive type; zero coercion.
  - `list(item)`: JS JSON array (rejects strings and Gleam lists passed as `Dynamic`); preserves order; fails on first invalid element; zero per-element stringify/parse.
  - `option(inner)`: **`None -> []`, `Some(x) -> [encode(x)]`** (requires a JSON array of length `0` or `1`). Preserves nested options (`None` → `[]`, `Some(None)` → `[[]]`, `Some(Some(1))` → `[[1]]`) and custom codecs that emit JSON `null`.
  - `json(encode:, decode:)`: invokes `encode(v)` inside `ffi.try_call`, validates result via `ffi.is_json_wire(ffi.unsafe_coerce(j))` (rejecting nested non-finite floats, `undefined`, cycles, functions, symbols, bigints, non-plain objects); decodes via `ffi.try_call(fn() { decode.run(raw, decoder) })`.
  - `to_json_string(c, v)`: calls `to_json`, then `json.to_string` ONCE.
  - `from_json_string(c, raw)`: calls `ffi.json_parse(raw)` ONCE, then `from_dynamic`.
- **Diagnostic privacy contract:** Framework diagnostics use closed vocabulary messages (`"missing codec"`, `"expected safe integer"`, `"expected finite number"`, `"invalid JSON"`, `"wire shape mismatch"`, `"encoder failed"`, `"decoder failed"`). NEVER include raw JSON, thrown JS error strings, decoder `expected` values, `def.key_fn(args)`, or component child keys in `CodecDiagnostic.target` or `message`. Use non-value ordinals (`"state[N]"`, `"query[N]"`).

### 5.2 `src/lui/part.gleam` (NEW)
- `pub opaque type PartBuilder(msg)` (accumulates modifiers by prepend and finalizes in exact call order via `list.reverse` — zero `list.append(acc, [x])` quadratic growth).
- **Complete frozen API (38 functions):**
  - `new() -> PartBuilder(msg)`
  - `id(b, value: String)`, `class(b, name: String)`, `role(b, r: String)`
  - `class_if(b, name: String, enabled: Bool)`
  - `classes(b, items: List(#(String, Bool)))`
  - `attr(b, name: String, value: String)`
  - `attr_opt(b, name: String, value: Option(String))` (`None` adds nothing)
  - `attr_if(b, name: String, value: String, enabled: Bool)` (`False` adds nothing)
  - `bool_attr(b, name: String, enabled: Bool)` (`True` → `Attribute(name, "")`; `False` omits / removes earlier presence attr with same name!)
  - `hidden(b, is_hidden: Bool)` (`bool_attr(b, "hidden", is_hidden)` — `False` omitted!)
  - `disabled(b, is_disabled: Bool)` (`bool_attr(b, "disabled", is_disabled)` — `False` omitted!)
  - `tabindex(b, index: Int)` (`attr(b, "tabindex", int.to_string(index))`)
  - `aria(b, suffix: String, value: String)` (`attr(b, "aria-" <> suffix, value)`)
  - `aria_bool(b, suffix: String, value: Bool)` (`"true"` / `"false"`, NEVER omitted on `False`!)
  - `aria_expanded(b, expanded: Bool)`, `aria_selected(b, selected: Bool)`, `aria_checked(b, checked: Bool)`, `aria_pressed(b, pressed: Bool)` (all delegate to `aria_bool`, emitting `"false"` on `False`!)
  - `aria_controls(b, id: String)`, `aria_haspopup(b, value: String)`, `aria_current(b, value: String)`, `aria_label(b, label: String)`, `aria_labelledby(b, id: String)`, `aria_describedby(b, id: String)`
  - `data(b, suffix: String, value: String)` (`attr(b, "data-" <> suffix, value)`)
  - `style(b, name: String, value: String)`, `styles(b, items: List(#(String, String)))`
  - `prop(b, name: String, value: view.PropValue)`
  - `handler(b, h: view.EventHandler(msg))` (accepts pre-built `view.static_handler(...)` or `view.on(...)`)
  - `on(b, event: String, options: view.EventOptions, handler: fn(view.EventPayload) -> Option(msg))`
  - `on_click(b, msg: msg)`, `on_focus(b, msg: msg)`, `on_blur(b, msg: msg)` (MUST use `view.static_handler` — zero per-event closure!)
  - `on_input(b, to_msg: fn(String) -> msg)` (matches `html.on_input` payload extraction)
  - `on_keydown(b, to_msg: fn(view.EventPayload) -> Option(msg))`
  - `on_mount(b, m: mount.Mount(msg))`
  - `bind(b: PartBuilder(msg), ctx: component.PartContext(msg)) -> view.Part` (delegates directly to `component.enhance_full` once — zero extra component instances, zero `Erased`!).

### 5.3 `src/lui/internal/query_settlement.gleam` (NEW — Candidate #4)
- Pure internal leaf generic over terminal value `t` (no import of `lui/query`).
- **Frozen API:**
  - `pub opaque type Slot(t)`, `pub opaque type Run(t)`
  - `new_slot() -> Slot(t)`
  - `current(slot: Slot(t)) -> Option(Run(t))`
  - `begin(slot: Slot(t)) -> Run(t)` (installs fresh run before waiting state is published)
  - `active(slot: Slot(t), run: Run(t)) -> Bool`
  - `join(slot: Slot(t), run: Run(t), on_done: fn(t) -> Nil, on_cancel: fn() -> Nil, on_detach: fn() -> Nil) -> fn() -> Nil`
  - `has_waiters(run: Run(t)) -> Bool`
  - `launch(slot: Slot(t), run: Run(t), start: fn(fn(t) -> Nil) -> fn() -> Nil, on_result: fn(t) -> Nil, on_start_throw: fn() -> Nil) -> Nil`
  - `finish(slot: Slot(t), run: Run(t), value: t, publish: fn() -> Nil) -> Nil`
  - `detach(slot: Slot(t)) -> fn() -> Nil`
  - `warm(value: t, on_done: fn(t) -> Nil) -> fn() -> Nil`
- **Invariants:**
  - `finish` rechecks run identity, atomically claims terminal delivery, clears slot + captures waiters in FIFO order, calls `publish()`, then invokes each waiter guarded individually (`ffi.try_call`) so one throwing waiter cannot suppress others.
  - `detach` synchronously revokes run identity and returns an idempotent thunk that executes the underlying cancel function (if `Running`) and notifies each waiter's `on_cancel` guarded individually — letting `query.gleam` commit idle/removed state BEFORE external callbacks re-enter.
  - Cancellation during `launch` invokes the returned cancel handle once when `start` returns (unless synchronously settled). Synchronous throw after settlement does not cancel a successor run.
  - `warm` uses the exact same guarded terminal delivery policy as live fetches (fixes unguarded warm-hit throw at `query.gleam:1033`) with zero dummy run/waiter allocation.

### 5.4 `src/lui/query.gleam`
- **Replace `QueryCodec(a)` & scalar codec constructors** with unified `codec.Codec(a)`:
  - `register_codec(client: QueryClient, def: QueryDef(args, a, e), c: codec.Codec(a)) -> Nil` (remove old `QueryCodec`, `string_codec`, `int_codec`, `float_codec`, `bool_codec`).
- **Client options & diagnostics (opaque `ClientOptions`):**
  - `default_client_options() -> ClientOptions`
  - `with_clock(opts: ClientOptions, now: fn() -> Int) -> ClientOptions`
  - `with_codec_diagnostic(opts: ClientOptions, on_diagnostic: fn(codec.CodecDiagnostic) -> Nil) -> ClientOptions`
  - `new_client() -> QueryClient`
  - `new_client_with_options(opts: ClientOptions) -> QueryClient` (replaces `new_client_with_clock`).
  - Redacted queries (`def.redacted == True`) NEVER invoke encoder/decoder and NEVER emit per-entry diagnostics; discard pending wire value once redaction is known.
  - Diagnostic target uses non-value ordinal `"query[" <> int.to_string(ordinal) <> "]"` + closed vocabulary messages. Throwing diagnostic callbacks are guarded and never abort dehydrate/hydrate.
- **Client identity fix:**
  - `QueryClient` gets `id: Int` allocated once via `ffi.next_uid()`.
  - `watch_subscription` and `subscription` key AND deps_key become `"query:" <> int.to_string(client.id) <> ":" <> cache_key(def, args)`. Cache keys (`q:<esc(name)>:<esc(subkey)>`), v2 snapshots, and invalidation keys remain unchanged!
  - `client_key() -> step.ReadKey(QueryClient)` via `ffi.query_client_key_once(fn() { step.read_key("lui/query:client") })` (replaces `client_shared_key`).
- **Declarative Query Binding (`QueryBinding` opaque):**
  - `binding(client: QueryClient, def: QueryDef(args, a, e), select_args: fn(model, props) -> args) -> QueryBinding(props, model, a, e)`
  - `binding_from(select_client: fn(model, props) -> QueryClient, def: QueryDef(args, a, e), select_args: fn(model, props) -> args) -> QueryBinding(props, model, a, e)`
  - `read(b: QueryBinding(props, model, a, e), model: model, props: props) -> AsyncResult(a, e)` (pure `peek` — zero fetch, zero clock/entry creation)
  - `observe(logic: component.Logic(props, model, msg, event), b: QueryBinding(props, model, a, e)) -> component.Logic(props, model, msg, event)` (calls `component.with_observer`; additive with existing `logic` subscriptions and other `observe` calls!)
  - `with_view(logic: component.Logic(props, model, msg, event), b: QueryBinding(props, model, a, e), view: fn(view.ViewContext(msg), model, props, AsyncResult(a, e)) -> view.Node(msg)) -> component.Component(props, model, msg, event)` (callback-last for `use` syntax: `logic |> observe(b) |> component.with_view(fn(ctx, m, p) { view(ctx, m, p, read(b, m, p)) })`).
  - **Key-level revision tracking:** Every visible cache mutation (including `rollback`, `remove_data`, `clear`, `hydrate` decode) bumps a fresh monotonic key-level revision in `QueryClient` (independent of rollback-restorable `write_token`). Key-level observer registry survives `remove_data`/`clear` + recreation so mounted observers are never stranded on orphaned `CacheEntry`s, and cleans up empty slots on last unsubscribe.
- **Settlement & MountOptions:**
  - Delegate all fetch-run lifecycle (`fetch_with`, `start_fetch`, `settle_fetch`, `cancel_in_flight*`, waiter attach/detach) to `internal/query_settlement`, preserving `fetch_command` -> `None` and `fallible_fetch_command` -> `Error(FetchCancelled)`.
  - `attach_to_mount_options` uses `renderer.add_on_invalidate(opts, fn(keys) { invalidate_keys(client, keys) })` (no `MountOptions(..)` construction!).

### 5.5 `src/lui/route.gleam`
- Make `print_url(route: Route(a), value: a) -> Result(String, PrintError)` and `print_path(route: Route(a), value: a) -> Result(String, PrintError)` fallible directly!
- Retire silent base-URL fallback helpers (`print`, `href`, `try_print_url`, `try_print_path`).

### 5.6 `src/lui/internal/history_traversal.gleam` (NEW — Candidate #1) & `src/lui/router.gleam`
- **`src/lui/internal/history_traversal.gleam`** (no import of `lui/router`):
  - `pub type Stamp = #(String, String, Int)` (`#(lineage, key, index)`), `pub type ObservedEntry = #(String, Option(Stamp))`, `pub type ManagedEntry = #(String, Stamp)`.
  - `pub type NativeHistoryOps(open, current, push, replace, go, listen)` & `pub type Driver(open, current, push, replace, request_go, listen)` + `pub fn new(ops: NativeHistoryOps) -> Driver`.
  - Owns commit finality, blocker rejection, compensation delta (`from.index - to.index`), compensation echo suppression (matching `lineage` + `key`), queued delta adjustment (latest queued request, not sum; adjusted for compensation), listener generation superseding, and non-reversible/cross-lineage/failed-compensation fallback publication.
  - **NEVER** keeps a shadow URL array; native traversal stays strictly asynchronous.
- **`src/lui/router.gleam`**:
  - Add `pub type HistoryMode { PushEntry ReplaceEntry }`; update `AttemptNavigate(href: String, mode: HistoryMode)`.
  - Update `HistoryPort` to include `current: fn() -> Result(HistoryEntry, String)`.
  - Build `browser_history()` via `history_traversal.new(browser_native_ops())` — the **ONLY** place in `router.gleam` touching the 6 `history_*` externals!
  - Route ALL `browser_*` helpers through `HistoryPort` / `Router(a)`:
    - `current_url(history: HistoryPort) -> Result(String, String)`
    - `current_browser_url() -> String` (delegates to `current_url(browser_history())`)
    - `browser_push_cmd(router: Router(a), href: String) -> Command(msg)`
    - `browser_replace_cmd(router: Router(a), href: String) -> Command(msg)`
    - `browser_location_subscription(router: Router(a), to_msg: fn(String) -> msg) -> Subscription(msg)` (subscribes to accepted `NavPop` transitions on `router`, never a competing native listener!)
    - `browser_route_subscription(router: Router(a), to_msg: fn(a) -> msg) -> Subscription(msg)`
  - Search patching API:
    - `patch_search(router: Router(a), next_route: a, mode: HistoryMode) -> Result(PatchOutcome, NavigationError)`
    - `patch_search_command(router: Router(a), next_route: a, mode: HistoryMode, on_result: fn(Result(PatchOutcome, NavigationError)) -> msg) -> Command(msg)` (owns `command.on_work`)
    - `patch_search_noop(router: Router(a), next_route: a, mode: HistoryMode) -> Command(msg)` (owns `command.on_work`)
  - Update `router.shared_key(name: String) -> step.ReadKey(Router(a))` (fresh unforgeable ID per call via `step.read_key(name)`, retiring the unsound 0-arg `router.shared_key()`).
  - Use `route.print_url` / `route.print_path` directly (no `try_print_*`).

### 5.7 `src/lui/feature.gleam`
- `define(name: String) -> FeatureKey(props, event)`: mints unique runtime ID `"feature#" <> int.to_string(ffi.next_uid()) <> "/" <> name` + separate SSR path name `name`. Remove duplicate alias `key` (or keep `define` as canonical).
- `shared_key() -> step.ReadKey(FeatureRegistry)` via `ffi.feature_registry_key_once(fn() { step.read_key("lui/feature:registry") })`.
- `Logic`-first modifiers:
  - `with_features(logic: Logic(p, m, msg, e), registry: FeatureRegistry) -> Logic(p, m, msg, e)`
  - `with_dynamic_features(logic: Logic(p, m, msg, e), compute: fn(m, p) -> FeatureRegistry) -> Logic(p, m, msg, e)`
  - `reads_features(logic: Logic(p, m, msg, e)) -> Logic(p, m, msg, e)`
  - `provider() -> Component(FeatureRegistry, Nil, Nil, Nil)` (built with `component.logic` + `with_shares_readonly` + `with_view`).
- `render_with(ctx: view.ViewContext(parent_msg), key: FeatureKey(props, event), props: props, opts: component.ChildOptions(parent_msg, event)) -> view.Node(parent_msg)` (folding `loading` into `ChildOptions`!). Missing feature invokes `component.loading_or_empty(opts)`.
- Construct all feature child nodes via Track 2B's `@internal` `component.provided_child`, `component.provided_lazy_child`, `component.feature_child`, and `renderer.put_feature` — zero direct `ChildSpec` or `MountOptions` construction!

---

## 6. Track 2B Specification (Antigravity Core Engineer)

**Owned Files:** `src/lui/internal/{path_ns,policy,instance,dom_adoption,attribute,ffi,kernel,runtime,share_engine,keep_alive_engine,cmd_engine,sub_engine,mount_engine}.gleam`, `src/lui/{step,view,component,head,html,renderer}.gleam`, `src/lui/html/{server,hydrate,browser_host}.gleam`, `src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`, `src/lui.gleam`.

### 6.1 Candidate #6a — `src/lui/internal/path_ns.gleam` (NEW)
- Moves the 7 pure helpers from `kernel.gleam:690–752` (`same_namespace`, `resolve_element_namespace`, `child_namespace_for`, `is_html_custom_element`, `escape_segment`, `child_segment`, `slot_path_prefix`).
- Imports ONLY `gleam/string`, `lui/internal/attribute`, `lui/internal/ffi` (uses `ffi.is_svg_tag`, NOT `view`, preventing any cycle). `kernel.gleam` and `server.gleam` import `path_ns` (`server.gleam` drops `import lui/internal/kernel`!).

### 6.2 Candidate #5 — `src/lui/internal/policy.gleam` (NEW) + `attribute.gleam` + JS FFI
- Single JS-backed policy definitions in `src/lui_ffi.mjs` (imported by BOTH `policy.gleam` via `@external` AND `src/lui_dom_ffi.mjs` via ES `import` — zero duplicated tables!):
  - Direct events (12): `focus`, `blur`, `scroll`, `load`, `error`, `mouseenter`, `mouseleave`, `pointerenter`, `pointerleave`, `toggle`, `close`, `cancel`.
  - HTML boolean attrs (23): `disabled`, `hidden`, `checked`, `selected`, `readonly`, `required`, `multiple`, `autofocus`, `open`, `novalidate`, `controls`, `autoplay`, `loop`, `muted`, `playsinline`, `defer`, `async`, `ismap`, `reversed`, `inert`, `allowfullscreen`, `nomodule`, `default`.
  - Controlled props (5): `value`, `checked`, `selected`, `open`, `popoverOpen`.
  - `blocked_url_attr(ns, name, value)`: `attribute.url_attribute(ns, name) && ffi.is_blocked_url(value)`. Remove `renderer.is_blocked_url_attr`!
  - `escape_text`, `escape_attr`, `escape_script_json` backed by existing JS functions in `lui_ffi.mjs`.
  - `allow_head_link_attr(name, value)`: rejects `rel`, `href`, `data-eui` (ASCII case-insensitive), rejects `on*` event-handler attributes (ASCII case-insensitive), requires `attribute.valid_attribute_name(Html, name)`, rejects `blocked_url_attr(Html, name, value)`. Enforced in `head.gleam`, `server.gleam`, AND `lui_dom_ffi.mjs`!
  - `allow_head_data_attr(name)`: `attribute.valid_data_attribute(name)`.
- Preserve O(1) `mounted_live == 0` release skips and zero-alloc live-event classification. Keep `internal/attribute.gleam` intact.

### 6.3 Candidate #2 — `src/lui/internal/instance.gleam` (NEW)
- Imports ONLY `gleam/option` and `lui/internal/ffi`. `pub type Instance(h) = ffi.Instance(h)`.
- Single authoritative bitmask constants (matching `lui_ffi.mjs` ABI: `1` through `16384`), typed lifecycle predicates/setters (`is_disposed`, `is_parked`, `is_parked_self`, `is_deferred`, `is_placeholder`, `is_failed`, `is_headless`, `is_rendering`, `is_dirty`, `has_head`, `restores_state`, `has_last_parts`, `set_dirty`, `set_rendering`, `set_parked`, `set_parked_self`, `set_deferred`, `set_placeholder`, `set_lazy_subscribed`), atomic `fail(inst, reason)` / `failure_reason(inst)`, atomic `set_last_parts(inst, parts)` / `last_parts_unchecked(inst)` / `clear_last_parts(inst)`, plus the single `@external` bindings for all `inst_*` storage operations (and lazy `"activeObservers"` collection slot for declarative query observers!).
- Delete all duplicated numeric flag constants and all 34+ duplicated `@external inst_*` declarations across `kernel`, `keep_alive_engine`, `share_engine`, `cmd_engine`, and `sub_engine`.
- Absent reads/clears MUST NEVER allocate `LuiExtra`, maps, sets, or vectors. Keep hidden `ABSENT` sentinel semantics (`Some(Nil)` distinct from `None`).

### 6.4 Candidate #3 — `src/lui/internal/dom_adoption.gleam` (NEW)
- Replaces `browser_host.make_browser_adoption`'s 4-tuple `#(Host, HydrationDomHooks, BrowserOps, AdoptionOps)` with ONE cohesive `kernel.AdoptionAdapter(h)` record constructed exclusively by:
  - `dom_adoption.browser(container: DomNode) -> kernel.AdoptionAdapter(DomNode)` (sharing one single `HostState` from an `@internal` `browser_host` state factory)
  - `dom_adoption.on_host(h: renderer.HydrationHost(h)) -> kernel.AdoptionAdapter(h)` (generic host adapter: `live_ops: None`, `try_apply: fn(_, _, _, _, _) { False }`, adapts `first_child`/`next_sibling` cleanly).
- `hydrate.gleam` imports `dom_adoption` and passes `AdoptionAdapter` into unified `runtime.hydrate_root(adapter, container, comp, props, opts, restore_saved)`.
- `browser_host.mount_with` NEVER imports `dom_adoption` and passes `None` for adoption/hydration hooks — guaranteeing **100% tree-shaking of `dom_adoption` and browser adoption FFI out of `mount_with` bundles**!
- Preserve unboxed browser cursor (parent-as-end sentinel), write-free fast-path decline (`host_try_apply_adopted`), dirty-control capture before writes, and custom-element light-DOM preservation across hydrate, patch, and disposal (sharing cheap `path_ns.is_html_custom_element`).

### 6.5 `step.gleam`, `view.gleam`, `component.gleam`, `html.gleam`, `renderer.gleam`, `head.gleam`, `lui.gleam`, `ffi.gleam`
- **`step.gleam`**:
  - Opaque `ReadKey(value)` (`ReadKey(id: String, name: String)`) + opaque `SharedKey(value, owner_msg)` (`SharedKey(read: ReadKey(value))` — zero-alloc `to_read_key`!).
  - `read_key(name)` and `shared_key(name)` mint fresh UIDs (`"k#" <> int.to_string(ffi.next_uid()) <> "/" <> name`).
  - Canonical `stay(model)` (retire `set`!). Seal `OwnerSend` (opaque!) and add `owner_message_for(send, key) -> Option(owner_msg)`.
- **`view.gleam`**:
  - True opaque `Node(msg)` keeping the flat 8-field `Element` layout + `@internal NodeKind` singleton discriminant + `@internal` field projections (zero per-node wrapper allocation!).
  - Seal `ChildSpec`, `HeadlessSpec`, `EventHandler`, `MountHook`, `KeepAlivePolicy`, `ChildKind` (hide `BoundEvent`, `BoundMount`, `BoundEventSpec`, `BoundMountSpec`, `make_part_direct` from public API!).
  - Public `on(event, options, handler)` and `static_handler(event, options, msg)` on `EventHandler(msg)`.
  - Replace `PropValue.ErasedProp(Erased)` with `DynamicProp(Dynamic)` and `EventPayload.CustomPayload(Erased)` with `CustomPayload(Dynamic)`.
  - `view.read` / `view.read_or` take `step.ReadKey(value)`.
  - Keep `view.keep_alive(key, child)` and key-only `view.keep_alive_when(key, fn(String) -> Bool, child)`.
- **`component.gleam`**:
  - Opaque `Logic`, `Component`, `HeadlessComponent`, `ChildOptions`, `HeadlessOptions`, `ReadSpec`, `ShareSpec` (plus existing opaque `UpdateContext`, `PartContext`, `LazyComponent`).
  - `logic(name:, init:, update:)` takes `update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event)` directly (retire `with_context_update` / `logic_with_context_update` / `headless_with_context_update`).
  - Keep `simple` and `new` and `new_headless` as lean shortcuts (still taking `update: fn(model, msg, props)` for zero-ceremony components).
  - Consolidate ALL advanced modifiers onto `Logic`: `with_props_equal`, `with_subscriptions`, `with_observer`, `with_head`, `with_head_reducer`, `with_read`, `with_read_optional`, `with_read_on_change`, `with_shares`, `with_shares_readonly` (takes `ReadKey(v)`!), `with_shares_self(logic, SharedKey(m, msg))`, `with_shares_self_readonly(logic, ReadKey(m))`, `with_restore`, `with_state_codec(logic, Codec(m))`. Finalize via `with_view(logic, view)` or `with_parts(logic, parts)`. Keep `with_on_error` on `Component`. Remove `logic_with_*` and `headless_with_*`.
  - `child_options(key)` + `on_child_event` (total), `on_child_event_maybe` (filtering), `with_slots`, `with_fallback`, `with_on_failure`, `with_loading`.
  - `headless_options(key)` + `on_headless_event` (total), `on_headless_event_maybe` (filtering), `with_headless_fallback`, `with_headless_on_failure`.
  - `lazy_child_with(lazy_comp, props, opts)` (folded `loading`!) + `lazy_child_plain(lazy_comp, key, props, loading, fallback)`.
  - Canonical placement names: `headless_child`, `headless_child_plain`, `headless_child_with` (retire clashing `component.headless`).
  - Type-safe `keep_alive_child`, `keep_alive_child_plain`, `keep_alive_child_with`:
    ```gleam
    pub fn keep_alive_child(
      comp: Component(props, model, msg, event),
      key: String,
      props: props,
      on_emit: fn(event) -> Option(parent_msg),
      keep: fn(model, props) -> Bool,
    ) -> view.Node(parent_msg)

    pub fn keep_alive_child_plain(
      comp: Component(props, model, msg, Nil),
      key: String,
      props: props,
      keep: fn(model, props) -> Bool,
    ) -> view.Node(parent_msg)

    pub fn keep_alive_child_with(
      comp: Component(props, model, msg, event),
      props: props,
      opts: ChildOptions(parent_msg, event),
      keep: fn(model, props) -> Bool,
    ) -> view.Node(parent_msg)
    ```
    Internally emits `KeepWhenChild(component_name, child_key, predicate)` wrapping the direct `Child` node; `keep_alive_engine` inspects ONLY direct `KaInst(inst)` (never searches fragments, never passes `Nil`, never invokes on failed/disposed/placeholder, verifies matching `component_name` + `child_key`). Retire unsound `component.keep_alive_when` and `html.keep_alive_when`!
  - `update_read` / `update_read_or` / `part_read` / `part_read_or` take `step.ReadKey(value)`.
- **`runtime.gleam` & `sub_engine.gleam` (Observer lifecycle)**:
  - Before calling `comp.view` / `hcomp.parts` on an instance with non-empty `observers`, evaluate `observers` to capture `List(Observer)` with pre-render `revision`.
  - After successful commit, reconcile active observers in separate lazy `LuiExtra` map `"activeObservers"` via `instance.gleam`: coalesce synchronous notifications during attach, then check `current_revision() != rendered_revision`; on mismatch (or future async notify with `current_revision() != latest_rendered_revision`), call `mark_dirty` + `schedule_flush` (NEVER `send` or `comp.update`). Detach on dispose/park; resample on keep-alive restore. Zero overhead when `observers == []`.
- **`html.gleam`**:
  - Add `attr_if(node, name, value, enabled)`, `aria_expanded(node, Bool)`, `aria_controls(node, String)`, `aria_current(node, String)`. Keep existing `hidden(node, Bool)` and `disabled(node, Bool)` (no duplicates). Remove `keep_alive_when`.
- **`renderer.gleam`**:
  - Opaque `MountOptions` (builders: `default_mount_options`, `with_root_key`, `with_on_error`, `with_on_list_action`, `with_on_head_change`, `add_on_invalidate`, `@internal put_feature`) and opaque `MountedRoot(msg)` (no public `internal_tree`!).
  - Add `HydrationHost(h)` public record.
  - Replace `Erased` in `SnapshotNode.SnapInstance.encoded_state` and `TreeSnapshot.{states, kept}` with `json.Json` (import `gleam/json.{type Json}` **type-only**!).
  - Remove `is_blocked_url_attr`.
- **`html/server.gleam` (Candidate #7 + `HeadMarkup` + `CodecDiagnostic`)**:
  - Opaque `ServerOptions` + `with_codec_diagnostic(opts, fn(CodecDiagnostic) -> Nil)`.
  - `pub type HeadMarkup { HeadMarkup(head_html: String, html_attrs: String, body_attrs: String) }` + `render_head_markup(resolved: ResolvedHead) -> HeadMarkup` (retire `render_head_tags`).
  - Private `SubtreeJournal` (`new_journal`, `checkpoint`, `rollback`, `write_html`, `record_state`, `push_deferred`, `push_head`, `take_heads_since`, `finish_html`, `finish_state`) used by all 3 eval sites (`eval_component`, `eval_headless`, `render_fallback_node_safe`) with O(1) in-place `vec_truncate` and reverse state-map unwind (preserving `Option(previous_json)` including JSON `null`).
  - Emit safe `CodecDiagnostic(target: "state[" <> int.to_string(ordinal) <> "]", phase: Encode, message: ...)` on failed encode; omit only that state entry.
  - Drop `import lui/internal/kernel` (use `path_ns` + `policy`!).
- **`html/hydrate.gleam` & `html/browser_host.gleam`**:
  - Opaque `HydrateOptions` + `with_codec_diagnostic(opts, fn(CodecDiagnostic) -> Nil)` + opaque `ParsedState` with read-only accessors (`root_key`, `is_static`, `state_at(ps, path) -> Option(Dynamic)`, `is_deferred(ps, path) -> Bool`, `state_count`, `deferred_count`).
  - `hydrate_on_host(host: HydrationHost(h), container: h, comp, props, opts: HydrateOptions) -> MountedRoot(msg)` + browser `hydrate`/`hydrate_with`/`hydrate_by_id`/`hydrate_selector` backed by `dom_adoption.browser(container)` and injecting `RestoreSaved` closure into `runtime.hydrate_root` (keeping `runtime.gleam` free of any JS `lui/codec` value import!).
  - Rename `browser_host.as_dom_node` → `browser_host.to_dom_node`. Remove `make_browser_adoption` / `make_hydration_host` public 4-tuple leaks.
- **`src/lui/internal/ffi.gleam` & `src/lui_ffi.mjs`**:
  - Delete `throw_error` from BOTH `ffi.gleam` and `lui_ffi.mjs`!
  - Add `is_json_wire`, `is_safe_int`, `is_finite_float`, `feature_registry_key_once`, `query_client_key_once`, and policy FFI exports.
  - Remove per-row trial `JSON.stringify(val)` in `encode_query_snapshot` (rows are already validated by `codec`).
- **`src/lui.gleam` (Mount-only core facade)**:
  - Keep type aliases (type-only imports emit zero JS!) for core, `Codec`, `CodecDiagnostic`, `ReadKey`, `SharedKey`, `Part`, `PartBuilder`, `HeadMarkup`, `ServerOptions`, `SsrResult`, `HydrateOptions`, `FeatureKey`, `FeatureRegistry`, `Route`, `Router`, `Location`, `AsyncResult`, `QueryClient`.
  - Keep core & browser-mount function re-exports ONLY — remove `server.*` and `hydrate.*` runtime value forwards so importing root `lui` NEVER pulls `codec`, `gleam_json`, `decode`, `dom_adoption`, or `server`!
  - Clean naming clashes: `new_headless` (replacing `lui.headless`), `headless_child`, `headless_child_plain`, `headless_child_with`, `read_key`, `shared_key`, `to_read_key`, `stay` (removing `set`), `child_options`, `headless_options`, `lazy_child_plain`, `lazy_child_with` (no separate `loading` arg), `keep_alive_child`, `keep_alive_child_plain`, `keep_alive_child_with`.

---

## 7. Track 2C Specification (Antigravity Testing, Hygiene & `dev/` Engineer)

**Owned Files:** `src/lui/testing/{test_host,story,scene,play}.gleam`, `src/lui/bench/*.gleam` → `dev/lui/bench/*.gleam` (+ `dev/lui/bench/bench_ffi.mjs` if needed; delete `src/lui/bench/`), `gleam.toml`, `package.json`, `rolldown.config.mjs`.

### 7.1 Candidate #6b & Testing API Upgrades (`src/lui/testing/*`)
- **`test_host.gleam`**:
  - Rename `as_test_node` → `to_test_node`.
  - Consume `lui/internal/policy` (`is_direct_event`, `is_html_boolean_attr`, `blocked_url_attr(ns, name, value)`, `escape_text`, `escape_attr`) using each element's real `Namespace` (`Html` vs `Svg`) — deleting duplicated tables and fixing the HTML `to`/`from` bug!
  - Add `pub fn make_hydration_host() -> #(renderer.HydrationHost(TestNode), TestTree)` supporting namespace inspection, attribute lookup, dirty-control capture (`value`/`checked`/`selected`), and stale attribute/style reconciliation on adopted elements.
  - Expose `@internal` node projection/locator/serializer primitives so `scene.gleam` builds on `TestNode` directly (one DOM, one locator, one serializer).
- **`story.gleam`**:
  - Drop `import lui/internal/kernel` (use `path_ns.child_segment`).
  - Use `@internal` `component.component_logic`, `component.headless_logic`, `component.logic_data`, `component.read_change`, `component.make_update_context`, `step.owner_message_for`.
  - `with_shared` / `notify_shared` accept `step.ReadKey(value)`; `owner_sends_for` accepts `step.SharedKey(value, owner_msg)`.
  - Label `explore`:
    ```gleam
    pub fn explore(
      comp: component.Component(props, model, msg, event),
      props: props,
      messages: fn(model) -> List(msg),
      invariant: fn(model) -> Bool,
      max_depth max_depth: Int,
      max_states max_states: Int,
    ) -> Result(Int, List(msg))
    ```
    Effective depth `int.max(0, max_depth)`, state cap `int.max(1, max_states)`, FIFO BFS, initial violation `Error([])`, never evaluate successors beyond `max_states`.
- **`scene.gleam`**:
  - Drop `import lui/internal/kernel` (use `path_ns.child_segment`).
  - Delete `FlatNode`, duplicated HTML serializer, duplicated locators, duplicated `is_non_bubbling_event`/`is_boolean_attr`/`escape_html_*`, and duplicated state-machine runner!
  - Delegate state transitions/effects/head/shared state to `story.gleam`, and project `component.render_view(...)` onto fresh `test_host` nodes (immutable per scene version) using `@internal` `view.node_kind`, `view.element_*`, `view.event_name`/`event_options`/`scene_message`, recording child/headless boundaries as `#(name, key)` metadata without mounting them.
  - `with_shared` / `notify_shared` accept `step.ReadKey(value)`; `owner_sends_for` accepts `step.SharedKey(value, owner_msg)`.
- **`play.gleam`**:
  - Add scoped cleanup helpers using `ffi.try_finally` (always disposes even if callback throws):
    ```gleam
    pub fn with_mounted(
      comp: component.Component(props, model, msg, event),
      props: props,
      run: fn(Play(props, model, msg, event)) -> a,
    ) -> a

    pub fn with_mounted_options(
      comp: component.Component(props, model, msg, event),
      props: props,
      opts: renderer.MountOptions,
      run: fn(Play(props, model, msg, event)) -> a,
    ) -> a
    ```
  - Add `Host`-parameterized hydration test seam:
    ```gleam
    pub fn hydrate(
      host: renderer.HydrationHost(test_host.TestNode),
      tree: test_host.TestTree,
      comp: component.Component(props, model, msg, event),
      props: props,
      opts: hydrate.HydrateOptions,
    ) -> Play(props, model, msg, event)
    ```
    (Uses `hydrate.hydrate_on_host(host, tree.root, comp, props, opts)` on the caller-seeded `TestTree`!)
  - Add `pub fn mount_with_schedule(comp, props, opts, schedule)` so deterministic flush-coalescing tests no longer need `lui/internal/runtime`.
  - Update `play.snapshot` to pass `fn(c, v) { codec.to_json(c, v) }` into `runtime.snapshot_tree`.

### 7.2 `dev/` Benchmark Migration (0 `panic`, 0 `let assert`, 0 `throw_error` in `src/`)
- Move ALL 5 files from `src/lui/bench/` → `dev/lui/bench/` and delete `src/lui/bench/`:
  - `dev/lui/bench/counter_app.gleam`
  - `dev/lui/bench/features_app.gleam` (allocate `let badge = feature.define("Badge")` ONCE and pass to both provider & consumer; update to `Logic`-first + `ChildOptions`; replace `ffi.throw_error("broke")` with `panic as "broke"` — legal in `dev/`!)
  - `dev/lui/bench/routing_app.gleam` (update to `0.2.0` `Logic`-first, `ChildOptions`, `codec`, `router.shared_key("routing")` if used, `route.print_url`)
  - `dev/lui/bench/rows_bench.gleam` (update `StateCodec` → `codec.json` / `codec.Codec`; replace `ffi.throw_error` with `panic as ...`)
  - `dev/lui/bench/headless_rows_bench.gleam` (update `component.shared_key` → `step.shared_key` / `to_read_key`, `Logic`-first, `headless_child*`; existing `panic as err` is now strictly in `dev/`, zero `panic` in `src/`!).

### 7.3 `0.2.0` Packaging (`gleam.toml`, `package.json`, `rolldown.config.mjs`)
- **`gleam.toml`**:
  ```toml
  name = "lui"
  version = "0.2.0"
  description = "Idiomatic Gleam UI framework ported from @effect/ui"
  target = "javascript"
  gleam = ">= 1.14.0"
  internal_modules = ["lui/internal", "lui/internal/*"]

  [dependencies]
  gleam_stdlib = ">= 0.51.0 and < 2.0.0"
  gleam_json = ">= 3.1.0 and < 4.0.0"

  [dev-dependencies]
  gleeunit = ">= 1.0.0 and < 2.0.0"
  ```
- **`package.json`**:
  - Bump `"version": "0.2.0"`, update `"format:check": "gleam format --check src dev test"`, keep `"private": true`, `"type": "module"`.
  - Add explicit ESM `"exports"` map (zero internal or bench wildcards; NEVER point any subpath at self-contained `dist/lui.min.js` to prevent duplicating UID counters/singletons/engine registries!):
    ```json
    "exports": {
      ".": "./dist/lui.js",
      "./codec": "./dist/codec.js",
      "./command": "./dist/command.js",
      "./component": "./dist/component.js",
      "./feature": "./dist/feature.js",
      "./head": "./dist/head.js",
      "./html": "./dist/html.js",
      "./browser_host": "./dist/browser_host.js",
      "./html/subscription": "./dist/html_subscription.js",
      "./server": "./dist/server.js",
      "./hydrate": "./dist/hydrate.js",
      "./mount": "./dist/mount.js",
      "./part": "./dist/part.js",
      "./query": "./dist/query.js",
      "./renderer": "./dist/renderer.js",
      "./route": "./dist/route.js",
      "./router": "./dist/router.js",
      "./step": "./dist/step.js",
      "./subscription": "./dist/subscription.js",
      "./validation": "./dist/validation.js",
      "./view": "./dist/view.js",
      "./virtualizer": "./dist/virtualizer.js",
      "./testing": "./dist/testing.js",
      "./testing/play": "./dist/play.js",
      "./testing/scene": "./dist/scene.js",
      "./testing/story": "./dist/story.js",
      "./testing/test_host": "./dist/test_host.js"
    }
    ```
- **`rolldown.config.mjs`**:
  - Add every entry in the `"exports"` map as a named input in the shared multi-entry Rolldown build (`dist/[name].js` + shared `chunks/[name]-[hash].js`), keeping the virtual `testing` barrel and the standalone `dist/lui.min.js` build.

---

## 8. Phase 3 Integration & Acceptance Gates

After Tracks 2A, 2B, and 2C merge (zero file conflicts), Phase 3 executes:

1. **Dependency & test migration:**
   - Run `gleam deps download` / `gleam build --warnings-as-errors` (updating `manifest.toml` with `gleam_json 3.1.0`).
   - Migrate `test/*.gleam` to `0.2.0` APIs, delete `test/` imports of `lui/internal/runtime` (switching to `play.hydrate` / `play.mount_with_schedule`), and replace `ffi.throw_error` in tests with `panic as "..."` (or a `test/dom_shim_ffi.mjs` helper).
   - Verify `rg -n 'throw_error|panic|let assert' src/` returns **0 matches**.
   - Optionally seal remaining `Erased` constructors in `src/lui/mount.gleam` and `src/lui/subscription.gleam` (documented exception if left unowned).
2. **Compiler & format gates:**
   - `gleam format --check src dev test`
   - `gleam build --warnings-as-errors && gleam test`
   - Compile-time negative checks (outside normal `src/dev/test`) verifying: sending on `ReadKey` fails to compile; constructing opaque `Node`/`Component`/`Logic`/`MountOptions`/`Codec`/`PartBuilder` fails to compile; mismatched child predicate fails to compile.
3. **Bundle isolation & exports-map gates (`pnpm run build`):**
   - Inspect transitive chunk closure of `benchmark/bundle-size/counter.mjs` AND a minimal consumer of root `dist/lui.js`: **0 bytes** from `lui/codec`, `gleam/json`, `gleam_json_ffi`, `gleam/dynamic/decode`, `internal/dom_adoption`, or browser adoption FFI.
   - Inspect `dist/server.js` transitive closure: **0 DOM dependencies**.
   - Verify every subpath in `package.json` `exports` resolves to an emitted `dist/*.js` file.
4. **Behavioral & performance gates:**
   - Add targeted regression tests covering: `codec` primitives + nested `option(option(int))` + redacted diagnostic silence; `part` builder (`aria_expanded(False)` → `"false"`, `hidden(False)` omitted, static handlers, 0 extra component instances); `query.with_view` observer replay vs sync transitions, client swap with same cache key, 2 bindings + user sub, SSR without fetching; `query_settlement` warm/live callback throws & cancellation outcomes; `history_traversal` echoes, queued deltas, reentrant superseding; `policy` HTML `to`/`from` vs SVG `to`/`from` & head `on*` rejection; `SubtreeJournal` 4-stream rollback including overwriting JSON `null`.
   - Run `pnpm run bench:bundle`, `pnpm run bench:rows`, and `pnpm run bench:headless` to verify zero hot-path regression against the `bd900d7` v3 baseline.
