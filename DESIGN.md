# `lui` — Architecture & Frozen Module Contract

`lui` is an idiomatic Gleam (`target = "javascript"`) UI framework ported from `@effect/ui`.
This document freezes the module map, public and opaque Gleam types, function signatures, and runtime invariants across all modules so parallel implementation phases integrate without signature or semantic drift.

---

## 1. Architectural Principles

1. **Elm-Architecture Isolation**: Components encapsulate private `model` and `msg`. Parents interact only via `props`, `on_emit`, `slots`, `fallback`, `on_failure`, and `shares`/`reads`.
2. **No Rank-2 Types Needed for Headless `parts`**: Because Gleam records cannot hold rank-2 polymorphic functions, headless `parts` return plain records containing opaque `Part` tokens (`view.Part` / `component.Part`). Consumers attach them with polymorphic `component.apply_part(node, part)` (or `view.apply_part`). Events inside a `Part` are pre-bound (`BoundEvent`) to the headless owner instance ID and depth.
3. **Minimal JS FFI Surface**: Only primitives Gleam lacks natively (`Ref`, `Vec`, `Int32Vec`, `MutMap`, `MutSet`, `identical`, `schedule_microtask`, timers/rAF, `try_call`/`throw_error`, JSON/URI/URL sanitization, `dynamic_import`, `unsafe_coerce`) live in `src/lui_ffi.mjs` + `lui/internal/ffi`. `unsafe_coerce` and `Erased` are strictly internal and **never** exposed in public user-facing APIs.
4. **First-Microtask Scheduling (`hops === 0`)**: Synchronous `send()` calls mark instances dirty and coalesce into a single flush scheduled via `queueMicrotask`. A subsequent `await Promise.resolve()` observes settled DOM with zero macrotask hops.
5. **Performance-First Flat VDOM & Keyed Reconciler**:
   - `Element` carries a dedicated `class_name: String` field (avoiding `Attr("class", ...)` allocations on hot rows) and flat lists.
   - `Lazy` carries unboxed `arg1`/`arg2`/`arg3` + `arity` compared via O(1) `ffi.identical` (`Object.is`) before invoking `render()`.
   - Reconciler uses two-ended prefix/suffix scans, lazy `MutMap` + `Int32Vec` keyed index with duplicate-key chains, `O(M log M)` Longest Increasing Subsequence (LIS) minimal moves, `clear_children` O(1) full-replacement wipe, and `live` refcount O(1) release skip.
   - `BrowserHost` uses a single capture-delegated listener per event name on `container` + private Symbol expando `node[record]` (zero DOM listener add/remove churn on re-renders).
6. **Strict Acyclic Dependency DAG**: Gleam forbids circular imports. Every module below strictly depends only on lower layers.

---

## 2. Module Dependency Map & Phase Ownership

```
Phase 2 — Foundational Contracts (implemented & compiled first)
├── src/lui_ffi.mjs
├── lui/internal/ffi          (no lui/* imports)
├── lui/head                  (imports: gleam/*)
├── lui/command               (imports: gleam/*)
├── lui/subscription          (imports: ffi)
├── lui/mount                 (imports: ffi)
├── lui/step                  (imports: ffi, command)
├── lui/view                  (imports: ffi, mount, step)
├── lui/component             (imports: ffi, head, command, subscription, mount, step, view)
└── lui/renderer              (imports: ffi, head, step, view, component)

Phase 3 — Agent 1: Core Runtime, HTML Vocabulary & Browser Host
├── lui/runtime               (imports: ffi, head, command, subscription, mount, step, view, component, renderer)
├── lui/html                  (imports: ffi, mount, view, component)
├── src/lui_dom_ffi.mjs
└── lui/browser_host          (imports: ffi, head, view, component, renderer, runtime)

Phase 3 — Agent 2: SSR & Hydration
├── lui/internal/markers      (imports: gleam/*)
├── lui/server                (imports: ffi, head, view, component, renderer, runtime, internal/markers)
├── src/lui_hydrate_ffi.mjs   (optional DOM cursor helpers)
└── lui/hydrate               (imports: ffi, head, view, component, renderer, runtime, browser_host, internal/markers)

Phase 3 — Agent 3: Ecosystem (Feature, Query, Router, Validation, Virtualizer)
├── lui/feature               (imports: ffi, view, component, renderer)
├── lui/async_result          (imports: gleam/*)
├── lui/query                 (imports: ffi, async_result, command, subscription, renderer)
├── lui/query_persistence     (imports: ffi, async_result, query)
├── lui/route                 (imports: ffi)
├── lui/router                (imports: ffi, command, subscription, route)
├── lui/router_stack          (imports: view, component, route, router)
├── src/lui_router_ffi.mjs
├── lui/browser_router        (imports: ffi, route, router)
├── lui/validation            (imports: async_result)
└── lui/virtualizer           (imports: gleam/*)

Phase 3 — Agent 4: 4-Level Testing Pyramid
├── lui/testing/locator       (imports: view)
├── lui/testing/html_locator  (imports: testing/locator)
├── lui/testing/test_host     (imports: ffi, head, view, component, renderer, runtime, testing/locator)
├── lui/testing/case_         (imports: ffi, component, renderer)
├── lui/testing/story         (imports: ffi, head, command, subscription, step, view, component)
├── lui/testing/scene         (imports: ffi, command, subscription, mount, step, view, component, testing/locator)
└── lui/testing/play          (imports: ffi, view, component, renderer, testing/locator, testing/html_locator, testing/test_host, testing/case_)
```

---

## 3. Foundational Module Specifications (Phase 2 — Implemented)

### 3.1 `lui/internal/ffi` & `src/lui_ffi.mjs`

Internal JS runtime primitives. Never re-export `Erased` or `unsafe_coerce` from public APIs.

```gleam
// Opaque runtime handles
pub type Erased
pub type HostNode
pub type Ref(a)
pub type Vec(a)
pub type Int32Vec
pub type MutMap(k, v)
pub type MutSet(a)
pub type TimerId

// Coercion & identity
pub fn unsafe_coerce(value: a) -> b
pub fn identical(a: a, b: a) -> Bool                  // Object.is(a, b)
pub fn identical_erased(a: Erased, b: Erased) -> Bool // Object.is(a, b)
pub fn next_uid() -> Int

// Mutable cells
pub fn new_ref(initial: a) -> Ref(a)
pub fn get_ref(ref: Ref(a)) -> a
pub fn set_ref(ref: Ref(a), value: a) -> Nil

// Indexed JS Array (Vec)
pub fn vec_new() -> Vec(a)
pub fn vec_with_length(len: Int, fill: a) -> Vec(a)
pub fn vec_from_list(xs: List(a)) -> Vec(a)
pub fn vec_to_list(v: Vec(a)) -> List(a)
pub fn vec_length(v: Vec(a)) -> Int
pub fn vec_get(v: Vec(a), index: Int) -> a
pub fn vec_get_opt(v: Vec(a), index: Int) -> Option(a)
pub fn vec_set(v: Vec(a), index: Int, value: a) -> Nil
pub fn vec_push(v: Vec(a), value: a) -> Nil
pub fn vec_pop(v: Vec(a)) -> Option(a)
pub fn vec_clear(v: Vec(a)) -> Nil
pub fn vec_slice(v: Vec(a), start: Int, end: Int) -> Vec(a)
pub fn vec_join(v: Vec(String), sep: String) -> String
pub fn vec_sort_by(v: Vec(a), cmp: fn(a, a) -> Int) -> Nil
pub fn vec_copy(v: Vec(a)) -> Vec(a)
pub fn vec_reverse(v: Vec(a)) -> Nil

// Unboxed Int32Array for reconciler/LIS hot loops
pub fn int32_new(len: Int) -> Int32Vec
pub fn int32_length(v: Int32Vec) -> Int
pub fn int32_get(v: Int32Vec, index: Int) -> Int
pub fn int32_set(v: Int32Vec, index: Int, value: Int) -> Nil

// JS Map
pub fn map_new() -> MutMap(k, v)
pub fn map_get(m: MutMap(k, v), key: k) -> Option(v)
pub fn map_set(m: MutMap(k, v), key: k, value: v) -> Nil
pub fn map_delete(m: MutMap(k, v), key: k) -> Bool
pub fn map_has(m: MutMap(k, v), key: k) -> Bool
pub fn map_clear(m: MutMap(k, v)) -> Nil
pub fn map_size(m: MutMap(k, v)) -> Int
pub fn map_values(m: MutMap(k, v)) -> List(v)
pub fn map_keys(m: MutMap(k, v)) -> List(k)
pub fn map_entries(m: MutMap(k, v)) -> List(#(k, v))
pub fn map_values_vec(m: MutMap(k, v)) -> Vec(v)

// JS Set
pub fn set_new() -> MutSet(a)
pub fn set_add(s: MutSet(a), value: a) -> Nil
pub fn set_delete(s: MutSet(a), value: a) -> Bool
pub fn set_has(s: MutSet(a), value: a) -> Bool
pub fn set_clear(s: MutSet(a)) -> Nil
pub fn set_size(s: MutSet(a)) -> Int
pub fn set_to_list(s: MutSet(a)) -> List(a)
pub fn set_to_vec(s: MutSet(a)) -> Vec(a)

// Scheduling & clocks
pub fn schedule_microtask(task: fn() -> Nil) -> Nil   // queueMicrotask
pub fn set_timeout(delay_ms: Int, cb: fn() -> Nil) -> TimerId
pub fn clear_timeout(id: TimerId) -> Nil
pub fn set_interval(delay_ms: Int, cb: fn() -> Nil) -> TimerId
pub fn clear_interval(id: TimerId) -> Nil
pub fn request_animation_frame(cb: fn(Float) -> Nil) -> TimerId
pub fn cancel_animation_frame(id: TimerId) -> Nil
pub fn now_ms() -> Int
pub fn perf_now() -> Float

// Error boundaries
pub fn try_call(f: fn() -> a) -> Result(a, String)
pub fn throw_error(message: String) -> a

// JSON, escaping, URI & security
pub fn json_stringify(value: Erased) -> Result(String, String)
pub fn json_stringify_canonical(value: Erased) -> Result(String, String)
pub fn json_parse(raw: String) -> Result(Erased, String)
pub fn escape_json_for_script(json: String) -> String
pub fn escape_id_segment(segment: String) -> String   // [A-Za-z0-9] verbatim, else _<base36>_
pub fn encode_uri_component(s: String) -> String
pub fn decode_uri_component(s: String) -> Result(String, String)
pub fn is_blocked_url(value: String) -> Bool
pub fn is_negative_zero(x: Float) -> Bool

// Dynamic import & promise interop
pub fn dynamic_import(path: String, on_ok: fn(Erased) -> Nil, on_err: fn(String) -> Nil) -> Nil
pub fn await_promise(promise: Erased, on_ok: fn(a) -> Nil, on_err: fn(String) -> Nil) -> Nil
```

---

### 3.2 `lui/head`

Pure document head declarations and path-ordered tree/list folding.

```gleam
pub type Direction {
  Ltr
  Rtl
}

pub type HeadEntry {
  Title(String)
  TitleTemplate(String)
  TitleTemplateFn(fn(String) -> String)
  Meta(name: String, content: String)
  MetaProperty(property: String, content: String)
  MetaKeyed(key: String, name: Option(String), property: Option(String), content: String)
  Link(rel: String, href: String, attrs: List(#(String, String)), key: Option(String))
  Lang(String)
  Dir(Direction)
  JsonLd(json: String, key: Option(String))
  HtmlClass(String)
  BodyClass(String)
  HtmlData(name: String, value: String)
  BodyData(name: String, value: String)
}

pub type MetaTag {
  MetaTag(identity: String, name: Option(String), property: Option(String), content: String)
}

pub type LinkTag {
  LinkTag(identity: String, rel: String, href: String, attrs: List(#(String, String)))
}

pub type JsonLdTag {
  JsonLdTag(identity: String, json: String)
}

pub type HeadConflict {
  HeadConflict(slot: String, paths: List(String))
}

pub type HeadNode {
  HeadNode(
    path: String,
    entries: List(HeadEntry),
    reducer: Option(fn(ResolvedHead) -> ResolvedHead),
    children: List(HeadNode),
  )
}

pub type ResolvedHead {
  ResolvedHead(
    title: Option(String),
    lang: Option(String),
    dir: Option(Direction),
    metas: List(MetaTag),
    links: List(LinkTag),
    json_lds: List(JsonLdTag),
    html_classes: List(String),
    body_classes: List(String),
    html_data: List(#(String, String)),
    body_data: List(#(String, String)),
    conflicts: List(HeadConflict),
  )
}

pub fn empty_resolved() -> ResolvedHead
pub fn apply_template(template: String, title: String) -> String
pub fn fold_head(entries: List(HeadEntry)) -> ResolvedHead
pub fn fold_head_tree(root: HeadNode) -> ResolvedHead
pub fn resolved_signature(head: ResolvedHead) -> String
```

Invariants:
- `TitleTemplate` never wraps the same instance's own `Title`; it only wraps descendant titles.
- Sibling nodes in `fold_head_tree` are sorted lexicographically by `path`.
- Two siblings writing differing values to the same singleton/keyed slot unset the slot and emit a `HeadConflict`, unless an ancestor `reducer` explicitly sets that slot.
- `HtmlClass` and `BodyClass` union whitespace-separated tokens in first-seen order without conflict.
- `HtmlData` / `BodyData` ignore the reserved `data-eui` attribute.

---

### 3.3 `lui/command`

Typed effect/task commands with explicit concurrency modes (`Concurrent`, `Queue(group)`, `Switch(group)`), cancellation, `Interrupt`, `Invalidate`, and compile-time typed-error matching (`Unmatched`).

```gleam
pub type RunMode {
  Concurrent
  Queue(group: String)
  Switch(group: String)
}

pub type CommandTiming {
  Normal
  OnCommit
  OnWork
}

pub type CancelFn =
  fn() -> Nil

pub type Command(msg) {
  None
  Batch(List(Command(msg)))
  Task(
    name: String,
    mode: RunMode,
    timing: CommandTiming,
    silent: Bool,
    after_refetch_ms: Option(Int),
    invalidate_keys: List(String),
    run: fn(fn(Option(msg)) -> Nil, fn(String) -> Nil) -> CancelFn,
  )
  StreamTask(
    name: String,
    mode: RunMode,
    silent: Bool,
    run: fn(fn(Option(msg)) -> Nil, fn() -> Nil, fn(String) -> Nil) -> CancelFn,
  )
  Interrupt(name: String, group: Option(String))
  Invalidate(keys: List(String))
}

pub opaque type Unmatched(a, e)

pub fn none() -> Command(msg)
pub fn batch(commands: List(Command(msg))) -> Command(msg)
pub fn task(name: String, run: fn(fn(msg) -> Nil) -> Nil) -> Command(msg)
pub fn task_cancellable(name: String, run: fn(fn(Option(msg)) -> Nil, fn(String) -> Nil) -> CancelFn) -> Command(msg)
pub fn noop_task(name: String, run: fn() -> Nil) -> Command(msg)
pub fn stream(name: String, run: fn(fn(msg) -> Nil, fn() -> Nil, fn(String) -> Nil) -> CancelFn) -> Command(msg)
pub fn fallible_task(name: String, run: fn(fn(Result(a, e)) -> Nil, fn(String) -> Nil) -> CancelFn) -> Unmatched(a, e)
pub fn match(unmatched: Unmatched(a, e), on_ok: fn(a) -> msg, on_error: fn(e) -> msg) -> Command(msg)
pub fn unmatched_with_mode(unmatched: Unmatched(a, e), mode: RunMode) -> Unmatched(a, e)
pub fn unmatched_with_invalidate(unmatched: Unmatched(a, e), keys: List(String)) -> Unmatched(a, e)
pub fn map(cmd: Command(a), f: fn(a) -> b) -> Command(b)
pub fn as_msg(cmd: Command(a), msg: b) -> Command(b)
pub fn as_noop(cmd: Command(a)) -> Command(b)
pub fn with_mode(cmd: Command(msg), mode: RunMode) -> Command(msg)
pub fn with_timing(cmd: Command(msg), timing: CommandTiming) -> Command(msg)
pub fn on_commit(cmd: Command(msg)) -> Command(msg)
pub fn on_work(cmd: Command(msg)) -> Command(msg)
pub fn after_refetch(cmd: Command(msg), budget_ms: Int) -> Command(msg)
pub fn with_invalidate(cmd: Command(msg), keys: List(String)) -> Command(msg)
pub fn interrupt(name: String) -> Command(msg)
pub fn interrupt_group(name: String, group: String) -> Command(msg)
pub fn invalidate(keys: List(String)) -> Command(msg)
pub fn flatten(cmd: Command(msg)) -> List(Command(msg))
```

---

### 3.4 `lui/subscription`

Keyed live streams and synchronous direct host listeners with teardown-before-start diffing and stale-closure-free `map`.

```gleam
pub type Unsubscribe =
  fn() -> Nil

pub type Dep {
  StrDep(String)
  IntDep(Int)
  FloatDep(Float)
  BoolDep(Bool)
  NullDep
}

pub type Subscription(msg) {
  None
  Batch(List(Subscription(msg)))
  Sub(
    key: String,
    deps_key: String,
    start: fn(fn(ffi.Erased) -> Nil) -> Unsubscribe,
    resolve: fn(ffi.Erased) -> Option(msg),
  )
  DirectSub(
    key: String,
    deps_key: String,
    state: ffi.Erased,
    attach: fn(fn() -> ffi.Erased, fn(ffi.Erased) -> Nil) -> Unsubscribe,
    resolve: fn(ffi.Erased) -> Option(msg),
  )
}

pub fn none() -> Subscription(msg)
pub fn batch(subs: List(Subscription(msg))) -> Subscription(msg)
pub fn key_of(name: String, deps: List(Dep)) -> String
pub fn full_key(key: String, deps_key: String) -> String
pub fn make(key: String, deps_key: String, start: fn(fn(msg) -> Nil) -> Unsubscribe) -> Subscription(msg)
pub fn direct(key: String, deps_key: String, state: state, attach: fn(fn() -> state, fn(msg) -> Nil) -> Unsubscribe) -> Subscription(msg)
pub fn map(sub: Subscription(a), f: fn(a) -> b) -> Subscription(b)
pub fn as_noop(sub: Subscription(a)) -> Subscription(b)
pub fn flatten(sub: Subscription(msg)) -> List(Subscription(msg))
```

---

### 3.5 `lui/mount`

Keyed host-node mount lifecycle supporting both simple re-run-on-args-change and persistent live-update mounts, `before_commit` vs `after_commit` scheduling, and stale-closure-free `map`.

```gleam
pub type HostNode =
  ffi.HostNode

pub type Cleanup =
  fn() -> Nil

pub type MountRunner {
  SimpleMount(run: fn(HostNode, fn(ffi.Erased) -> Nil) -> Cleanup)
  LiveMount(start: fn(HostNode, fn(ffi.Erased) -> Nil) -> #(fn(String) -> Nil, Cleanup))
}

pub type Mount(msg) {
  Mount(
    name: String,
    args_key: String,
    before_commit: Bool,
    runner: MountRunner,
    resolve: fn(ffi.Erased) -> Option(msg),
    paint: Option(fn(HostNode) -> Nil),
  )
}

pub fn make(name: String, args_key: String, run: fn(HostNode, fn(msg) -> Nil) -> Cleanup) -> Mount(msg)
pub fn make_live(name: String, args_key: String, start: fn(HostNode, fn(msg) -> Nil) -> #(fn(String) -> Nil, Cleanup)) -> Mount(msg)
pub fn before_commit(m: Mount(msg)) -> Mount(msg)
pub fn with_paint(m: Mount(msg), paint: fn(HostNode) -> Nil) -> Mount(msg)
pub fn map(m: Mount(a), f: fn(a) -> b) -> Mount(b)
pub fn as_noop(m: Mount(a)) -> Mount(b)
```

---

### 3.6 `lui/step`

Pure immutable state transition builder (`Step`) and typed `SharedKey` token.

```gleam
pub opaque type SharedKey(value, owner_msg)

pub type OwnerSend {
  OwnerSend(key_id: String, message: ffi.Erased)
}

pub type ListAction {
  LoadMore(query_name: String)
  ResetQuery(query_name: String)
}

pub type Step(model, msg, event) {
  Step(
    model: model,
    commands: List(Command(msg)),
    emitted_events: List(event),
    owner_sends: List(OwnerSend),
    list_actions: List(ListAction),
    view_transition: Option(List(String)),
  )
}

pub fn shared_key(id: String) -> SharedKey(value, owner_msg)
pub fn shared_key_id(key: SharedKey(value, owner_msg)) -> String

pub fn stay(model: model) -> Step(model, msg, event)
pub fn set(model: model) -> Step(model, msg, event)
pub fn with_model(step: Step(model, msg, event), model: model) -> Step(model, msg, event)
pub fn evolve(model: model, f: fn(model) -> model) -> Step(model, msg, event)
pub fn evolve_step(step: Step(model, msg, event), f: fn(model) -> model) -> Step(model, msg, event)
pub fn run(step: Step(model, msg, event), cmd: Command(msg)) -> Step(model, msg, event)
pub fn run_all(step: Step(model, msg, event), cmds: List(Command(msg))) -> Step(model, msg, event)
pub fn emit(step: Step(model, msg, event), event: event) -> Step(model, msg, event)
pub fn emit_all(step: Step(model, msg, event), events: List(event)) -> Step(model, msg, event)
pub fn send(step: Step(model, msg, event), key: SharedKey(value, owner_msg), owner_msg: owner_msg) -> Step(model, msg, event)
pub fn load_more(step: Step(model, msg, event), query_name: String) -> Step(model, msg, event)
pub fn reset_query(step: Step(model, msg, event), query_name: String) -> Step(model, msg, event)
pub fn view_transition(step: Step(model, msg, event), types: List(String)) -> Step(model, msg, event)
pub fn combine(model: model, updaters: List(fn(model) -> Step(model, msg, event))) -> Step(model, msg, event)
pub fn map_msg(step: Step(model, a, event), f: fn(a) -> b) -> Step(model, b, event)
pub fn map_event(step: Step(model, msg, a), f: fn(a) -> b) -> Step(model, msg, b)
```

---

### 3.7 `lui/view`

Host-agnostic VDOM AST, plain-data event payloads, `Part` enhancement token, and `ViewContext`.

```gleam
pub type PropValue {
  StringProp(String)
  BoolProp(Bool)
  IntProp(Int)
  FloatProp(Float)
  ModalProp
  ErasedProp(ffi.Erased)
}

pub type Attr {
  Attribute(name: String, value: String)
  Property(name: String, value: PropValue)
  RefKey(name: String)
}

pub type PreventDefault {
  NeverPrevent
  PreventOnHandled
  PreventAlways
}

pub type EventOptions {
  EventOptions(
    prevent_default: PreventDefault,
    capture_pointer: Bool,
    drag_data: List(#(String, String)),
    effect_allowed: String,
    drop_accepts: List(String),
    drop_effect: String,
  )
}

pub type EventPayload {
  EmptyPayload
  PointerPayload(...)
  KeyPayload(...)
  InputPayload(...)
  CheckedPayload(checked: Bool, value: String)
  ValuePayload(value: String)
  FocusPayload(related_target_inside: Bool)
  ScrollPayload(...)
  SubmitPayload(submitter_name: Option(String), submitter_value: Option(String), values: List(#(String, String)))
  TogglePayload(open: Bool, new_state: String, old_state: String)
  DragPayload(...)
  PastePayload(text: String)
  CustomPayload(detail: ffi.Erased)
}

pub type EventHandler(msg) {
  EventHandler(event: String, options: EventOptions, handler: fn(EventPayload) -> Option(msg))
  StaticHandler(event: String, options: EventOptions, message: msg)
  BoundEvent(
    event: String,
    options: EventOptions,
    owner_instance_id: Int,
    owner_depth: Int,
    dispatch_erased: fn(EventPayload) -> Option(ffi.Erased),
  )
}

pub type MountHook(msg) {
  OwnMount(mount: Mount(msg))
  BoundMount(owner_instance_id: Int, owner_depth: Int, mount: Mount(ffi.Erased))
}

pub opaque type Part

pub type ChildKind {
  NormalChild(component: ffi.Erased)
  LazyChild(handle: ffi.Erased)
  FeatureChild(feature_id: String)
}

pub type ChildSpec(msg) {
  ChildSpec(
    kind: ChildKind,
    component_name: String,
    key: String,
    props: ffi.Erased,
    on_emit: Option(fn(ffi.Erased) -> Option(msg)),
    slots: List(#(String, Node(msg))),
    loading_fallback: Option(fn() -> Node(msg)),
    fallback: Option(fn(String) -> Node(msg)),
    on_failure: Option(fn(String) -> Option(msg)),
  )
}

pub type HeadlessSpec(msg) {
  HeadlessSpec(
    component: ffi.Erased,
    component_name: String,
    key: String,
    props: ffi.Erased,
    on_emit: Option(fn(ffi.Erased) -> Option(msg)),
    render: fn(ffi.Erased) -> Node(msg),
    fallback: Option(fn(String) -> Node(msg)),
    on_failure: Option(fn(String) -> Option(msg)),
  )
}

pub type KeepAlivePolicy {
  KeepAlways
  KeepWhen(predicate: fn(String, ffi.Erased, ffi.Erased) -> Bool)
}

pub type Node(msg) {
  Element(
    tag: String,
    key: Option(String),
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    events: List(EventHandler(msg)),
    mounts: List(MountHook(msg)),
    children: List(Node(msg)),
  )
  Text(content: String)
  Fragment(children: List(Node(msg)))
  Lazy(key: String, arg1: ffi.Erased, arg2: ffi.Erased, arg3: ffi.Erased, arity: Int, render: fn() -> Node(msg))
  Child(spec: ChildSpec(msg))
  Headless(spec: HeadlessSpec(msg))
  SlotOutlet(name: String)
  KeepAlive(key: String, policy: KeepAlivePolicy, child: Node(msg))
  Empty
}

pub opaque type ViewContext(msg)
```

Key exported functions in `lui/view`:
- `default_event_options()`, `prevent_default_merge(a, b)`
- `make_context(...)`, `id(ctx, name)`, `id_keyed(ctx, name, key)`, `id_of(path, name, key)`, `path(ctx)`, `slot(ctx, name)`, `read(ctx, key)`, `read_or(ctx, key, default)`, `is_running(ctx, cmd_name)`, `is_running_group(ctx, cmd_name, group)`, `instance_id(ctx)`
- `make_part(class_name, attrs, styles, bound_events, bound_mounts)`, `empty_part()`, `compose_parts(a, b)`, `apply_part(node, part)`
- `element(tag, children)`, `text(s)`, `fragment(children)`, `empty()`, `when(cond, f)`
- `lazy(key, a, render)`, `lazy2(key, a, b, render)`, `lazy3(key, a, b, c, render)`
- `keep_alive(key, child)`
- `with_key`, `with_class`, `with_classes`, `with_attr`, `with_bool_attr`, `with_prop`, `with_ref`, `with_style`, `with_event`, `with_mount`, `with_children`, `with_text`
- `normalize_children(children)`, `merge_token_lists(a, b)`, `is_token_list_attr(name)`, `is_svg_tag(tag)`, `is_void_tag(tag)`

---

### 3.8 `lui/component`

Component definitions, `HeadlessComponent`, `Logic`, `LazyComponent`, `PartContext`, `SharedKey` re-export, and child node builders.

```gleam
pub type SharedKey(value, owner_msg) = step.SharedKey(value, owner_msg)
pub type Part = view.Part

pub opaque type UpdateContext(props)
pub opaque type PartContext(msg)

pub type StateCodec(model) {
  StateCodec(
    encode: fn(model) -> Result(ffi.Erased, String),
    decode: fn(ffi.Erased) -> Result(model, String),
  )
}

pub type ReadSpec(msg) {
  ReadSpec(key_id: String, optional: Bool, on_change: Option(fn(ffi.Erased) -> Option(msg)))
}

pub type ShareSpec(props, model, msg) {
  ShareSpec(
    key_id: String,
    compute: fn(model, props) -> ffi.Erased,
    receive: Option(fn(ffi.Erased) -> Option(msg)),
    value_equal: Option(fn(ffi.Erased, ffi.Erased) -> Bool),
  )
}

pub type Component(props, model, msg, event) { ... }
pub type HeadlessComponent(props, model, msg, event, parts) { ... }
pub type Logic(props, model, msg, event) { ... }
pub type LazyState(props, model, msg, event) { LazyIdle | LazyLoading(waiters: List(fn() -> Nil)) | LazyLoaded(Component(...)) | LazyFailed(String) }
pub opaque type LazyComponent(props, model, msg, event)

pub type ChildOptions(parent_msg, child_event) {
  ChildOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    slots: List(#(String, Node(parent_msg))),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}

pub type HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}
```

Key exported functions in `lui/component`:
- Shared keys: `shared_key(id)`, `shared_key_id(key)`
- Update context: `make_update_context`, `update_props`, `update_read`, `update_read_or`
- Normal components: `new(name:, init:, update:, view:)`, `simple(name:, init:, update:, view:)`, `with_context_update`, `with_props_equal`, `with_subscriptions`, `with_head`, `with_head_reducer`, `with_read`, `with_read_optional`, `with_read_on_change`, `with_shares`, `with_shares_readonly`, `with_on_error`, `with_restore`, `with_state_codec`
- Shared logic: `logic(name:, init:, update:)`, `logic_with_context_update`, `logic_with_props_equal`, `logic_with_subscriptions`, `logic_with_head`, `logic_with_head_reducer`, `logic_with_read`, `logic_with_read_optional`, `logic_with_read_on_change`, `logic_with_shares`, `logic_with_shares_readonly`, `logic_with_restore`, `logic_with_state_codec`, `with_view(logic, view)`, `with_parts(logic, parts)`
- Headless components & parts: `new_headless(name:, init:, update:, parts:)`, `headless_with_*`, `make_part_context`, `part_id`, `part_id_keyed`, `part_path`, `part_read`, `part_read_or`, `part_is_running`, `enhance(ctx, attrs, events)`, `enhance_full(ctx, class_name, attrs, styles, events, mounts)`, `apply_part(node, part)`, `compose_parts(a, b)`
- Mounting children: `default_child_options()`, `default_headless_options()`, `child(comp, key, props, on_emit)`, `child_plain(comp, key, props)`, `child_with(comp, props, opts)`, `headless(comp, key, props, on_emit, render)`, `headless_plain(comp, key, props, render)`, `headless_with(comp, props, opts, render)`, `keep_alive_when(key, comp, predicate, child_node)`
- Lazy components: `lazy_load(name, loader)`, `preload(lazy_comp)`, `lazy_state(lazy_comp)`, `lazy_subscribe(lazy_comp, on_settled)`, `lazy_child(lazy_comp, key, props, on_emit, loading, fallback)`, `lazy_child_with(lazy_comp, props, opts, loading)`

---

### 3.9 `lui/renderer`

Host abstraction, `MountedRoot(msg)`, `MountOptions`, and shared runtime inspection types (`TreeSnapshot`, `LogEntry`, `PendingCommandInfo`).

```gleam
pub type NodeType {
  ElementNode
  TextNode
  CommentNode
  OtherNode
}

pub type EventDispatchResult {
  EventDispatchResult(handled: Bool, prevent_default: PreventDefault, capture_pointer: Bool)
}

pub type HostEventRecord {
  HostEventRecord(
    event_names: List(String),
    dispatch: fn(String, EventPayload) -> EventDispatchResult,
    options_for: fn(String) -> Option(EventOptions),
  )
}

pub type Host(host_node) {
  Host(
    create_element: fn(String) -> host_node,
    create_svg_element: fn(String) -> host_node,
    create_text: fn(String) -> host_node,
    create_comment: fn(String) -> host_node,
    create_container: fn() -> host_node,
    set_text: fn(host_node, String) -> Nil,
    set_class: fn(host_node, String) -> Nil,
    set_attr: fn(host_node, String, String) -> Nil,
    remove_attr: fn(host_node, String) -> Nil,
    set_style: fn(host_node, String, String) -> Nil,
    remove_style: fn(host_node, String) -> Nil,
    set_prop: fn(host_node, String, PropValue) -> Nil,
    remove_prop: fn(host_node, String) -> Nil,
    set_event: fn(host_node, String, EventOptions, fn(EventPayload) -> EventDispatchResult) -> Nil,
    remove_event: fn(host_node, String) -> Nil,
    clear_events: fn(host_node) -> Nil,
    set_event_record: Option(fn(host_node, Option(HostEventRecord), Bool) -> Nil),
    insert_before: fn(host_node, host_node, Option(host_node)) -> Nil,
    append_child: fn(host_node, host_node) -> Nil,
    remove_node: fn(host_node, host_node) -> Nil,
    clear_children: fn(host_node) -> Nil,
    first_child: fn(host_node) -> Option(host_node),
    next_sibling: fn(host_node) -> Option(host_node),
    parent_node: fn(host_node) -> Option(host_node),
    node_type: fn(host_node) -> NodeType,
    tag_name: fn(host_node) -> String,
    apply_head: fn(ResolvedHead) -> Nil,
    commit: fn() -> Nil,
    runs_mounts: Bool,
    tracks_controlled: Bool,
    made: Option(fn(host_node) -> Nil),
    schedule: Option(fn(fn() -> Nil) -> Nil),
    dispose_host: fn() -> Nil,
  )
}

pub type MountOptions {
  MountOptions(
    root_key: String,
    features: List(#(String, ffi.Erased)),
    on_invalidate: Option(fn(List(String)) -> Nil),
    on_list_action: Option(fn(ListAction) -> Nil),
    on_error: Option(fn(String, String, String) -> Nil),
    root_fallback: Option(fn(String) -> Node(ffi.Erased)),
    is_server: Bool,
    hydrated_state: Option(ffi.MutMap(String, ffi.Erased)),
    deferred_paths: Option(ffi.MutSet(String)),
    on_head_change: Option(fn(ResolvedHead) -> Nil),
  )
}

pub type MountedRoot(msg) {
  MountedRoot(
    send: fn(msg) -> Nil,
    flush_sync: fn() -> Nil,
    dispose: fn() -> Nil,
    on_adopted: fn(fn() -> Nil) -> Nil,
    is_adopted: fn() -> Bool,
    get_head: fn() -> ResolvedHead,
    internal_tree: ffi.Erased,
  )
}

// Shared snapshot & inspection types (used by runtime, server, test_host)
pub type SnapshotNode {
  SnapText(content: String)
  SnapElement(
    tag: String,
    is_svg: Bool,
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    children: List(SnapshotNode),
  )
  SnapInstance(
    path: String,
    bare: Bool,
    failed: Bool,
    deferred: Bool,
    encoded_state: Option(ffi.Erased),
    children: List(SnapshotNode),
  )
  SnapFragment(children: List(SnapshotNode))
  SnapEmpty
}

pub type TreeSnapshot {
  TreeSnapshot(
    root_path: String,
    root_key: String,
    root_node: SnapshotNode,
    head: ResolvedHead,
    states: List(#(String, ffi.Erased)),
    deferred: List(String),
    kept: List(#(String, List(#(String, ffi.Erased)))),
  )
}

pub type LogKind {
  LogMounted
  LogUnmounted
  LogMessage
  LogCommandStarted
  LogCommandCompleted
  LogCommandInterrupted
  LogSubscriptionStarted
  LogSubscriptionStopped
  LogSharedUpdated
  LogEmitted
  LogKept
  LogDrawn
  LogFailed
}

pub type LogEntry {
  LogEntry(seq: Int, path: String, kind: LogKind, detail: String)
}

pub type PendingCommandInfo {
  PendingCommandInfo(path: String, name: String, group: Option(String), status: String)
}

pub fn default_mount_options() -> MountOptions
pub fn send(root: MountedRoot(msg), msg: msg) -> Nil
pub fn flush_sync(root: MountedRoot(msg)) -> Nil
pub fn dispose(root: MountedRoot(msg)) -> Nil
pub fn on_adopted(root: MountedRoot(msg), cb: fn() -> Nil) -> Nil
pub fn is_adopted(root: MountedRoot(msg)) -> Bool
pub fn head(root: MountedRoot(msg)) -> ResolvedHead
pub fn is_controlled_prop(name: String) -> Bool
pub fn is_blocked_url_attr(name: String) -> Bool
```

---

## 4. Frozen Cross-Module Contracts for Phase 3 Agents

All four Phase 3 agents MUST implement and call these exact module names, types, and signatures.

### 4.1 Agent 1 — `lui/runtime`, `lui/html`, `lui/browser_host`

#### `lui/runtime`
```gleam
pub fn mount_root(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> MountedRoot(msg)

pub fn hydrate_root(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> MountedRoot(msg)

pub fn snapshot_tree(root: MountedRoot(msg)) -> TreeSnapshot
pub fn mark_adopted(root: MountedRoot(msg)) -> Nil
pub fn get_root_model(root: MountedRoot(msg)) -> ffi.Erased
pub fn set_root_props(root: MountedRoot(msg), props: props) -> Nil
pub fn get_emitted(root: MountedRoot(msg)) -> List(ffi.Erased)
pub fn get_log(root: MountedRoot(msg)) -> List(LogEntry)
pub fn get_pending_commands(root: MountedRoot(msg)) -> List(PendingCommandInfo)
```

Runtime invariants required:
- **Path addressing**: Root segment is `escape_segment(name) <> "[" <> escape_segment(root_key) <> "]"`; child segment is `parent_path <> "/" <> segment`; slot segment is `receiver_path <> "/[" <> escape_segment(slot_name) <> "]"`.
- **Enter/leave & command drain**: `send` increments `entered`; commands issued during `init`/`update` queue into `starts` and start inline (up to 100) when outermost `entered` exits.
- **`render_above`**: Before `update` runs on any instance, synchronously renders any dirty ancestors top-down so `props` are always fresh.
- **Flush ordering**: Coalesced onto first microtask (`schedule_microtask`, `hops === 0`). Loop drains `KeepAlive` parking -> `shares` `on_change` rounds -> `before_commit` mounts -> sorts dirty instances shallowest-depth first (`depth` ascending) -> renders/patches -> idle `head` fold -> `host.commit()` -> `after_commit` mounts & `OnCommit` commands.
- **Keyed reconciliation (`patch_list`)**: 0->N fast append, N->0 `release` + `clear_children`, 1->1 inline Text/Element patch, two-ended prefix/suffix scan, `MutMap` + `Int32Vec` duplicate-key chain, `whole && gone == olds.length` O(1) `clear_children` wipe (`replace1k`), `!moved` linear insert, `moved` `O(M log M)` LIS minimal moves.
- **`live` refcount**: O(1) `release` skip when `owner.live == 0` (plain HTML/text subtrees).
- **`Lazy` memoization**: O(1) `ffi.identical` check on `arg1`..`arg3` by `arity`; skips subtree diff on hit.
- **Props-equality skip**: Compares `props_equal` (or `ffi.identical || a == b`); skips child re-render when equal while still refreshing `SlotOutlet`s.
- **Headless `parts` layering**: Sorts `BoundEvent`s and `BoundMount`s deepest `owner_depth` first, consumer last; merges `PreventDefault` (`PreventAlways > PreventOnHandled > NeverPrevent`).
- **Shared state (`shares`/`reads`/`step.send`)**: Direct `owning.readers` dirty marking (O(readers), never touches non-reader ancestors/siblings); `step.send` delivers to nearest enclosing owner matching `key_id` by longest path prefix (crossing slots); 100-round cycle guard.
- **KeepAlive**: Parks unrendered kept child nodes into `host.create_container()`, detaches mounts, preserves model/commands/subscriptions, re-attaches DOM nodes on re-render, evaluates `KeepWhen` predicate for eviction.
- **Command modes**: `Concurrent` starts immediately; `Switch(group)` interrupts all non-stopping runs in `(name, group)` and queues while prior `stopping` cleanup completes; `Queue(group)` runs strictly FIFO; `Interrupt` cancels matching runs; unmount cancels all active runs.
- **Subscriptions**: Strict teardown-before-start on `full_key` diff; unchanged `full_key` stays alive updating `resolve_ref` and `DirectSub` `state_ref` in place.
- **Error boundaries**: Wraps `init`/`update`/`view`/`parts`/`subscriptions` in `ffi.try_call`; closes failed subtree, swaps to `fallback(err)` (or `root_fallback`), fires `on_failure`, reports via `on_error`.

#### `lui/browser_host`
```gleam
pub type DomNode

pub fn make_host(container: DomNode) -> Host(DomNode)
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
) -> MountedRoot(msg)
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: MountOptions,
) -> MountedRoot(msg)
pub fn mount_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
) -> Result(MountedRoot(msg), String)
pub fn query_selector(selector: String) -> Option(DomNode)
pub fn get_element_by_id(id: String) -> Option(DomNode)
pub fn to_dom_node(node: mount.HostNode) -> Result(DomNode, String)
pub fn to_host_node(node: DomNode) -> mount.HostNode
```

Browser DOM invariants required:
- Delegated capture listeners on `container` (`listening: Set<string>`) + private `Symbol()` expando `node[record]` via `set_event_record` for bubbling events, walking `composedPath()` and stopping at the first node returning `handled === true`.
- Direct (non-delegated) events (`DIRECT_EVENTS = {focus, blur, scroll, load, error, mouseenter, mouseleave, pointerenter, pointerleave, toggle, close, cancel}`, centralized in `lui/internal/policy`) attach native direct listeners per subscribed element instead of container delegation.
- **`mouseenter` / `mouseleave` semantics**: `mouseenter` and `mouseleave` use native direct listeners on each subscribed element, not root delegation or synthetic ancestor bubbling. Crossing several element boundaries can produce a separate native event for each boundary crossed. Moving between descendants of the same ancestor does not itself leave and re-enter that ancestor. In TestHost/Scene, firing one of these events targets only the selected node; it does not simulate pointer movement across a hierarchy.
- `pointermove` rAF coalescing; form `submit` auto-prevent when handled or `method="dialog"`; drag/drop `dataTransfer` & `dropTarget` handling.
- Controlled props (`value`, `checked`, `selected`, `open`, `popoverOpen`): skip no-op writes, defer during IME composition (`compositionstart`/`compositionend`), preserve selection/caret on focused input/textarea via `beforeinput` + LCP/LCS mapping, revert rejected edits via `restoreSoon`, apply `<dialog>` `showModal()` & `[popover]` in document order during `commit()` while preserving scroll, close open modals before removal/clear.
- `insertBefore` uses `parent.moveBefore` when available (else restores focus if dropped to `document.body`).
- `document.head` sync with refcounted shell baseline capture, `data-eui` markers, and restoration on final dispose.
- URL XSS sanitization (`ffi.is_blocked_url`) on dangerous attrs/props.

#### `lui/html`
```gleam
// Pipe-friendly HTML element builders (all standard container tags, void tags, and SVG tags)
pub fn div(children: List(Node(msg))) -> Node(msg)
pub fn span(children: List(Node(msg))) -> Node(msg)
pub fn button(children: List(Node(msg))) -> Node(msg)
pub fn a(children: List(Node(msg))) -> Node(msg)
pub fn p(children: List(Node(msg))) -> Node(msg)
pub fn h1(children: List(Node(msg))) -> Node(msg)
// ... all 89 HTML container tags, 9 void tags (br, col, hr, img, input, source, textarea, track, wbr), 25 SVG tags (svg, g, path, circle, rect, line, svg_text, ...)
pub fn input() -> Node(msg)
pub fn textarea() -> Node(msg)
pub fn img() -> Node(msg)
pub fn text(s: String) -> Node(msg)
pub fn custom_element(tag: String, children: List(Node(msg))) -> Node(msg)

// Modifiers (pipeable on Node(msg))
pub fn key(node: Node(msg), k: String) -> Node(msg)
pub fn class(node: Node(msg), name: String) -> Node(msg)
pub fn class_list(node: Node(msg), classes: List(#(String, Bool))) -> Node(msg)
pub fn id(node: Node(msg), id_val: String) -> Node(msg)
pub fn attr(node: Node(msg), name: String, value: String) -> Node(msg)
pub fn bool_attr(node: Node(msg), name: String, enabled: Bool) -> Node(msg)
pub fn style(node: Node(msg), name: String, value: String) -> Node(msg)
pub fn styles(node: Node(msg), pairs: List(#(String, String))) -> Node(msg)
pub fn data(node: Node(msg), name: String, value: String) -> Node(msg)
pub fn role(node: Node(msg), r: String) -> Node(msg)
pub fn aria(node: Node(msg), name: String, value: String) -> Node(msg)
pub fn disabled(node: Node(msg), is_disabled: Bool) -> Node(msg)
pub fn hidden(node: Node(msg), is_hidden: Bool) -> Node(msg)
pub fn href(node: Node(msg), url: String) -> Node(msg)
pub fn src(node: Node(msg), url: String) -> Node(msg)
pub fn type_(node: Node(msg), t: String) -> Node(msg)
pub fn placeholder(node: Node(msg), text: String) -> Node(msg)
pub fn name(node: Node(msg), n: String) -> Node(msg)
pub fn for_(node: Node(msg), id_val: String) -> Node(msg)
pub fn tabindex(node: Node(msg), idx: Int) -> Node(msg)
pub fn ref_(node: Node(msg), ref_name: String) -> Node(msg)

// Controlled props
pub fn value(node: Node(msg), val: String) -> Node(msg)
pub fn checked(node: Node(msg), is_checked: Bool) -> Node(msg)
pub fn selected(node: Node(msg), is_selected: Bool) -> Node(msg)
pub fn open(node: Node(msg), is_open: Bool) -> Node(msg)
pub fn modal(node: Node(msg), is_modal: Bool) -> Node(msg)
pub fn popover(node: Node(msg), mode: String, is_open: Bool) -> Node(msg)

// Events (both static message fast-path and payload-receiving Option(msg) handlers)
pub fn on_click(node: Node(msg), msg: msg) -> Node(msg)
pub fn on_click_with(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_input(node: Node(msg), handler: fn(String) -> msg) -> Node(msg)
pub fn on_input_opt(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_change(node: Node(msg), handler: fn(String) -> msg) -> Node(msg)
pub fn on_checked(node: Node(msg), handler: fn(Bool) -> msg) -> Node(msg)
pub fn on_submit(node: Node(msg), msg: msg) -> Node(msg)
pub fn on_submit_with(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_keydown(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_keyup(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_focus(node: Node(msg), msg: msg) -> Node(msg)
pub fn on_blur(node: Node(msg), msg: msg) -> Node(msg)
pub fn on_pointerdown(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_pointermove(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_pointerup(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_scroll(node: Node(msg), handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn on_toggle(node: Node(msg), handler: fn(Bool) -> msg) -> Node(msg)
pub fn on(node: Node(msg), event: String, opts: EventOptions, handler: fn(EventPayload) -> Option(msg)) -> Node(msg)
pub fn draggable(node: Node(msg), data: List(#(String, String)), effect_allowed: String) -> Node(msg)
pub fn drop_target(node: Node(msg), accepts: List(String), drop_effect: String) -> Node(msg)
pub fn on_mount(node: Node(msg), m: Mount(msg)) -> Node(msg)
pub fn with_part(node: Node(msg), part: Part) -> Node(msg)
pub fn children(node: Node(msg), kids: List(Node(msg))) -> Node(msg)
pub fn text_child(node: Node(msg), s: String) -> Node(msg)
```

---

### 4.2 Agent 2 — `lui/internal/markers`, `lui/server`, `lui/hydrate`

#### `lui/internal/markers`
```gleam
pub type Marker {
  OpenMarker(path: String)
  CloseMarker(path: String)
}

pub fn escape_marker_path(path: String) -> String
pub fn unescape_marker_path(escaped: String) -> String
pub fn open_comment(path: String) -> String     // "<!--[" <> escaped <> "-->"
pub fn close_comment(path: String) -> String    // "<!--]" <> escaped <> "-->"
pub fn open_data(path: String) -> String        // "[" <> escaped
pub fn close_data(path: String) -> String       // "]" <> escaped
pub fn parse_data(data: String) -> Option(Marker)
```

#### `lui/server`
```gleam
pub type ServerOptions {
  ServerOptions(
    root_key: String,
    features: List(#(String, ffi.Erased)),
    include_props: Bool,
    is_static: Bool,
  )
}

pub type RenderResult {
  RenderResult(
    html: String,
    head: ResolvedHead,
    head_html: String,
    html_attrs: String,
    body_attrs: String,
    state_json: String,
  )
}

pub fn default_options() -> ServerOptions
pub fn render_to_html(
  comp: Component(props, model, msg, event),
  props: props,
) -> RenderResult
pub fn render_to_html_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ServerOptions,
) -> RenderResult
pub fn serialize_state_json(snapshot: TreeSnapshot, is_static: Bool) -> String
pub fn render_head_tags(head: ResolvedHead) -> #(String, String, String)
```

#### `lui/hydrate`
```gleam
pub type HydrateOptions {
  HydrateOptions(
    root_key: String,
    features: List(#(String, ffi.Erased)),
    state_json: Option(String),
    on_error: Option(fn(String, String, String) -> Nil),
  )
}

pub type ParsedState {
  ParsedState(
    root_key: String,
    is_static: Bool,
    states: ffi.MutMap(String, ffi.Erased),
    deferred: ffi.MutSet(String),
  )
}

pub fn default_options() -> HydrateOptions
pub fn parse_state(state_json: String) -> Result(ParsedState, String)
pub fn hydrate(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  state_json: String,
) -> MountedRoot(msg)
pub fn hydrate_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: HydrateOptions,
) -> MountedRoot(msg)
```

---

### 4.3 Agent 3 — Ecosystem Modules

#### `lui/feature`
```gleam
pub opaque type Feature(props, event)

pub fn define(name: String) -> Feature(props, event)
pub fn name(feat: Feature(props, event)) -> String
pub fn id(feat: Feature(props, event)) -> String
pub fn provide(
  opts: MountOptions,
  feat: Feature(props, event),
  comp: Component(props, model, msg, event),
) -> MountOptions
pub fn render(
  feat: Feature(props, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg)
```

#### `lui/async_result`
```gleam
pub type Cause(e) {
  Fail(e)
  Defect(String)
  Interrupted
}

pub type AsyncResult(a, e) {
  Initial(waiting: Bool)
  Success(value: a, timestamp: Int, waiting: Bool)
  Failure(cause: Cause(e), previous: Option(#(a, Int)), waiting: Bool)
}

pub fn initial(waiting: Bool) -> AsyncResult(a, e)
pub fn success(value: a, timestamp: Int) -> AsyncResult(a, e)
pub fn success_waiting(value: a, timestamp: Int) -> AsyncResult(a, e)
pub fn failure(cause: Cause(e), previous: Option(#(a, Int)), waiting: Bool) -> AsyncResult(a, e)
pub fn fail(err: e) -> AsyncResult(a, e)
pub fn fail_with_previous(err: e, prev: AsyncResult(a, e)) -> AsyncResult(a, e)
pub fn is_initial(r: AsyncResult(a, e)) -> Bool
pub fn is_success(r: AsyncResult(a, e)) -> Bool
pub fn is_failure(r: AsyncResult(a, e)) -> Bool
pub fn is_waiting(r: AsyncResult(a, e)) -> Bool
pub fn value(r: AsyncResult(a, e)) -> Option(a)
pub fn error(r: AsyncResult(a, e)) -> Option(e)
pub fn get_or_else(r: AsyncResult(a, e), default: a) -> a
pub fn map(r: AsyncResult(a, e), f: fn(a) -> b) -> AsyncResult(b, e)
pub fn flat_map(r: AsyncResult(a, e), f: fn(a) -> AsyncResult(b, e)) -> AsyncResult(b, e)
pub fn all(results: List(AsyncResult(a, e))) -> AsyncResult(List(a), e)
pub fn match(r: AsyncResult(a, e), on_initial: fn(Bool) -> b, on_failure: fn(Cause(e), Option(a), Bool) -> b, on_success: fn(a, Bool) -> b) -> b
pub fn match_with_waiting(r: AsyncResult(a, e), on_waiting: fn() -> b, on_error: fn(e) -> b, on_defect: fn(String) -> b, on_success: fn(a) -> b) -> b
pub fn same_result(a: AsyncResult(v, e), b: AsyncResult(v, e)) -> Bool
```

#### `lui/query` & `lui/query_persistence`
```gleam
pub type QueryTag { QueryTag(name: String) }
pub type InvalidateTarget {
  WholeQuery(name: String)
  ExactEntry(name: String, args_key: String)
  ByTag(tag: String)
}
pub type More(e) { MoreEnd | MoreAvailable | MoreLoading | MoreFailed(e) }
pub opaque type QueryDef(args, value, e)
pub opaque type QueryCache

pub fn cache_new() -> QueryCache
pub fn cache_new_server() -> QueryCache
pub fn define(
  name: String,
  encode_args: fn(args) -> String,
  stale_time_ms: Int,
  idle_ttl_ms: Int,
  tags: List(String),
  fetch: fn(args, fn(Result(value, e)) -> Nil, fn(String) -> Nil) -> fn() -> Nil,
) -> QueryDef(args, value, e)
pub fn get(cache: QueryCache, def: QueryDef(args, value, e), args: args, on_result: fn(Result(value, e)) -> Nil) -> fn() -> Nil
pub fn prefetch(cache: QueryCache, def: QueryDef(args, value, e), args: args) -> Nil
pub fn peek(cache: QueryCache, def: QueryDef(args, value, e), args: args) -> AsyncResult(value, e)
pub fn watch(cache: QueryCache, def: QueryDef(args, value, e), args: args, on_change: fn(AsyncResult(value, e)) -> Nil) -> fn() -> Nil
pub fn watch_subscription(cache: QueryCache, def: QueryDef(args, value, e), args: args, to_msg: fn(AsyncResult(value, e)) -> msg) -> Subscription(msg)
pub fn set_value(cache: QueryCache, def: QueryDef(args, value, e), args: args, value: value) -> Nil
pub fn invalidate(cache: QueryCache, target: InvalidateTarget) -> Nil
pub fn invalidate_keys(cache: QueryCache, keys: List(String)) -> Nil
pub fn patch_optimistic(cache: QueryCache, run_id: Int, def: QueryDef(args, value, e), args: args, f: fn(value) -> value) -> Nil
pub fn rollback_optimistic(cache: QueryCache, run_id: Int) -> Nil
pub fn confirm_optimistic(cache: QueryCache, run_id: Int) -> Nil
pub fn hold_render_pass(cache: QueryCache) -> fn() -> Nil
pub fn set_visible(cache: QueryCache, visible: Bool) -> Nil
pub fn set_online(cache: QueryCache, online: Bool) -> Nil
pub fn dehydrate(cache: QueryCache) -> String
pub fn hydrate(cache: QueryCache, raw_json: String, is_static: Bool) -> Nil
pub fn close_hydration_window(cache: QueryCache) -> Nil
pub fn attach_to_mount_options(opts: MountOptions, cache: QueryCache) -> MountOptions
pub fn dispose(cache: QueryCache) -> Nil
```

#### `lui/route`, `lui/router`, `lui/router_stack`, `lui/browser_router`
```gleam
// lui/route
pub opaque type Route(a)
pub type Resolved(a) {
  Resolved(route: a, redirected: Bool, not_found: Bool, invalid_search: List(String))
}
pub fn table(entries: List(RouteEntry(a)), redirects: List(RedirectEntry(a))) -> Route(a)
pub fn entry(name: String, pattern: String, decode: fn(Dict(String, String), Dict(String, List(String))) -> Result(#(a, List(String)), Nil), encode: fn(a) -> Option(#(Dict(String, String), List(#(String, String))))) -> RouteEntry(a)
pub fn redirect(pattern: String, target: fn(Dict(String, String), Dict(String, List(String))) -> Option(a)) -> RedirectEntry(a)
pub fn set_base(table: Route(a), base: String) -> Route(a)
pub fn base(table: Route(a)) -> String
pub fn resolve(table: Route(a), href: String) -> Option(Resolved(a))
pub fn parse(table: Route(a), href: String) -> Option(a)
pub fn print(table: Route(a), route: a) -> String
pub fn print_path(table: Route(a), route: a) -> String
pub fn href(table: Route(a), route: a) -> String

// lui/router
pub type NavAction { NavInitial | NavPush | NavReplace | NavPop }
pub type Outcome { Navigated | Blocked }
pub type PatchOutcome { PatchNavigated | PatchBlocked | PatchStale }
pub type Location(a) { Location(route: a, url: String, hash: String, action: NavAction, seq: Int, index: Int) }
pub type Attempt { AttemptNavigate(href: String, replace: Bool) | AttemptLoad(href: String) | AttemptGo(index: Int) }
pub type HistoryPort { ... }
pub opaque type Router(a)

pub fn memory(routes: Route(a), initial_url: String) -> Router(a)
pub fn static(routes: Route(a), url: String) -> Router(a)
pub fn make(routes: Route(a), history: HistoryPort) -> Router(a)
pub fn current(router: Router(a)) -> Location(a)
pub fn push(router: Router(a), route: a) -> Outcome
pub fn replace(router: Router(a), route: a) -> Outcome
pub fn push_href(router: Router(a), href: String) -> Outcome
pub fn replace_href(router: Router(a), href: String) -> Outcome
pub fn patch_search(router: Router(a), next_route: a, replace_history: Bool) -> PatchOutcome
pub fn back(router: Router(a)) -> Outcome
pub fn forward(router: Router(a)) -> Outcome
pub fn go(router: Router(a), delta: Int) -> Outcome
pub fn block(router: Router(a), key: String, on_attempt: fn(Attempt) -> Nil) -> fn() -> Nil
pub fn retry(router: Router(a), attempt: Attempt) -> Outcome
pub fn subscription(router: Router(a), to_msg: fn(Location(a)) -> msg) -> Subscription(msg)
pub fn push_cmd(router: Router(a), route: a, to_msg: fn(Outcome) -> msg) -> Command(msg)
pub fn replace_cmd(router: Router(a), route: a, to_msg: fn(Outcome) -> msg) -> Command(msg)
pub fn back_cmd(router: Router(a), to_msg: fn(Outcome) -> msg) -> Command(msg)
pub fn forward_cmd(router: Router(a), to_msg: fn(Outcome) -> msg) -> Command(msg)
pub fn dispose(router: Router(a)) -> Nil
```

#### `lui/validation` & `lui/virtualizer`
- `lui/validation`: Pure Foldkit-style form validation preserving the 4-state `FieldState` (`NotValidated | Validating | Valid | Invalid(List(String))`), `Mode` (`OnChange | OnBlur | OnSubmit`), `ErrorMode` (`FirstError | AllErrors`), unmasked acceptability vs mode-masked display, `rejected` always shown and cleared on `change`, `passes`, `checklist`, and external `AsyncResult(List(String), Nil)` checks.
- `lui/virtualizer`: 100% pure headless layout/scroll arithmetic (`init`, `restore`, `update`, `plan`, `target_of`, `aligned_start`, `within`, `same`) with `epoch` cache invalidation, running average size estimation, flow multi-lane + gap support, overscan + directional lead + focus neighbor + sticky merged ranges, `Bounds` gating, and `follow_end`.

---

### 4.4 Agent 4 — 4-Level Testing Pyramid

#### `lui/testing/locator` & `lui/testing/html_locator`
```gleam
pub type LocatorNode {
  LocElement(tag: String, class_name: String, attrs: List(Attr), children: List(LocatorNode))
  LocText(content: String)
}
pub opaque type Locator

pub fn from_view_node(node: Node(msg)) -> LocatorNode
pub fn text(s: String) -> Locator
pub fn text_exact(s: String) -> Locator
pub fn attr(name: String) -> Locator
pub fn attr_eq(name: String, value: String) -> Locator
pub fn class_name(name: String) -> Locator
pub fn test_id(id: String) -> Locator
pub fn tag(name: String) -> Locator
pub fn inside(container: Locator, target: Locator) -> Locator
pub fn and(locators: List(Locator)) -> Locator
pub fn not(loc: Locator) -> Locator
pub fn all(root: LocatorNode, loc: Locator) -> List(LocatorNode)
pub fn query(root: LocatorNode, loc: Locator) -> Result(Option(LocatorNode), String)
pub fn get(root: LocatorNode, loc: Locator) -> Result(LocatorNode, String)

// lui/testing/html_locator
pub fn role(role_name: String) -> Locator
pub fn role_named(role_name: String, name: String) -> Locator
pub fn label(text: String) -> Locator
pub fn placeholder(text: String) -> Locator
pub fn role_of(node: LocatorNode) -> Option(String)
pub fn name_of(root: LocatorNode, node: LocatorNode) -> String
```

#### `lui/testing/test_host`
```gleam
pub type FlushMode { Queued | First | Last | Seeded(Int) }
pub opaque type TestNode
pub opaque type TestHostEnv
pub type TestRoot(props, model, msg, event) { ... }

pub fn new_env(flush: FlushMode) -> TestHostEnv
pub fn mount(env: TestHostEnv, comp: Component(props, model, msg, event), props: props) -> TestRoot(props, model, msg, event)
pub fn mount_with(env: TestHostEnv, comp: Component(props, model, msg, event), props: props, opts: MountOptions) -> TestRoot(props, model, msg, event)
pub fn settle(env: TestHostEnv) -> Result(Nil, String)
pub fn send(root: TestRoot(p, m, msg, e), msg: msg) -> Nil
pub fn set_props(root: TestRoot(p, m, msg, e), props: p) -> Nil
pub fn model(root: TestRoot(p, m, msg, e)) -> m
pub fn head(root: TestRoot(p, m, msg, e)) -> ResolvedHead
pub fn root_node(root: TestRoot(p, m, msg, e)) -> LocatorNode
pub fn text(root: TestRoot(p, m, msg, e)) -> String
pub fn fire(root: TestRoot(p, m, msg, e), loc: Locator, event: String, payload: EventPayload) -> Result(Bool, String)
pub fn commits(env: TestHostEnv) -> Int
pub fn operations(env: TestHostEnv) -> List(String)
pub fn expect_problem(env: TestHostEnv, substring: String) -> Result(Nil, String)
pub fn dispose(root: TestRoot(p, m, msg, e)) -> Result(Nil, String)
```

#### `lui/testing/story`, `lui/testing/scene`, `lui/testing/case_`, `lui/testing/play`
```gleam
// lui/testing/story (pure init/update cursor with Acknowledgement Rule + BFS explore)
pub opaque type Story(props, model, msg, event)
pub fn start(comp: Component(props, model, msg, event), props: props) -> Story(props, model, msg, event)
pub fn given(s: Story(p, m, msg, e), model: m) -> Story(p, m, msg, e)
pub fn props(s: Story(p, m, msg, e), next_props: p) -> Story(p, m, msg, e)
pub fn shared(s: Story(p, m, msg, e), key: SharedKey(v, o), value: v) -> Story(p, m, msg, e)
pub fn send(s: Story(p, m, msg, e), msg: msg) -> Story(p, m, msg, e)
pub fn resolve_command(s: Story(p, m, msg, e), name: String, msg: msg) -> Story(p, m, msg, e)
pub fn fail_command(s: Story(p, m, msg, e), name: String, reason: String) -> Story(p, m, msg, e)
pub fn keep_pending(s: Story(p, m, msg, e), name: String) -> Story(p, m, msg, e)
pub fn expect_emitted(s: Story(p, m, msg, e), event: e) -> Story(p, m, msg, e)
pub fn expect_sent(s: Story(p, m, msg, e), key: SharedKey(v, o), msg: o) -> Story(p, m, msg, e)
pub fn expect_model(s: Story(p, m, msg, e), check: fn(m) -> Bool) -> Story(p, m, msg, e)
pub fn model(s: Story(p, m, msg, e)) -> m
pub fn finish(s: Story(p, m, msg, e)) -> Result(m, String)
pub fn explore(comp: Component(p, m, msg, e), props: p, messages: fn(m) -> List(msg), invariant: fn(m) -> Bool, max_depth: Int, max_states: Int) -> Result(Int, List(msg))

// lui/testing/scene (pure view-driven single-component tester with Acknowledgement Rule)
pub opaque type Scene(props, model, msg, event)
pub fn start(comp: Component(props, model, msg, event), props: props) -> Scene(props, model, msg, event)
pub fn start_with_slots(comp: Component(p, m, msg, e), props: p, slots: List(#(String, Node(msg)))) -> Scene(p, m, msg, e)
pub fn click(s: Scene(p, m, msg, e), loc: Locator) -> Scene(p, m, msg, e)
pub fn fire(s: Scene(p, m, msg, e), loc: Locator, event: String, payload: EventPayload) -> Scene(p, m, msg, e)
pub fn expect_exists(s: Scene(p, m, msg, e), loc: Locator) -> Scene(p, m, msg, e)
pub fn expect_absent(s: Scene(p, m, msg, e), loc: Locator) -> Scene(p, m, msg, e)
pub fn expect_text(s: Scene(p, m, msg, e), loc: Locator, expected: String) -> Scene(p, m, msg, e)
pub fn expect_attr(s: Scene(p, m, msg, e), loc: Locator, name: String, expected: String) -> Scene(p, m, msg, e)
pub fn expect_count(s: Scene(p, m, msg, e), loc: Locator, count: Int) -> Scene(p, m, msg, e)
pub fn expect_ignored(s: Scene(p, m, msg, e)) -> Scene(p, m, msg, e)
pub fn expect_default_prevented(s: Scene(p, m, msg, e)) -> Scene(p, m, msg, e)
pub fn finish(s: Scene(p, m, msg, e)) -> Result(Nil, String)

// lui/testing/case_
pub type Case(props, model, msg, event) {
  Case(
    name: String,
    component: Component(props, model, msg, event),
    props: props,
    initial_messages: List(msg),
    features: List(#(String, ffi.Erased)),
  )
}

// lui/testing/play (live multi-component integration driver over TestHost)
pub opaque type Play(props, model, msg, event)
pub fn make(comp: Component(props, model, msg, event), props: props) -> Play(props, model, msg, event)
pub fn make_with(comp: Component(props, model, msg, event), props: props, opts: MountOptions) -> Play(props, model, msg, event)
pub fn from_case(c: Case(props, model, msg, event)) -> Play(props, model, msg, event)
pub fn click(p: Play(pr, m, msg, e), loc: Locator) -> Play(pr, m, msg, e)
pub fn fire(p: Play(pr, m, msg, e), loc: Locator, event: String, payload: EventPayload) -> Play(pr, m, msg, e)
pub fn type_text(p: Play(pr, m, msg, e), loc: Locator, value: String) -> Play(pr, m, msg, e)
pub fn submit(p: Play(pr, m, msg, e), loc: Locator) -> Play(pr, m, msg, e)
pub fn expect_exists(p: Play(pr, m, msg, e), loc: Locator) -> Play(pr, m, msg, e)
pub fn expect_absent(p: Play(pr, m, msg, e), loc: Locator) -> Play(pr, m, msg, e)
pub fn expect_text(p: Play(pr, m, msg, e), loc: Locator, expected: String) -> Play(pr, m, msg, e)
pub fn expect_value(p: Play(pr, m, msg, e), loc: Locator, expected: String) -> Play(pr, m, msg, e)
pub fn expect_checked(p: Play(pr, m, msg, e), loc: Locator, expected: Bool) -> Play(pr, m, msg, e)
pub fn expect_ignored(p: Play(pr, m, msg, e)) -> Play(pr, m, msg, e)
pub fn finish(p: Play(pr, m, msg, e)) -> Result(Nil, String)
```
