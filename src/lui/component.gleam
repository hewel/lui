import gleam/list
import gleam/option.{type Option, None, Some}
import lui/head.{type HeadEntry, type ResolvedHead}
import lui/internal/ffi.{type Erased, type Ref}
import lui/internal/share_engine
import lui/internal/sub_engine
import lui/mount.{type Mount}
import lui/step.{type Step}
import lui/subscription.{type Subscription}
import lui/view.{
  type Attr, type EventHandler, type Node, BoundEvent, BoundMount, Child,
  ChildSpec, EventHandler, Headless, HeadlessSpec, KeepAlive, KeepWhen,
  LazyChild, NormalChild, StaticHandler,
}

/// Re-exported typed shared-state channel token (`step.SharedKey`).
pub type SharedKey(value, owner_msg) =
  step.SharedKey(value, owner_msg)

/// Re-exported opaque headless part enhancement token (`view.Part`).
pub type Part =
  view.Part

/// Create a typed `SharedKey` with a unique identifier.
pub fn shared_key(id: String) -> SharedKey(value, owner_msg) {
  step.shared_key(id)
}

/// Read the unique identifier of a `SharedKey`.
pub fn shared_key_id(key: SharedKey(value, owner_msg)) -> String {
  step.shared_key_id(key)
}

/// Context passed to advanced `update` handlers (`with_context_update`) providing
/// fresh `props` and read access to enclosing shared state.
pub opaque type UpdateContext(props) {
  UpdateContext(props: props, read_shared: fn(String) -> Option(Erased))
  LiveUpdateContext(props: props, instance: ffi.ContextInstance)
}

/// Construct an `UpdateContext` (used by `lui/runtime` and `lui/testing/story`).
pub fn make_update_context(
  props: props,
  read_shared: fn(String) -> Option(Erased),
) -> UpdateContext(props) {
  UpdateContext(props: props, read_shared: read_shared)
}

/// Construct a zero-closure live `UpdateContext` capturing `props` for this update.
pub fn make_live_update_context(
  props: props,
  instance: ffi.ContextInstance,
) -> UpdateContext(props) {
  LiveUpdateContext(props: props, instance: instance)
}

/// Read the latest `props` from an `UpdateContext`.
pub fn update_props(ctx: UpdateContext(props)) -> props {
  ctx.props
}

/// Read the latest value from the nearest enclosing shared-state owner for `key`.
pub fn update_read(
  ctx: UpdateContext(props),
  key: SharedKey(value, owner_msg),
) -> Option(value) {
  let raw_opt = case ctx {
    LiveUpdateContext(instance: instance, ..) ->
      ffi.call_share_read(instance, step.shared_key_id(key))
    UpdateContext(read_shared: read_shared, ..) ->
      read_shared(step.shared_key_id(key))
  }
  case raw_opt {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

/// Read shared state inside `update` with a fallback default value.
pub fn update_read_or(
  ctx: UpdateContext(props),
  key: SharedKey(value, owner_msg),
  default: value,
) -> value {
  let raw_opt = case ctx {
    LiveUpdateContext(instance: instance, ..) ->
      ffi.call_share_read(instance, step.shared_key_id(key))
    UpdateContext(read_shared: read_shared, ..) ->
      read_shared(step.shared_key_id(key))
  }
  case raw_opt {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

/// Explicit JSON-compatible codec for lossless SSR state serialization and router restoration.
pub type StateCodec(model) {
  StateCodec(
    encode: fn(model) -> Result(Erased, String),
    decode: fn(Erased) -> Result(model, String),
  )
}

/// Declaration that a component subscribes to an enclosing shared-state channel.
pub type ReadSpec(msg) {
  ReadSpec(
    key_id: String,
    optional: Bool,
    on_change: Option(fn(Erased) -> Option(msg)),
  )
}

/// Declaration that a component provides a shared-state channel to descendants.
pub type ShareSpec(props, model, msg) {
  ShareSpec(
    key_id: String,
    compute: fn(model, props) -> Erased,
    receive: Option(fn(Erased) -> Option(msg)),
    value_equal: Option(fn(Erased, Erased) -> Bool),
  )
}

/// Standard mountable Elm-architecture component.
pub type Component(props, model, msg, event) {
  Component(
    name: String,
    init: fn(props) -> Step(model, msg, event),
    update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
    view: fn(view.ViewContext(msg), model, props) -> Node(msg),
    props_equal: Option(fn(props, props) -> Bool),
    subscriptions: Option(fn(model, props) -> Subscription(msg)),
    head: Option(fn(model, props) -> List(HeadEntry)),
    head_reducer: Option(fn(model, props, ResolvedHead) -> ResolvedHead),
    reads: List(ReadSpec(msg)),
    shares: List(ShareSpec(props, model, msg)),
    on_error: Option(fn(String) -> Node(msg)),
    restore: Bool,
    state_codec: Option(StateCodec(model)),
  )
}

/// Host-neutral component logic without a view (testable via `Story`, specializable
/// via `with_view` or `with_parts`).
pub type Logic(props, model, msg, event) {
  Logic(
    name: String,
    init: fn(props) -> Step(model, msg, event),
    update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
    props_equal: Option(fn(props, props) -> Bool),
    subscriptions: Option(fn(model, props) -> Subscription(msg)),
    head: Option(fn(model, props) -> List(HeadEntry)),
    head_reducer: Option(fn(model, props, ResolvedHead) -> ResolvedHead),
    reads: List(ReadSpec(msg)),
    shares: List(ShareSpec(props, model, msg)),
    restore: Bool,
    state_codec: Option(StateCodec(model)),
  )
}

/// Render-time context passed to a `HeadlessComponent`'s `parts` function.
pub opaque type PartContext(msg) {
  PartContext(
    instance_id: Int,
    depth: Int,
    get_path: fn() -> String,
    read_shared: fn(String) -> Option(Erased),
    is_running_cmd: fn(String, Option(String)) -> Bool,
  )
  LivePartContext(instance: ffi.ContextInstance)
}

/// Headless behavior component returning typed `parts` (plain Gleam records containing
/// opaque `Part` tokens) instead of rendering DOM directly.
pub type HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(
    name: String,
    init: fn(props) -> Step(model, msg, event),
    update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
    parts: fn(PartContext(msg), model, props) -> parts,
    props_equal: Option(fn(props, props) -> Bool),
    subscriptions: Option(fn(model, props) -> Subscription(msg)),
    head: Option(fn(model, props) -> List(HeadEntry)),
    head_reducer: Option(fn(model, props, ResolvedHead) -> ResolvedHead),
    reads: List(ReadSpec(msg)),
    shares: List(ShareSpec(props, model, msg)),
    restore: Bool,
    state_codec: Option(StateCodec(model)),
  )
}

/// State machine for async/code-split `LazyComponent`s.
pub type LazyState(props, model, msg, event) {
  LazyIdle
  LazyLoading(waiters: List(fn() -> Nil))
  LazyLoaded(component: Component(props, model, msg, event))
  LazyFailed(error: String)
}

/// Async code-split component handle with deduplicated `preload`.
pub opaque type LazyComponent(props, model, msg, event) {
  LazyComponent(
    name: String,
    loader: fn(
      fn(Component(props, model, msg, event)) -> Nil,
      fn(String) -> Nil,
    ) -> Nil,
    state: Ref(LazyState(props, model, msg, event)),
    subscribe: fn(LazyComponent(props, model, msg, event), fn() -> Nil) ->
      fn() -> Nil,
  )
}

/// Full options for mounting a child `Component`.
pub type ChildOptions(parent_msg, child_event) {
  ChildOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    slots: List(#(String, Node(parent_msg))),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}

/// Full options for mounting a `HeadlessComponent`.
pub type HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}

// --- Normal Component Builders ---

/// Create a mountable `Component` with standard `init`, `update`, and `view` functions.
pub fn new(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  view view: fn(view.ViewContext(msg), model, props) -> Node(msg),
) -> Component(props, model, msg, event) {
  Component(
    name: name,
    init: init,
    update: fn(ctx, model, msg) { update(model, msg, ctx.props) },
    view: view,
    props_equal: None,
    subscriptions: None,
    head: None,
    head_reducer: None,
    reads: [],
    shares: [],
    on_error: None,
    restore: True,
    state_codec: None,
  )
}

/// Convenience constructor for a prop-less, event-less root or standalone component.
pub fn simple(
  name name: String,
  init init: fn() -> Step(model, msg, Nil),
  update update: fn(model, msg) -> Step(model, msg, Nil),
  view view: fn(view.ViewContext(msg), model) -> Node(msg),
) -> Component(Nil, model, msg, Nil) {
  new(
    name: name,
    init: fn(_) { init() },
    update: fn(model, msg, _) { update(model, msg) },
    view: fn(ctx, model, _) { view(ctx, model) },
  )
}

/// Replace `update` with a context-aware updater that can read shared state inside `update`.
pub fn with_context_update(
  comp: Component(props, model, msg, event),
  update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
) -> Component(props, model, msg, event) {
  Component(..comp, update: update)
}

/// Provide a custom props equality predicate for skipping unchanged child re-renders.
pub fn with_props_equal(
  comp: Component(props, model, msg, event),
  eq: fn(props, props) -> Bool,
) -> Component(props, model, msg, event) {
  Component(..comp, props_equal: Some(eq))
}

/// Attach a `subscriptions` function evaluated after mount/update/props change.
pub fn with_subscriptions(
  comp: Component(props, model, msg, event),
  subs: fn(model, props) -> Subscription(msg),
) -> Component(props, model, msg, event) {
  sub_engine.register()
  Component(..comp, subscriptions: Some(subs))
}

/// Attach document `head` entries folded bottom-up in deterministic path order.
pub fn with_head(
  comp: Component(props, model, msg, event),
  head_fn: fn(model, props) -> List(HeadEntry),
) -> Component(props, model, msg, event) {
  head.register_engine()
  Component(..comp, head: Some(head_fn))
}

/// Attach a `head` reducer to transform or resolve conflicts from descendant head entries.
pub fn with_head_reducer(
  comp: Component(props, model, msg, event),
  reducer: fn(model, props, ResolvedHead) -> ResolvedHead,
) -> Component(props, model, msg, event) {
  head.register_engine()
  Component(..comp, head_reducer: Some(reducer))
}

/// Subscribe this component as a required reader of `key` (marks dirty directly on owner change).
pub fn with_read(
  comp: Component(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> Component(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: False, on_change: None)
  Component(..comp, reads: list.append(comp.reads, [spec]))
}

/// Subscribe this component as an optional reader of `key`.
pub fn with_read_optional(
  comp: Component(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> Component(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: True, on_change: None)
  Component(..comp, reads: list.append(comp.reads, [spec]))
}

/// Subscribe to `key` and dispatch a message whenever the owner's shared value changes.
pub fn with_read_on_change(
  comp: Component(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  on_change: fn(value) -> Option(msg),
) -> Component(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(
      key_id: step.shared_key_id(key),
      optional: False,
      on_change: Some(ffi.unsafe_coerce(on_change)),
    )
  Component(..comp, reads: list.append(comp.reads, [spec]))
}

/// Share derived state with descendant readers and accept typed `step.send` messages.
pub fn with_shares(
  comp: Component(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
  on_receive: fn(owner_msg) -> msg,
) -> Component(props, model, msg, event) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: Some(fn(raw) { Some(on_receive(ffi.unsafe_coerce(raw))) }),
      value_equal: None,
    )
  Component(..comp, shares: list.append(comp.shares, [spec]))
}

/// Share read-only derived state with descendant readers.
pub fn with_shares_readonly(
  comp: Component(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
) -> Component(props, model, msg, event) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: None,
      value_equal: None,
    )
  Component(..comp, shares: list.append(comp.shares, [spec]))
}

/// Provide a default component-level error boundary fallback view.
pub fn with_on_error(
  comp: Component(props, model, msg, event),
  fallback: fn(String) -> Node(msg),
) -> Component(props, model, msg, event) {
  Component(..comp, on_error: Some(fallback))
}

/// Enable or disable state snapshotting for router history restoration.
pub fn with_restore(
  comp: Component(props, model, msg, event),
  enabled: Bool,
) -> Component(props, model, msg, event) {
  Component(..comp, restore: enabled)
}

/// Provide an explicit state codec for SSR hydration and router restoration.
pub fn with_state_codec(
  comp: Component(props, model, msg, event),
  encode: fn(model) -> Result(Erased, String),
  decode: fn(Erased) -> Result(model, String),
) -> Component(props, model, msg, event) {
  Component(
    ..comp,
    state_codec: Some(StateCodec(encode: encode, decode: decode)),
  )
}

// --- Shared Cross-Host Logic Builders ---

/// Define host-neutral component logic (`init` + `update`) reusable across multiple views/hosts.
pub fn logic(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
) -> Logic(props, model, msg, event) {
  Logic(
    name: name,
    init: init,
    update: fn(ctx, model, msg) { update(model, msg, ctx.props) },
    props_equal: None,
    subscriptions: None,
    head: None,
    head_reducer: None,
    reads: [],
    shares: [],
    restore: True,
    state_codec: None,
  )
}

pub fn logic_with_context_update(
  l: Logic(props, model, msg, event),
  update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
) -> Logic(props, model, msg, event) {
  Logic(..l, update: update)
}

pub fn logic_with_props_equal(
  l: Logic(props, model, msg, event),
  eq: fn(props, props) -> Bool,
) -> Logic(props, model, msg, event) {
  Logic(..l, props_equal: Some(eq))
}

pub fn logic_with_subscriptions(
  l: Logic(props, model, msg, event),
  subs: fn(model, props) -> Subscription(msg),
) -> Logic(props, model, msg, event) {
  sub_engine.register()
  Logic(..l, subscriptions: Some(subs))
}

pub fn logic_with_head(
  l: Logic(props, model, msg, event),
  head_fn: fn(model, props) -> List(HeadEntry),
) -> Logic(props, model, msg, event) {
  head.register_engine()
  Logic(..l, head: Some(head_fn))
}

pub fn logic_with_head_reducer(
  l: Logic(props, model, msg, event),
  reducer: fn(model, props, ResolvedHead) -> ResolvedHead,
) -> Logic(props, model, msg, event) {
  head.register_engine()
  Logic(..l, head_reducer: Some(reducer))
}

pub fn logic_with_read(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: False, on_change: None)
  Logic(..l, reads: list.append(l.reads, [spec]))
}

pub fn logic_with_read_optional(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: True, on_change: None)
  Logic(..l, reads: list.append(l.reads, [spec]))
}

pub fn logic_with_read_on_change(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  on_change: fn(value) -> Option(msg),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(
      key_id: step.shared_key_id(key),
      optional: False,
      on_change: Some(ffi.unsafe_coerce(on_change)),
    )
  Logic(..l, reads: list.append(l.reads, [spec]))
}

pub fn logic_with_shares(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
  on_receive: fn(owner_msg) -> msg,
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: Some(fn(raw) { Some(on_receive(ffi.unsafe_coerce(raw))) }),
      value_equal: None,
    )
  Logic(..l, shares: list.append(l.shares, [spec]))
}

pub fn logic_with_shares_readonly(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: None,
      value_equal: None,
    )
  Logic(..l, shares: list.append(l.shares, [spec]))
}

pub fn logic_with_restore(
  l: Logic(props, model, msg, event),
  enabled: Bool,
) -> Logic(props, model, msg, event) {
  Logic(..l, restore: enabled)
}

pub fn logic_with_state_codec(
  l: Logic(props, model, msg, event),
  encode: fn(model) -> Result(Erased, String),
  decode: fn(Erased) -> Result(model, String),
) -> Logic(props, model, msg, event) {
  Logic(..l, state_codec: Some(StateCodec(encode: encode, decode: decode)))
}

/// Specialize host-neutral `Logic` into a mountable `Component` by binding a `view`.
pub fn with_view(
  l: Logic(props, model, msg, event),
  view: fn(view.ViewContext(msg), model, props) -> Node(msg),
) -> Component(props, model, msg, event) {
  Component(
    name: l.name,
    init: l.init,
    update: l.update,
    view: view,
    props_equal: l.props_equal,
    subscriptions: l.subscriptions,
    head: l.head,
    head_reducer: l.head_reducer,
    reads: l.reads,
    shares: l.shares,
    on_error: None,
    restore: l.restore,
    state_codec: l.state_codec,
  )
}

/// Specialize host-neutral `Logic` into a `HeadlessComponent` by binding `parts`.
pub fn with_parts(
  l: Logic(props, model, msg, event),
  parts: fn(PartContext(msg), model, props) -> parts,
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(
    name: l.name,
    init: l.init,
    update: l.update,
    parts: parts,
    props_equal: l.props_equal,
    subscriptions: l.subscriptions,
    head: l.head,
    head_reducer: l.head_reducer,
    reads: l.reads,
    shares: l.shares,
    restore: l.restore,
    state_codec: l.state_codec,
  )
}

// --- Headless Component & PartContext ---

/// Create a headless behavior component returning typed `parts` records.
pub fn new_headless(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  parts parts: fn(PartContext(msg), model, props) -> parts,
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(
    name: name,
    init: init,
    update: fn(ctx, model, msg) { update(model, msg, ctx.props) },
    parts: parts,
    props_equal: None,
    subscriptions: None,
    head: None,
    head_reducer: None,
    reads: [],
    shares: [],
    restore: True,
    state_codec: None,
  )
}

pub fn headless_with_context_update(
  comp: HeadlessComponent(props, model, msg, event, parts),
  update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(..comp, update: update)
}

pub fn headless_with_props_equal(
  comp: HeadlessComponent(props, model, msg, event, parts),
  eq: fn(props, props) -> Bool,
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(..comp, props_equal: Some(eq))
}

pub fn headless_with_subscriptions(
  comp: HeadlessComponent(props, model, msg, event, parts),
  subs: fn(model, props) -> Subscription(msg),
) -> HeadlessComponent(props, model, msg, event, parts) {
  sub_engine.register()
  HeadlessComponent(..comp, subscriptions: Some(subs))
}

pub fn headless_with_head(
  comp: HeadlessComponent(props, model, msg, event, parts),
  head_fn: fn(model, props) -> List(HeadEntry),
) -> HeadlessComponent(props, model, msg, event, parts) {
  head.register_engine()
  HeadlessComponent(..comp, head: Some(head_fn))
}

pub fn headless_with_head_reducer(
  comp: HeadlessComponent(props, model, msg, event, parts),
  reducer: fn(model, props, ResolvedHead) -> ResolvedHead,
) -> HeadlessComponent(props, model, msg, event, parts) {
  head.register_engine()
  HeadlessComponent(..comp, head_reducer: Some(reducer))
}

pub fn headless_with_read(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: SharedKey(value, owner_msg),
) -> HeadlessComponent(props, model, msg, event, parts) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: False, on_change: None)
  HeadlessComponent(..comp, reads: list.append(comp.reads, [spec]))
}

pub fn headless_with_read_optional(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: SharedKey(value, owner_msg),
) -> HeadlessComponent(props, model, msg, event, parts) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.shared_key_id(key), optional: True, on_change: None)
  HeadlessComponent(..comp, reads: list.append(comp.reads, [spec]))
}

pub fn headless_with_read_on_change(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: SharedKey(value, owner_msg),
  on_change: fn(value) -> Option(msg),
) -> HeadlessComponent(props, model, msg, event, parts) {
  share_engine.register()
  let spec =
    ReadSpec(
      key_id: step.shared_key_id(key),
      optional: False,
      on_change: Some(ffi.unsafe_coerce(on_change)),
    )
  HeadlessComponent(..comp, reads: list.append(comp.reads, [spec]))
}

pub fn headless_with_shares(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
  on_receive: fn(owner_msg) -> msg,
) -> HeadlessComponent(props, model, msg, event, parts) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: Some(fn(raw) { Some(on_receive(ffi.unsafe_coerce(raw))) }),
      value_equal: None,
    )
  HeadlessComponent(..comp, shares: list.append(comp.shares, [spec]))
}

pub fn headless_with_shares_readonly(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
) -> HeadlessComponent(props, model, msg, event, parts) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: None,
      value_equal: None,
    )
  HeadlessComponent(..comp, shares: list.append(comp.shares, [spec]))
}

pub fn headless_with_restore(
  comp: HeadlessComponent(props, model, msg, event, parts),
  enabled: Bool,
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(..comp, restore: enabled)
}

pub fn headless_with_state_codec(
  comp: HeadlessComponent(props, model, msg, event, parts),
  encode: fn(model) -> Result(Erased, String),
  decode: fn(Erased) -> Result(model, String),
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(
    ..comp,
    state_codec: Some(StateCodec(encode: encode, decode: decode)),
  )
}

/// Construct a `PartContext` (used by `lui/runtime` and `lui/testing`).
pub fn make_part_context(
  instance_id: Int,
  depth: Int,
  get_path: fn() -> String,
  read_shared: fn(String) -> Option(Erased),
  is_running_cmd: fn(String, Option(String)) -> Bool,
) -> PartContext(msg) {
  PartContext(
    instance_id: instance_id,
    depth: depth,
    get_path: get_path,
    read_shared: read_shared,
    is_running_cmd: is_running_cmd,
  )
}

/// Construct a zero-closure live `PartContext` backed directly by a mounted headless instance.
pub fn make_live_part_context(
  instance: ffi.ContextInstance,
) -> PartContext(msg) {
  LivePartContext(instance: instance)
}

/// Deterministic scoped ID within a headless component (`path-name`).
pub fn part_id(ctx: PartContext(msg), name: String) -> String {
  view.id_of(part_path(ctx), name, None)
}

/// Deterministic keyed scoped ID within a headless component (`path-name-key`).
pub fn part_id_keyed(
  ctx: PartContext(msg),
  name: String,
  key: String,
) -> String {
  view.id_of(part_path(ctx), name, Some(key))
}

/// Canonical component path of this headless instance.
pub fn part_path(ctx: PartContext(msg)) -> String {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_path(instance)
    PartContext(get_path: get_path, ..) -> get_path()
  }
}

/// Read the latest value from the nearest enclosing shared-state owner for `key`.
pub fn part_read(
  ctx: PartContext(msg),
  key: SharedKey(value, owner_msg),
) -> Option(value) {
  let raw_opt = case ctx {
    LivePartContext(instance) ->
      ffi.call_share_read(instance, step.shared_key_id(key))
    PartContext(read_shared: read_shared, ..) ->
      read_shared(step.shared_key_id(key))
  }
  case raw_opt {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

/// Read shared state inside `parts` with a fallback default.
pub fn part_read_or(
  ctx: PartContext(msg),
  key: SharedKey(value, owner_msg),
  default: value,
) -> value {
  let raw_opt = case ctx {
    LivePartContext(instance) ->
      ffi.call_share_read(instance, step.shared_key_id(key))
    PartContext(read_shared: read_shared, ..) ->
      read_shared(step.shared_key_id(key))
  }
  case raw_opt {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

/// Return `True` if command `name` is currently running on this headless instance.
pub fn part_is_running(ctx: PartContext(msg), command_name: String) -> Bool {
  case ctx {
    LivePartContext(instance) ->
      ffi.call_cmd_is_running(instance, command_name, None)
    PartContext(is_running_cmd: is_running_cmd, ..) ->
      is_running_cmd(command_name, None)
  }
}

fn part_owner_id(ctx: PartContext(msg)) -> Int {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_id(instance)
    PartContext(instance_id: instance_id, ..) -> instance_id
  }
}

fn part_owner_depth(ctx: PartContext(msg)) -> Int {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_depth(instance)
    PartContext(depth: depth, ..) -> depth
  }
}

/// Create an opaque headless `Part` carrying attributes and pre-bound event handlers
/// routed directly to this headless component instance.
pub fn enhance(
  ctx: PartContext(msg),
  attrs: List(Attr),
  events: List(EventHandler(msg)),
) -> Part {
  enhance_full(ctx, "", attrs, [], events, [])
}

/// Create an opaque headless `Part` carrying classes, attributes, styles, events, and mounts.
pub fn enhance_full(
  ctx: PartContext(msg),
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(msg)),
  mounts: List(Mount(msg)),
) -> Part {
  let bound_events = case events {
    [] -> []
    _ -> {
      let owner_id = part_owner_id(ctx)
      let owner_depth = part_owner_depth(ctx)
      list.map(events, fn(ev) {
        case ev {
          EventHandler(name, options, handler) ->
            BoundEvent(
              event: name,
              options: options,
              owner_instance_id: owner_id,
              owner_depth: owner_depth,
              dispatch_erased: fn(payload) {
                option.map(handler(payload), ffi.unsafe_coerce)
              },
            )
          StaticHandler(name, options, message) ->
            BoundEvent(
              event: name,
              options: options,
              owner_instance_id: owner_id,
              owner_depth: owner_depth,
              dispatch_erased: ffi.make_static_bound_dispatch(ffi.unsafe_coerce(
                message,
              )),
            )
          BoundEvent(
            name,
            options,
            existing_owner_id,
            existing_depth,
            dispatch_erased,
          ) ->
            BoundEvent(
              event: name,
              options: options,
              owner_instance_id: existing_owner_id,
              owner_depth: existing_depth,
              dispatch_erased: dispatch_erased,
            )
        }
      })
    }
  }
  let bound_mounts = case mounts {
    [] -> []
    _ -> {
      let owner_id = part_owner_id(ctx)
      let owner_depth = part_owner_depth(ctx)
      list.map(mounts, fn(m) {
        BoundMount(
          owner_instance_id: owner_id,
          owner_depth: owner_depth,
          mount: mount.map(m, ffi.unsafe_coerce),
        )
      })
    }
  }
  view.make_part_direct(class_name, attrs, styles, bound_events, bound_mounts)
}

/// Apply an opaque headless `Part` to any `Node(parent_msg)`.
pub fn apply_part(node: Node(parent_msg), part: Part) -> Node(parent_msg) {
  view.apply_part(node, part)
}

/// Compose two headless `Part`s (`b` overlays `a`; token lists merge additively).
pub fn compose_parts(a: Part, b: Part) -> Part {
  view.compose_parts(a, b)
}

// --- Child & Headless Mounting Helpers ---

pub fn default_child_options() -> ChildOptions(parent_msg, child_event) {
  ChildOptions(
    key: "",
    on_emit: None,
    slots: [],
    fallback: None,
    on_failure: None,
  )
}

pub fn default_headless_options() -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(key: "", on_emit: None, fallback: None, on_failure: None)
}

/// Mount a child `Component` with `key`, `props`, and `on_emit` event handler.
pub fn child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
) -> Node(parent_msg) {
  Child(ChildSpec(
    kind: NormalChild(ffi.unsafe_coerce(comp)),
    component_name: comp.name,
    key: key,
    props: ffi.unsafe_coerce(props),
    on_emit: Some(ffi.unsafe_coerce(on_emit)),
    slots: [],
    loading_fallback: None,
    fallback: None,
    on_failure: None,
  ))
}

/// Mount a child `Component` that emits no events (`event = Nil`).
pub fn child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
) -> Node(parent_msg) {
  Child(ChildSpec(
    kind: NormalChild(ffi.unsafe_coerce(comp)),
    component_name: comp.name,
    key: key,
    props: ffi.unsafe_coerce(props),
    on_emit: None,
    slots: [],
    loading_fallback: None,
    fallback: None,
    on_failure: None,
  ))
}

/// Mount a child `Component` with full `ChildOptions` (`key`, `on_emit`, `slots`, `fallback`, `on_failure`).
pub fn child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> None
    Some(f) -> Some(ffi.unsafe_coerce(f))
  }
  Child(ChildSpec(
    kind: NormalChild(ffi.unsafe_coerce(comp)),
    component_name: comp.name,
    key: opts.key,
    props: ffi.unsafe_coerce(props),
    on_emit: erased_emit,
    slots: opts.slots,
    loading_fallback: None,
    fallback: opts.fallback,
    on_failure: opts.on_failure,
  ))
}

/// Mount a `HeadlessComponent`, passing its typed `parts` to `render` in parent scope.
pub fn headless(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  Headless(HeadlessSpec(
    component: ffi.unsafe_coerce(comp),
    component_name: comp.name,
    key: key,
    props: ffi.unsafe_coerce(props),
    on_emit: Some(ffi.unsafe_coerce(on_emit)),
    render: ffi.unsafe_coerce(render),
    fallback: None,
    on_failure: None,
  ))
}

/// Mount a `HeadlessComponent` that emits no events (`event = Nil`).
pub fn headless_plain(
  comp: HeadlessComponent(props, model, msg, Nil, parts),
  key: String,
  props: props,
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  Headless(HeadlessSpec(
    component: ffi.unsafe_coerce(comp),
    component_name: comp.name,
    key: key,
    props: ffi.unsafe_coerce(props),
    on_emit: None,
    render: ffi.unsafe_coerce(render),
    fallback: None,
    on_failure: None,
  ))
}

/// Mount a `HeadlessComponent` with full `HeadlessOptions`.
pub fn headless_with(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
  opts: HeadlessOptions(parent_msg, event),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> None
    Some(f) -> Some(ffi.unsafe_coerce(f))
  }
  Headless(HeadlessSpec(
    component: ffi.unsafe_coerce(comp),
    component_name: comp.name,
    key: opts.key,
    props: ffi.unsafe_coerce(props),
    on_emit: erased_emit,
    render: ffi.unsafe_coerce(render),
    fallback: opts.fallback,
    on_failure: opts.on_failure,
  ))
}

/// Type-safe predicate `KeepAlive` wrapper pinning the predicate to `comp`'s `model` and `props`.
pub fn keep_alive_when(
  key: String,
  _comp: Component(props, model, msg, event),
  predicate: fn(String, model, props) -> Bool,
  child_node: Node(parent_msg),
) -> Node(parent_msg) {
  view.register_keep_alive()
  KeepAlive(
    key: key,
    policy: KeepWhen(ffi.unsafe_coerce(predicate)),
    child: child_node,
  )
}

// --- Lazy / Code-Split Components ---

/// Create an async code-split `LazyComponent` handle (`Idle -> Loading -> Loaded | Failed`).
pub fn lazy_load(
  name: String,
  loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) ->
    Nil,
) -> LazyComponent(props, model, msg, event) {
  LazyComponent(
    name: name,
    loader: loader,
    state: ffi.new_ref(LazyIdle),
    subscribe: do_lazy_subscribe,
  )
}

/// Trigger loading a `LazyComponent` eagerly (deduplicates `LazyLoading`, no-ops on `LazyLoaded`,
/// retries on `LazyIdle` or `LazyFailed`).
pub fn preload(lazy_comp: LazyComponent(props, model, msg, event)) -> Nil {
  case ffi.get_ref(lazy_comp.state) {
    LazyLoaded(_) -> Nil
    LazyLoading(_) -> Nil
    LazyIdle | LazyFailed(_) -> {
      ffi.set_ref(lazy_comp.state, LazyLoading([]))
      let fail_loading = fn(err: String) {
        case ffi.get_ref(lazy_comp.state) {
          LazyLoading(waiters) -> {
            ffi.set_ref(lazy_comp.state, LazyFailed(err))
            list.each(list.reverse(waiters), fn(w) {
              let _ = ffi.try_call(w)
              Nil
            })
          }
          LazyIdle | LazyLoaded(_) | LazyFailed(_) -> Nil
        }
      }
      case
        ffi.try_call(fn() {
          lazy_comp.loader(
            fn(comp) {
              case ffi.get_ref(lazy_comp.state) {
                LazyLoading(waiters) -> {
                  ffi.set_ref(lazy_comp.state, LazyLoaded(comp))
                  list.each(list.reverse(waiters), fn(w) {
                    let _ = ffi.try_call(w)
                    Nil
                  })
                }
                LazyIdle | LazyLoaded(_) | LazyFailed(_) -> Nil
              }
            },
            fail_loading,
          )
        })
      {
        Ok(Nil) -> Nil
        Error(err) -> fail_loading(err)
      }
    }
  }
}

/// Inspect the current load state of a `LazyComponent`.
pub fn lazy_state(
  lazy_comp: LazyComponent(props, model, msg, event),
) -> LazyState(props, model, msg, event) {
  ffi.get_ref(lazy_comp.state)
}

/// Subscribe to settlement of a `LazyComponent` (triggers `preload` if idle; invokes
/// `on_settled` immediately if already settled). Returns an idempotent unsubscribe
/// callback that detaches the waiter before settlement. Used by `lui/runtime`.
pub fn lazy_subscribe(
  lazy_comp: LazyComponent(props, model, msg, event),
  on_settled: fn() -> Nil,
) -> fn() -> Nil {
  lazy_comp.subscribe(lazy_comp, on_settled)
}

fn do_lazy_subscribe(
  lazy_comp: LazyComponent(props, model, msg, event),
  on_settled: fn() -> Nil,
) -> fn() -> Nil {
  let register_waiter = fn(waiters: List(fn() -> Nil)) -> fn() -> Nil {
    let active = ffi.new_ref(True)
    let waiter = fn() {
      case ffi.get_ref(active) {
        True -> {
          ffi.set_ref(active, False)
          on_settled()
        }
        False -> Nil
      }
    }
    ffi.set_ref(lazy_comp.state, LazyLoading([waiter, ..waiters]))
    fn() {
      case ffi.get_ref(active) {
        False -> Nil
        True -> {
          ffi.set_ref(active, False)
          case ffi.get_ref(lazy_comp.state) {
            LazyLoading(current_waiters) ->
              ffi.set_ref(
                lazy_comp.state,
                LazyLoading(
                  list.filter(current_waiters, fn(w) {
                    !ffi.identical(w, waiter)
                  }),
                ),
              )
            LazyIdle | LazyLoaded(_) | LazyFailed(_) -> Nil
          }
        }
      }
    }
  }

  case ffi.get_ref(lazy_comp.state) {
    LazyLoaded(_) | LazyFailed(_) -> {
      on_settled()
      fn() { Nil }
    }
    LazyLoading(waiters) -> register_waiter(waiters)
    LazyIdle -> {
      preload(lazy_comp)
      case ffi.get_ref(lazy_comp.state) {
        LazyLoading(waiters) -> register_waiter(waiters)
        LazyLoaded(_) | LazyFailed(_) -> {
          on_settled()
          fn() { Nil }
        }
        LazyIdle -> fn() { Nil }
      }
    }
  }
}

/// Mount an async `LazyComponent` with explicit loading and error fallbacks.
pub fn lazy_child(
  lazy_comp: LazyComponent(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  Child(ChildSpec(
    kind: LazyChild(ffi.unsafe_coerce(lazy_comp)),
    component_name: lazy_comp.name,
    key: key,
    props: ffi.unsafe_coerce(props),
    on_emit: Some(fn(raw) { on_emit(ffi.unsafe_coerce(raw)) }),
    slots: [],
    loading_fallback: Some(loading),
    fallback: Some(fallback),
    on_failure: None,
  ))
}

/// Mount an async `LazyComponent` with full `ChildOptions` and a loading fallback.
pub fn lazy_child_with(
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  loading: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> None
    Some(f) -> Some(fn(raw) { f(ffi.unsafe_coerce(raw)) })
  }
  Child(ChildSpec(
    kind: LazyChild(ffi.unsafe_coerce(lazy_comp)),
    component_name: lazy_comp.name,
    key: opts.key,
    props: ffi.unsafe_coerce(props),
    on_emit: erased_emit,
    slots: opts.slots,
    loading_fallback: Some(loading),
    fallback: opts.fallback,
    on_failure: opts.on_failure,
  ))
}
