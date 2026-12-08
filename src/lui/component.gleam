import gleam/list
import gleam/option.{type Option, None, Some}
import lui/codec.{type Codec}
import lui/head.{type HeadEntry, type ResolvedHead}
@target(javascript)
import lui/internal/child_engine
@target(javascript)
import lui/internal/ffi.{type Erased, type Ref}
@target(erlang)
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/internal/head_engine
@target(javascript)
import lui/internal/headless_engine
@target(javascript)
import lui/internal/share_engine
@target(javascript)
import lui/internal/sub_engine
import lui/mount.{type Mount}
import lui/step.{type ReadKey, type SharedKey, type Step}
import lui/subscription.{type Subscription}
import lui/view.{type Attr, type EventHandler, type Node, type Part}

@target(javascript)
/// Context passed to `logic` update handlers providing fresh `props` and read
/// access to enclosing shared state.
pub opaque type UpdateContext(props) {
  UpdateContext(props: props, read_shared: fn(String) -> Option(Erased))
  LiveUpdateContext(props: props, instance: ffi.ContextInstance)
}

@target(erlang)
pub opaque type UpdateContext(props) {
  UpdateContext(props: props, read_shared: fn(String) -> Option(Erased))
}

/// Package-internal `UpdateContext` constructor used by `lui/internal/runtime` and `lui/testing/story`.
@internal
pub fn make_update_context(
  props: props,
  read_shared: fn(String) -> Option(Erased),
) -> UpdateContext(props) {
  UpdateContext(props: props, read_shared: read_shared)
}

@target(javascript)
/// Package-internal zero-closure live `UpdateContext` capturing `props` for this update.
@internal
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

@target(javascript)
/// Read the latest value from the nearest enclosing shared-state owner for `key`.
pub fn update_read(
  ctx: UpdateContext(props),
  key: ReadKey(value),
) -> Option(value) {
  let raw_opt = case ctx {
    LiveUpdateContext(instance: instance, ..) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    UpdateContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(erlang)
pub fn update_read(
  ctx: UpdateContext(props),
  key: ReadKey(value),
) -> Option(value) {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(javascript)
/// Read shared state inside `update` with a fallback default value.
pub fn update_read_or(
  ctx: UpdateContext(props),
  key: ReadKey(value),
  default: value,
) -> value {
  let raw_opt = case ctx {
    LiveUpdateContext(instance: instance, ..) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    UpdateContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

@target(erlang)
pub fn update_read_or(
  ctx: UpdateContext(props),
  key: ReadKey(value),
  default: value,
) -> value {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

/// Reactive render observer descriptor attached via `with_observer` (used by
/// declarative query bindings to re-render on external store mutations without
/// fabricating component `msg` values).
pub type Observer {
  Observer(
    key: String,
    revision: Int,
    current_revision: fn() -> Int,
    subscribe: fn(fn() -> Nil) -> fn() -> Nil,
  )
}

/// Opaque declaration that a component subscribes to an enclosing shared-state channel.
pub opaque type ReadSpec(msg) {
  ReadSpec(
    key_id: String,
    optional: Bool,
    on_change: Option(fn(Erased) -> Option(msg)),
  )
}

/// Opaque declaration that a component provides a shared-state channel to descendants.
pub opaque type ShareSpec(props, model, msg) {
  ShareSpec(
    key_id: String,
    compute: fn(model, props) -> Erased,
    receive: Option(fn(Erased) -> Option(msg)),
    value_equal: Option(fn(Erased, Erased) -> Bool),
  )
}

/// Package-internal structural representation of a component's host-neutral `Logic`.
@internal
pub type LogicData(props, model, msg, event) {
  LogicData(
    name: String,
    init: fn(props) -> Step(model, msg, event),
    update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
    props_equal: Option(fn(props, props) -> Bool),
    subscriptions: Option(fn(model, props) -> Subscription(msg)),
    observers: List(fn(model, props) -> Observer),
    head: Option(fn(model, props) -> List(HeadEntry)),
    head_reducer: Option(fn(model, props, ResolvedHead) -> ResolvedHead),
    reads: List(ReadSpec(msg)),
    shares: List(ShareSpec(props, model, msg)),
    restore: Bool,
    state_codec: Option(Codec(model)),
  )
}

/// Host-neutral component logic without a view (testable via `Story`, specializable
/// via `with_view` or `with_parts`).
pub opaque type Logic(props, model, msg, event) {
  Logic(data: LogicData(props, model, msg, event))
}

/// Standard mountable Elm-architecture component.
pub opaque type Component(props, model, msg, event) {
  Component(
    def_id: Int,
    logic: Logic(props, model, msg, event),
    view: fn(view.ViewContext(msg), model, props) -> Node(msg),
    on_error: Option(fn(String) -> Node(msg)),
  )
}

@target(javascript)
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

@target(erlang)
pub opaque type PartContext(msg) {
  PartContext(
    instance_id: Int,
    depth: Int,
    get_path: fn() -> String,
    read_shared: fn(String) -> Option(Erased),
    is_running_cmd: fn(String, Option(String)) -> Bool,
  )
}

/// Headless behavior component returning typed `parts` (plain Gleam records containing
/// opaque `Part` tokens) instead of rendering DOM directly.
pub opaque type HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(
    def_id: Int,
    logic: Logic(props, model, msg, event),
    parts: fn(PartContext(msg), model, props) -> parts,
  )
}

/// State machine for async/code-split `LazyComponent`s.
pub type LazyState(props, model, msg, event) {
  LazyIdle
  LazyLoading(waiters: List(fn() -> Nil))
  LazyLoaded(component: Component(props, model, msg, event))
  LazyFailed(error: String)
}

@target(javascript)
/// Async code-split component handle with deduplicated `preload`.
pub opaque type LazyComponent(props, model, msg, event) {
  LazyComponent(
    def_id: Int,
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

@target(erlang)
pub opaque type LazyComponent(props, model, msg, event) {
  LazyComponent(
    def_id: Int,
    name: String,
    state: LazyState(props, model, msg, event),
  )
}

/// Opaque options for mounting a child `Component`, `LazyComponent`, or `Feature`.
pub opaque type ChildOptions(parent_msg, child_event) {
  ChildOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    slots: List(#(String, Node(parent_msg))),
    loading: Option(fn() -> Node(parent_msg)),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}

/// Opaque options for mounting a `HeadlessComponent`.
pub opaque type HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(
    key: String,
    on_emit: Option(fn(child_event) -> Option(parent_msg)),
    fallback: Option(fn(String) -> Node(parent_msg)),
    on_failure: Option(fn(String) -> Option(parent_msg)),
  )
}

// --- Shared Host-Neutral Logic Builders ---

/// Define host-neutral component logic (`init` + context-aware `update`) reusable
/// across multiple views, headless parts, and `Story` tests.
pub fn logic(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(
    name: name,
    init: init,
    update: update,
    props_equal: None,
    subscriptions: None,
    observers: [],
    head: None,
    head_reducer: None,
    reads: [],
    shares: [],
    restore: True,
    state_codec: None,
  ))
}

/// Provide a custom props equality predicate for skipping unchanged child re-renders.
pub fn with_props_equal(
  l: Logic(props, model, msg, event),
  eq: fn(props, props) -> Bool,
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, props_equal: Some(eq)))
}

@target(javascript)
/// Attach a `subscriptions` function evaluated after mount/update/props change.
pub fn with_subscriptions(
  l: Logic(props, model, msg, event),
  subs: fn(model, props) -> Subscription(msg),
) -> Logic(props, model, msg, event) {
  sub_engine.register()
  Logic(data: LogicData(..l.data, subscriptions: Some(subs)))
}

@target(erlang)
pub fn with_subscriptions(
  l: Logic(props, model, msg, event),
  subs: fn(model, props) -> Subscription(msg),
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, subscriptions: Some(subs)))
}

@target(javascript)
/// Attach an external render observer evaluated before each client view/parts render
/// and reconciled after commit (additive across multiple `with_observer` calls).
pub fn with_observer(
  l: Logic(props, model, msg, event),
  make: fn(model, props) -> Observer,
) -> Logic(props, model, msg, event) {
  sub_engine.register_observers()
  Logic(
    data: LogicData(..l.data, observers: list.append(l.data.observers, [make])),
  )
}

@target(erlang)
pub fn with_observer(
  l: Logic(props, model, msg, event),
  make: fn(model, props) -> Observer,
) -> Logic(props, model, msg, event) {
  Logic(
    data: LogicData(..l.data, observers: list.append(l.data.observers, [make])),
  )
}

@target(javascript)
/// Attach document `head` entries folded bottom-up in deterministic path order.
pub fn with_head(
  l: Logic(props, model, msg, event),
  head_fn: fn(model, props) -> List(HeadEntry),
) -> Logic(props, model, msg, event) {
  head.register_engine()
  head_engine.register()
  Logic(data: LogicData(..l.data, head: Some(head_fn)))
}

@target(erlang)
pub fn with_head(
  l: Logic(props, model, msg, event),
  head_fn: fn(model, props) -> List(HeadEntry),
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, head: Some(head_fn)))
}

@target(javascript)
/// Attach a `head` reducer to transform or resolve conflicts from descendant head entries.
pub fn with_head_reducer(
  l: Logic(props, model, msg, event),
  reducer: fn(model, props, ResolvedHead) -> ResolvedHead,
) -> Logic(props, model, msg, event) {
  head.register_engine()
  head_engine.register()
  Logic(data: LogicData(..l.data, head_reducer: Some(reducer)))
}

@target(erlang)
pub fn with_head_reducer(
  l: Logic(props, model, msg, event),
  reducer: fn(model, props, ResolvedHead) -> ResolvedHead,
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, head_reducer: Some(reducer)))
}

@target(javascript)
/// Subscribe this component as a required reader of `key` (marks dirty directly on owner change).
pub fn with_read(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.read_key_id(key), optional: False, on_change: None)
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(erlang)
pub fn with_read(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
) -> Logic(props, model, msg, event) {
  let spec =
    ReadSpec(key_id: step.read_key_id(key), optional: False, on_change: None)
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(javascript)
/// Subscribe this component as an optional reader of `key`.
pub fn with_read_optional(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(key_id: step.read_key_id(key), optional: True, on_change: None)
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(erlang)
pub fn with_read_optional(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
) -> Logic(props, model, msg, event) {
  let spec =
    ReadSpec(key_id: step.read_key_id(key), optional: True, on_change: None)
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(javascript)
/// Subscribe to `key` and dispatch a message whenever the owner's shared value changes.
pub fn with_read_on_change(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
  on_change: fn(value) -> Option(msg),
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ReadSpec(
      key_id: step.read_key_id(key),
      optional: False,
      on_change: Some(ffi.unsafe_coerce(on_change)),
    )
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(erlang)
pub fn with_read_on_change(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
  on_change: fn(value) -> Option(msg),
) -> Logic(props, model, msg, event) {
  let spec =
    ReadSpec(
      key_id: step.read_key_id(key),
      optional: False,
      on_change: Some(ffi.unsafe_coerce(on_change)),
    )
  Logic(data: LogicData(..l.data, reads: list.append(l.data.reads, [spec])))
}

@target(javascript)
/// Share derived state with descendant readers and accept typed `step.send` messages.
pub fn with_shares(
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
  Logic(data: LogicData(..l.data, shares: list.append(l.data.shares, [spec])))
}

@target(erlang)
pub fn with_shares(
  l: Logic(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  compute: fn(model, props) -> value,
  on_receive: fn(owner_msg) -> msg,
) -> Logic(props, model, msg, event) {
  let spec =
    ShareSpec(
      key_id: step.shared_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: Some(fn(raw) { Some(on_receive(ffi.unsafe_coerce(raw))) }),
      value_equal: None,
    )
  Logic(data: LogicData(..l.data, shares: list.append(l.data.shares, [spec])))
}

@target(javascript)
/// Share read-only derived state with descendant readers.
pub fn with_shares_readonly(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
  compute: fn(model, props) -> value,
) -> Logic(props, model, msg, event) {
  share_engine.register()
  let spec =
    ShareSpec(
      key_id: step.read_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: None,
      value_equal: None,
    )
  Logic(data: LogicData(..l.data, shares: list.append(l.data.shares, [spec])))
}

@target(erlang)
pub fn with_shares_readonly(
  l: Logic(props, model, msg, event),
  key: ReadKey(value),
  compute: fn(model, props) -> value,
) -> Logic(props, model, msg, event) {
  let spec =
    ShareSpec(
      key_id: step.read_key_id(key),
      compute: ffi.unsafe_coerce(compute),
      receive: None,
      value_equal: None,
    )
  Logic(data: LogicData(..l.data, shares: list.append(l.data.shares, [spec])))
}

/// Share this component's `model` directly with descendants and accept `msg` via `step.send`.
pub fn with_shares_self(
  l: Logic(props, model, msg, event),
  key: SharedKey(model, msg),
) -> Logic(props, model, msg, event) {
  with_shares(l, key, fn(model, _props) { model }, fn(owner_msg) { owner_msg })
}

/// Share this component's `model` read-only with descendant readers.
pub fn with_shares_self_readonly(
  l: Logic(props, model, msg, event),
  key: ReadKey(model),
) -> Logic(props, model, msg, event) {
  with_shares_readonly(l, key, fn(model, _props) { model })
}

/// Enable or disable state snapshotting for SSR/router restoration.
pub fn with_restore(
  l: Logic(props, model, msg, event),
  enabled: Bool,
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, restore: enabled))
}

/// Attach a `Codec(model)` for lossless SSR hydration and router restoration.
pub fn with_state_codec(
  l: Logic(props, model, msg, event),
  state_codec: Codec(model),
) -> Logic(props, model, msg, event) {
  Logic(data: LogicData(..l.data, state_codec: Some(state_codec)))
}

/// Specialize host-neutral `Logic` into a mountable `Component` by binding a `view`.
pub fn with_view(
  l: Logic(props, model, msg, event),
  view: fn(view.ViewContext(msg), model, props) -> Node(msg),
) -> Component(props, model, msg, event) {
  Component(def_id: ffi.next_uid(), logic: l, view: view, on_error: None)
}

/// Specialize host-neutral `Logic` into a `HeadlessComponent` by binding `parts`.
pub fn with_parts(
  l: Logic(props, model, msg, event),
  parts: fn(PartContext(msg), model, props) -> parts,
) -> HeadlessComponent(props, model, msg, event, parts) {
  HeadlessComponent(def_id: ffi.next_uid(), logic: l, parts: parts)
}

// --- Lean Component & HeadlessComponent Shortcuts ---

/// Create a mountable `Component` with standard `init`, `update`, and `view` functions.
pub fn new(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  view view: fn(view.ViewContext(msg), model, props) -> Node(msg),
) -> Component(props, model, msg, event) {
  logic(name: name, init: init, update: fn(ctx, model, msg) {
    update(model, msg, ctx.props)
  })
  |> with_view(view)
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

/// Create a headless behavior component returning typed `parts` records.
pub fn new_headless(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  parts parts: fn(PartContext(msg), model, props) -> parts,
) -> HeadlessComponent(props, model, msg, event, parts) {
  logic(name: name, init: init, update: fn(ctx, model, msg) {
    update(model, msg, ctx.props)
  })
  |> with_parts(parts)
}

/// Provide a default component-level error boundary fallback view on a `Component`.
pub fn with_on_error(
  comp: Component(props, model, msg, event),
  fallback: fn(String) -> Node(msg),
) -> Component(props, model, msg, event) {
  Component(..comp, on_error: Some(fallback))
}

// --- PartContext ---

/// Package-internal `PartContext` constructor used by `lui/internal/runtime` and `lui/testing`.
@internal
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

@target(javascript)
/// Package-internal zero-closure live `PartContext` backed directly by a mounted headless instance.
@internal
pub fn make_live_part_context(
  instance: ffi.ContextInstance,
) -> PartContext(msg) {
  LivePartContext(instance: instance)
}

@target(javascript)
/// Deterministic scoped ID within a headless component (`path-name`).
pub fn part_id(ctx: PartContext(msg), name: String) -> String {
  case ctx {
    LivePartContext(instance) ->
      ffi.ctx_instance_escaped_path(instance)
      <> "-"
      <> ffi.escape_id_segment(name)
    PartContext(get_path: get_path, ..) -> view.id_of(get_path(), name, None)
  }
}

@target(erlang)
pub fn part_id(ctx: PartContext(msg), name: String) -> String {
  view.id_of(part_path(ctx), name, None)
}

@target(javascript)
/// Deterministic keyed scoped ID within a headless component (`path-name-key`).
pub fn part_id_keyed(
  ctx: PartContext(msg),
  name: String,
  key: String,
) -> String {
  case ctx {
    LivePartContext(instance) ->
      ffi.ctx_instance_escaped_path(instance)
      <> "-"
      <> ffi.escape_id_segment(name)
      <> "-"
      <> ffi.escape_id_segment(key)
    PartContext(get_path: get_path, ..) ->
      view.id_of(get_path(), name, Some(key))
  }
}

@target(erlang)
pub fn part_id_keyed(
  ctx: PartContext(msg),
  name: String,
  key: String,
) -> String {
  view.id_of(part_path(ctx), name, Some(key))
}

@target(javascript)
/// Canonical component path of this headless instance.
pub fn part_path(ctx: PartContext(msg)) -> String {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_path(instance)
    PartContext(get_path: get_path, ..) -> get_path()
  }
}

@target(erlang)
pub fn part_path(ctx: PartContext(msg)) -> String {
  ctx.get_path()
}

@target(javascript)
/// Read the latest value from the nearest enclosing shared-state owner for `key`.
pub fn part_read(ctx: PartContext(msg), key: ReadKey(value)) -> Option(value) {
  let raw_opt = case ctx {
    LivePartContext(instance) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    PartContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(erlang)
pub fn part_read(ctx: PartContext(msg), key: ReadKey(value)) -> Option(value) {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(javascript)
/// Read shared state inside `parts` with a fallback default.
pub fn part_read_or(
  ctx: PartContext(msg),
  key: ReadKey(value),
  default: value,
) -> value {
  let raw_opt = case ctx {
    LivePartContext(instance) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    PartContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

@target(erlang)
pub fn part_read_or(
  ctx: PartContext(msg),
  key: ReadKey(value),
  default: value,
) -> value {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

@target(javascript)
/// Return `True` if command `name` is currently running on this headless instance.
pub fn part_is_running(ctx: PartContext(msg), command_name: String) -> Bool {
  case ctx {
    LivePartContext(instance) ->
      ffi.call_cmd_is_running(instance, command_name, None)
    PartContext(is_running_cmd: is_running_cmd, ..) ->
      is_running_cmd(command_name, None)
  }
}

@target(erlang)
pub fn part_is_running(ctx: PartContext(msg), command_name: String) -> Bool {
  ctx.is_running_cmd(command_name, None)
}

@target(javascript)
fn part_owner_id(ctx: PartContext(msg)) -> Int {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_id(instance)
    PartContext(instance_id: instance_id, ..) -> instance_id
  }
}

@target(erlang)
fn part_owner_id(ctx: PartContext(msg)) -> Int {
  ctx.instance_id
}

@target(javascript)
fn part_owner_depth(ctx: PartContext(msg)) -> Int {
  case ctx {
    LivePartContext(instance) -> ffi.ctx_instance_depth(instance)
    PartContext(depth: depth, ..) -> depth
  }
}

@target(erlang)
fn part_owner_depth(ctx: PartContext(msg)) -> Int {
  ctx.depth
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
        view.bind_event_handler(ev, owner_id, owner_depth)
      })
    }
  }
  let bound_mounts = case mounts {
    [] -> []
    _ -> {
      let owner_id = part_owner_id(ctx)
      let owner_depth = part_owner_depth(ctx)
      list.map(mounts, fn(m) {
        view.make_bound_mount(
          owner_id,
          owner_depth,
          mount.map(m, ffi.unsafe_coerce),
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

// --- ChildOptions & HeadlessOptions Builders ---

/// Create `ChildOptions` with reconciliation `key`.
pub fn child_options(key: String) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(
    key: key,
    on_emit: None,
    slots: [],
    loading: None,
    fallback: None,
    on_failure: None,
  )
}

/// Map every emitted `child_event` to a `parent_msg`.
pub fn on_child_event(
  opts: ChildOptions(parent_msg, child_event),
  map: fn(child_event) -> parent_msg,
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, on_emit: Some(fn(ev) { Some(map(ev)) }))
}

/// Selectively map emitted `child_event` values to `Option(parent_msg)`.
pub fn on_child_event_maybe(
  opts: ChildOptions(parent_msg, child_event),
  map: fn(child_event) -> Option(parent_msg),
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, on_emit: Some(map))
}

/// Supply named slot subtrees rendered into `view.slot(name)` outlets inside the child.
pub fn with_slots(
  opts: ChildOptions(parent_msg, child_event),
  slots: List(#(String, Node(parent_msg))),
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, slots: slots)
}

/// Supply an error boundary fallback view rendered if the child throws.
pub fn with_fallback(
  opts: ChildOptions(parent_msg, child_event),
  fallback: fn(String) -> Node(parent_msg),
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, fallback: Some(fallback))
}

/// Supply a failure notification mapper invoked when the child enters an error boundary.
pub fn with_on_failure(
  opts: ChildOptions(parent_msg, child_event),
  on_failure: fn(String) -> Option(parent_msg),
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, on_failure: Some(on_failure))
}

/// Supply a loading placeholder view used by `lazy_child_with` and `feature.render_with`.
pub fn with_loading(
  opts: ChildOptions(parent_msg, child_event),
  loading: fn() -> Node(parent_msg),
) -> ChildOptions(parent_msg, child_event) {
  ChildOptions(..opts, loading: Some(loading))
}

/// Create `HeadlessOptions` with reconciliation `key`.
pub fn headless_options(
  key: String,
) -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(key: key, on_emit: None, fallback: None, on_failure: None)
}

/// Map every emitted headless `child_event` to a `parent_msg`.
pub fn on_headless_event(
  opts: HeadlessOptions(parent_msg, child_event),
  map: fn(child_event) -> parent_msg,
) -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(..opts, on_emit: Some(fn(ev) { Some(map(ev)) }))
}

/// Selectively map emitted headless `child_event` values to `Option(parent_msg)`.
pub fn on_headless_event_maybe(
  opts: HeadlessOptions(parent_msg, child_event),
  map: fn(child_event) -> Option(parent_msg),
) -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(..opts, on_emit: Some(map))
}

/// Supply an error boundary fallback view rendered if the headless child throws.
pub fn with_headless_fallback(
  opts: HeadlessOptions(parent_msg, child_event),
  fallback: fn(String) -> Node(parent_msg),
) -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(..opts, fallback: Some(fallback))
}

/// Supply a failure notification mapper invoked when the headless child enters an error boundary.
pub fn with_headless_on_failure(
  opts: HeadlessOptions(parent_msg, child_event),
  on_failure: fn(String) -> Option(parent_msg),
) -> HeadlessOptions(parent_msg, child_event) {
  HeadlessOptions(..opts, on_failure: Some(on_failure))
}

// --- Child, Headless & Type-Safe KeepAlive Placement ---

@target(javascript)
fn register_headless_engine() -> Nil {
  headless_engine.register(
    ffi.unsafe_coerce(headless_logic_data),
    ffi.unsafe_coerce(headless_def_id),
    ffi.unsafe_coerce(headless_parts_fn),
    ffi.unsafe_coerce(make_live_part_context),
  )
}

@target(javascript)
/// Mount a child `Component` with `key`, `props`, and `on_emit` event handler.
pub fn child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
) -> Node(parent_msg) {
  child_engine.register_normal()
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: ffi.unsafe_coerce(on_emit)),
    [],
    None,
    None,
  )
}

@target(erlang)
pub fn child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
) -> Node(parent_msg) {
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: ffi.unsafe_coerce(on_emit)),
    [],
    None,
    None,
  )
}

@target(javascript)
/// Mount a child `Component` that emits no events (`event = Nil`).
pub fn child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
) -> Node(parent_msg) {
  child_engine.register_normal()
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    [],
    None,
    None,
  )
}

@target(erlang)
pub fn child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
) -> Node(parent_msg) {
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    [],
    None,
    None,
  )
}

@target(javascript)
/// Mount a child `Component` with full `ChildOptions`.
pub fn child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  child_engine.register_normal()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
pub fn child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.normal_child_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.fallback,
    opts.on_failure,
  )
}

@target(javascript)
/// Mount a `HeadlessComponent`, passing its typed `parts` to `render` in parent scope.
pub fn headless_child(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  register_headless_engine()
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: ffi.unsafe_coerce(on_emit)),
    ffi.unsafe_coerce(render),
    None,
    None,
  )
}

@target(erlang)
pub fn headless_child(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: ffi.unsafe_coerce(on_emit)),
    ffi.unsafe_coerce(render),
    None,
    None,
  )
}

@target(javascript)
/// Mount a `HeadlessComponent` that emits no events (`event = Nil`).
pub fn headless_child_plain(
  comp: HeadlessComponent(props, model, msg, Nil, parts),
  key: String,
  props: props,
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  register_headless_engine()
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    ffi.unsafe_coerce(render),
    None,
    None,
  )
}

@target(erlang)
pub fn headless_child_plain(
  comp: HeadlessComponent(props, model, msg, Nil, parts),
  key: String,
  props: props,
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    ffi.unsafe_coerce(render),
    None,
    None,
  )
}

@target(javascript)
/// Mount a `HeadlessComponent` with full `HeadlessOptions`.
pub fn headless_child_with(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
  opts: HeadlessOptions(parent_msg, event),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  register_headless_engine()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    ffi.unsafe_coerce(render),
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
pub fn headless_child_with(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
  opts: HeadlessOptions(parent_msg, event),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.headless_node(
    ffi.unsafe_coerce(comp),
    comp.def_id,
    comp.logic.data.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    ffi.unsafe_coerce(render),
    opts.fallback,
    opts.on_failure,
  )
}

/// Mount a child `Component` wrapped in a type-safe `KeepAlive` whose eviction
/// predicate receives this exact component's live `(model, props)`.
pub fn keep_alive_child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  view.keep_alive_child_node(
    key,
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(keep),
    child(comp, key, props, on_emit),
  )
}

/// Mount a prop/event-plain child `Component` wrapped in a type-safe `KeepAlive`.
pub fn keep_alive_child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  view.keep_alive_child_node(
    key,
    comp.def_id,
    comp.logic.data.name,
    key,
    ffi.unsafe_coerce(keep),
    child_plain(comp, key, props),
  )
}

/// Mount a child `Component` with `ChildOptions` wrapped in a type-safe `KeepAlive`.
pub fn keep_alive_child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  view.keep_alive_child_node(
    opts.key,
    comp.def_id,
    comp.logic.data.name,
    opts.key,
    ffi.unsafe_coerce(keep),
    child_with(comp, props, opts),
  )
}

// --- Lazy / Code-Split Components ---

@target(javascript)
/// Create an async code-split `LazyComponent` handle (`Idle -> Loading -> Loaded | Failed`).
pub fn lazy_load(
  name: String,
  loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) ->
    Nil,
) -> LazyComponent(props, model, msg, event) {
  LazyComponent(
    def_id: ffi.next_uid(),
    name: name,
    loader: loader,
    state: ffi.new_ref(LazyIdle),
    subscribe: do_lazy_subscribe,
  )
}

@target(erlang)
pub fn lazy_load(
  name: String,
  _loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) ->
    Nil,
) -> LazyComponent(props, model, msg, event) {
  LazyComponent(def_id: ffi.next_uid(), name: name, state: LazyIdle)
}

@target(erlang)
/// Construct an already-resolved `LazyComponent` for BEAM SSR rendering.
pub fn lazy_loaded(
  name: String,
  comp: Component(props, model, msg, event),
) -> LazyComponent(props, model, msg, event) {
  LazyComponent(def_id: ffi.next_uid(), name: name, state: LazyLoaded(comp))
}

@target(erlang)
/// Construct a failed `LazyComponent` for BEAM SSR error-fallback rendering.
pub fn lazy_failed(
  name: String,
  error: String,
) -> LazyComponent(props, model, msg, event) {
  LazyComponent(def_id: ffi.next_uid(), name: name, state: LazyFailed(error))
}

@target(javascript)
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

@target(javascript)
/// Inspect the current load state of a `LazyComponent`.
pub fn lazy_state(
  lazy_comp: LazyComponent(props, model, msg, event),
) -> LazyState(props, model, msg, event) {
  ffi.get_ref(lazy_comp.state)
}

@target(erlang)
pub fn lazy_state(
  lazy_comp: LazyComponent(props, model, msg, event),
) -> LazyState(props, model, msg, event) {
  lazy_comp.state
}

@target(javascript)
/// Subscribe to settlement of a `LazyComponent` (triggers `preload` if idle; invokes
/// `on_settled` immediately if already settled). Returns an idempotent unsubscribe
/// callback that detaches the waiter before settlement.
pub fn lazy_subscribe(
  lazy_comp: LazyComponent(props, model, msg, event),
  on_settled: fn() -> Nil,
) -> fn() -> Nil {
  lazy_comp.subscribe(lazy_comp, on_settled)
}

@target(javascript)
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

@target(javascript)
fn decode_lazy_status(raw: Erased) -> child_engine.LazyStatus {
  case lazy_state(ffi.unsafe_coerce(raw)) {
    LazyIdle -> child_engine.LazyStatusIdle
    LazyLoading(_) -> child_engine.LazyStatusLoading
    LazyLoaded(comp) -> child_engine.LazyStatusLoaded(ffi.unsafe_coerce(comp))
    LazyFailed(err) -> child_engine.LazyStatusFailed(err)
  }
}

@target(javascript)
fn register_lazy_child_engine() -> Nil {
  child_engine.register_lazy(
    decode_lazy_status,
    ffi.unsafe_coerce(lazy_subscribe),
  )
}

@target(javascript)
/// Mount an async `LazyComponent` with explicit loading and error fallbacks.
pub fn lazy_child(
  lazy_comp: LazyComponent(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  register_lazy_child_engine()
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: fn(raw) { on_emit(ffi.unsafe_coerce(raw)) }),
    [],
    Some(loading),
    Some(fallback),
    None,
  )
}

@target(erlang)
pub fn lazy_child(
  lazy_comp: LazyComponent(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    key,
    ffi.unsafe_coerce(props),
    view.WithCallback(call: fn(raw) { on_emit(ffi.unsafe_coerce(raw)) }),
    [],
    Some(loading),
    Some(fallback),
    None,
  )
}

@target(javascript)
/// Mount an async `LazyComponent` that emits no events (`event = Nil`).
pub fn lazy_child_plain(
  lazy_comp: LazyComponent(props, model, msg, Nil),
  key: String,
  props: props,
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  register_lazy_child_engine()
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    [],
    Some(loading),
    Some(fallback),
    None,
  )
}

@target(erlang)
pub fn lazy_child_plain(
  lazy_comp: LazyComponent(props, model, msg, Nil),
  key: String,
  props: props,
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    key,
    ffi.unsafe_coerce(props),
    view.NoCallback,
    [],
    Some(loading),
    Some(fallback),
    None,
  )
}

@target(javascript)
/// Mount an async `LazyComponent` with `ChildOptions` (using `with_loading` for the loading placeholder).
pub fn lazy_child_with(
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  register_lazy_child_engine()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: fn(raw) { f(ffi.unsafe_coerce(raw)) })
  }
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
pub fn lazy_child_with(
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: fn(raw) { f(ffi.unsafe_coerce(raw)) })
  }
  view.lazy_child_node(
    ffi.unsafe_coerce(lazy_comp),
    lazy_comp.def_id,
    lazy_comp.name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

// =============================================================================
// Package-Internal Feature Bridges & Runtime/Testing Accessors
// =============================================================================

@target(javascript)
@internal
pub fn provided_child(
  contract_name: String,
  token: Int,
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  child_engine.register_normal()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.provided_sync_child_node(
    token,
    ffi.unsafe_coerce(comp),
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
@internal
pub fn provided_child(
  contract_name: String,
  token: Int,
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.provided_sync_child_node(
    token,
    ffi.unsafe_coerce(comp),
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(javascript)
@internal
pub fn provided_lazy_child(
  contract_name: String,
  token: Int,
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  register_lazy_child_engine()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.provided_lazy_child_node(
    token,
    ffi.unsafe_coerce(lazy_comp),
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
@internal
pub fn provided_lazy_child(
  contract_name: String,
  token: Int,
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.provided_lazy_child_node(
    token,
    ffi.unsafe_coerce(lazy_comp),
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(javascript)
@internal
pub fn feature_child(
  feature_id: String,
  token: Int,
  contract_name: String,
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  child_engine.register_feature()
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.feature_child_node(
    feature_id,
    token,
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@target(erlang)
@internal
pub fn feature_child(
  feature_id: String,
  token: Int,
  contract_name: String,
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> view.NoCallback
    Some(f) -> view.WithCallback(call: ffi.unsafe_coerce(f))
  }
  view.feature_child_node(
    feature_id,
    token,
    contract_name,
    opts.key,
    ffi.unsafe_coerce(props),
    erased_emit,
    opts.slots,
    opts.loading,
    opts.fallback,
    opts.on_failure,
  )
}

@internal
pub fn loading_or_empty(
  opts: ChildOptions(parent_msg, child_event),
) -> Node(parent_msg) {
  case opts.loading {
    Some(render_loading) -> render_loading()
    None -> view.empty()
  }
}

@internal
pub fn component_def_id(comp: Component(p, m, msg, e)) -> Int {
  comp.def_id
}

@internal
pub fn headless_def_id(comp: HeadlessComponent(p, m, msg, e, parts)) -> Int {
  comp.def_id
}

@internal
pub fn component_logic(comp: Component(p, m, msg, e)) -> Logic(p, m, msg, e) {
  comp.logic
}

@internal
pub fn headless_logic(
  comp: HeadlessComponent(p, m, msg, e, parts),
) -> Logic(p, m, msg, e) {
  comp.logic
}

@internal
pub fn logic_data(l: Logic(p, m, msg, e)) -> LogicData(p, m, msg, e) {
  l.data
}

@internal
pub fn component_logic_data(
  comp: Component(p, m, msg, e),
) -> LogicData(p, m, msg, e) {
  comp.logic.data
}

@internal
pub fn headless_logic_data(
  comp: HeadlessComponent(p, m, msg, e, parts),
) -> LogicData(p, m, msg, e) {
  comp.logic.data
}

@internal
pub fn component_view_fn(
  comp: Component(p, m, msg, e),
) -> fn(view.ViewContext(msg), m, p) -> Node(msg) {
  comp.view
}

@internal
pub fn headless_parts_fn(
  comp: HeadlessComponent(p, m, msg, e, parts),
) -> fn(PartContext(msg), m, p) -> parts {
  comp.parts
}

@internal
pub fn render_view(
  comp: Component(p, m, msg, e),
  ctx: view.ViewContext(msg),
  model: m,
  props: p,
) -> Node(msg) {
  comp.view(ctx, model, props)
}

@internal
pub fn render_parts(
  comp: HeadlessComponent(p, m, msg, e, parts),
  ctx: PartContext(msg),
  model: m,
  props: p,
) -> parts {
  comp.parts(ctx, model, props)
}

@internal
pub fn component_on_error(
  comp: Component(p, m, msg, e),
) -> Option(fn(String) -> Node(msg)) {
  comp.on_error
}

@internal
pub fn read_change(
  spec: ReadSpec(msg),
  key_id: String,
  value: Erased,
) -> Option(msg) {
  case spec.key_id == key_id, spec.on_change {
    True, Some(handler) -> handler(value)
    _, _ -> None
  }
}

@internal
pub fn read_spec_key_id(spec: ReadSpec(msg)) -> String {
  spec.key_id
}

@internal
pub fn read_spec_optional(spec: ReadSpec(msg)) -> Bool {
  spec.optional
}

@internal
pub fn read_spec_on_change(
  spec: ReadSpec(msg),
) -> Option(fn(Erased) -> Option(msg)) {
  spec.on_change
}

@internal
pub fn share_spec_key_id(spec: ShareSpec(p, m, msg)) -> String {
  spec.key_id
}

@internal
pub fn share_spec_compute(spec: ShareSpec(p, m, msg)) -> fn(m, p) -> Erased {
  spec.compute
}

@internal
pub fn share_spec_receive(
  spec: ShareSpec(p, m, msg),
) -> Option(fn(Erased) -> Option(msg)) {
  spec.receive
}

@internal
pub fn share_spec_value_equal(
  spec: ShareSpec(p, m, msg),
) -> Option(fn(Erased, Erased) -> Bool) {
  spec.value_equal
}
