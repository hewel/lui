import gleam/dynamic.{type Dynamic}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/internal/keep_alive_engine
@target(javascript)
import lui/internal/mount_engine
@target(javascript)
import lui/internal/slot_engine
import lui/mount.{type Mount}
import lui/step.{type ReadKey}

/// Typed DOM/host property value (used for controlled inputs, `<dialog>` modal,
/// `[popover]`, and custom element JS properties).
pub type PropValue {
  StringProp(String)
  BoolProp(Bool)
  IntProp(Int)
  FloatProp(Float)
  ModalProp
  DynamicProp(Dynamic)
}

/// Element attribute, DOM property, or scoped element ref key.
pub type Attr {
  /// HTML/SVG attribute (`setAttribute` / `removeAttribute`; boolean presence uses `""`).
  Attribute(name: String, value: String)
  /// Direct host property (`el[name] = value`), patched after children for controlled controls.
  Property(name: String, value: PropValue)
  /// Scoped element ref key attached to the owning component instance.
  RefKey(name: String)
}

/// Controls when `event.preventDefault()` is invoked by the host.
pub type PreventDefault {
  NeverPrevent
  /// Calls `preventDefault()` only when the event handler returns `Some(msg)`.
  PreventOnHandled
  /// Calls `preventDefault()` unconditionally before running the handler.
  PreventAlways
}

/// Declarative per-event behavior options (no `stopPropagation`, `passive`, or `capture`).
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

/// Plain-data event payloads delivered to component handlers (never raw DOM `Event`).
pub type EventPayload {
  EmptyPayload
  PointerPayload(
    client_x: Float,
    client_y: Float,
    page_x: Float,
    page_y: Float,
    button: Int,
    buttons: Int,
    pointer_id: Int,
    pointer_type: String,
    is_primary: Bool,
    alt_key: Bool,
    ctrl_key: Bool,
    meta_key: Bool,
    shift_key: Bool,
  )
  KeyPayload(
    key: String,
    code: String,
    repeat: Bool,
    is_composing: Bool,
    alt_key: Bool,
    ctrl_key: Bool,
    meta_key: Bool,
    shift_key: Bool,
  )
  InputPayload(
    value: String,
    data: Option(String),
    input_type: String,
    is_composing: Bool,
  )
  CheckedPayload(checked: Bool, value: String)
  ValuePayload(value: String)
  FocusPayload(related_target_inside: Bool)
  ScrollPayload(
    scroll_top: Float,
    scroll_left: Float,
    scroll_height: Float,
    scroll_width: Float,
    client_height: Float,
    client_width: Float,
  )
  SubmitPayload(
    submitter_name: Option(String),
    submitter_value: Option(String),
    values: List(#(String, String)),
  )
  TogglePayload(open: Bool, new_state: String, old_state: String)
  DragPayload(
    client_x: Float,
    client_y: Float,
    x: Float,
    y: Float,
    width: Float,
    height: Float,
    types: List(String),
    data: List(#(String, String)),
    dropped: Bool,
  )
  PastePayload(text: String)
  CustomPayload(detail: Dynamic)
}

/// Opaque element event handler, including pre-bound headless part handlers.
pub opaque type EventHandler(msg) {
  EventHandler(
    event: String,
    options: EventOptions,
    handler: fn(EventPayload) -> Option(msg),
  )
  StaticHandler(event: String, options: EventOptions, message: msg)
  BoundEvent(
    event: String,
    options: EventOptions,
    owner_instance_id: Int,
    owner_depth: Int,
    dispatch_erased: fn(EventPayload) -> Option(Erased),
  )
}

/// Opaque element mount lifecycle attachment, supporting both consumer and headless owner scopes.
pub opaque type MountHook(msg) {
  OwnMount(mount: Mount(msg))
  BoundMount(owner_instance_id: Int, owner_depth: Int, mount: Mount(Erased))
}

/// Opaque headless part enhancement token returned inside plain Gleam records from
/// headless components and attached to any element via `apply_part(node, part)`.
pub opaque type Part {
  Part(
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    bound_events: List(EventHandler(Erased)),
    bound_mounts: List(MountHook(Erased)),
  )
}

/// Opaque discriminator for mounted child component kinds.
pub opaque type ChildKind {
  NormalChild(component: Erased, def_id: Int)
  LazyChild(handle: Erased, def_id: Int)
  FeatureChild(feature_id: String, token: Int)
  ProvidedSyncFeature(token: Int, component: Erased)
  ProvidedLazyFeature(token: Int, handle: Erased)
}

/// Labelled internal optional callback avoiding V8's 76B `Some[0]` elements backing array
/// on hot `ChildSpec` / `HeadlessSpec` allocations.
@internal
pub type OptCallback(a) {
  NoCallback
  WithCallback(call: a)
}

/// Opaque specification for a mounted child component (`Normal`, `Lazy`, or `Feature`).
pub opaque type ChildSpec(msg) {
  ChildSpec(
    kind: ChildKind,
    component_name: String,
    key: String,
    props: Erased,
    on_emit: OptCallback(fn(Erased) -> Option(msg)),
    slots: List(#(String, Node(msg))),
    loading_fallback: Option(fn() -> Node(msg)),
    fallback: Option(fn(String) -> Node(msg)),
    on_failure: Option(fn(String) -> Option(msg)),
  )
}

/// Opaque specification for a mounted headless component providing `parts` to a consumer closure.
pub opaque type HeadlessSpec(msg) {
  HeadlessSpec(
    component: Erased,
    def_id: Int,
    component_name: String,
    key: String,
    props: Erased,
    on_emit: OptCallback(fn(Erased) -> Option(msg)),
    render: fn(Erased) -> Node(msg),
    fallback: Option(fn(String) -> Node(msg)),
    on_failure: Option(fn(String) -> Option(msg)),
  )
}

/// Opaque eviction policy for `KeepAlive` nodes.
pub opaque type KeepAlivePolicy {
  KeepAlways
  KeepWhenKey(predicate: fn(String) -> Bool)
  KeepWhenChild(
    def_id: Int,
    component_name: String,
    child_key: String,
    predicate: fn(Erased, Erased) -> Bool,
  )
}

/// Labelled internal element key avoiding V8's 76B `Some[0]` elements backing array
/// while preserving `Keyed("") != NoKey`.
@internal
pub type ElementKey {
  NoKey
  Keyed(value: String)
}

@internal
pub fn element_key_to_option(key: ElementKey) -> Option(String) {
  case key {
    NoKey -> None
    Keyed(value) -> Some(value)
  }
}

/// Opaque host-agnostic VDOM AST.
///
/// `Element` keeps a flat, compact layout with dedicated `class_name: String` to avoid
/// allocating an `Attr("class", ...)` wrapper on every row in hot benchmarks.
pub opaque type Node(msg) {
  Element(
    tag: String,
    key: ElementKey,
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    events: List(EventHandler(msg)),
    mounts: List(MountHook(msg)),
    children: List(Node(msg)),
  )
  Text(content: String)
  Fragment(children: List(Node(msg)))
  Lazy(
    key: String,
    arg1: Erased,
    arg2: Erased,
    arg3: Erased,
    arity: Int,
    render: fn() -> Node(msg),
  )
  Child(spec: ChildSpec(msg))
  Headless(spec: HeadlessSpec(msg))
  SlotOutlet(name: String)
  KeepAlive(key: String, policy: KeepAlivePolicy, child: Node(msg))
  Empty
}

@target(javascript)
/// Render-time context passed to a component's `view` function.
pub opaque type ViewContext(msg) {
  ViewContext(
    instance_id: Int,
    get_path: fn() -> String,
    read_shared: fn(String) -> Option(Erased),
    is_running_cmd: fn(String, Option(String)) -> Bool,
  )
  LiveViewContext(instance: ffi.ContextInstance)
}

@target(erlang)
pub opaque type ViewContext(msg) {
  ViewContext(
    instance_id: Int,
    get_path: fn() -> String,
    read_shared: fn(String) -> Option(Erased),
    is_running_cmd: fn(String, Option(String)) -> Bool,
  )
}

// --- EventHandler Constructors & EventOptions Helpers ---

const default_event_options_const =
  EventOptions(
    prevent_default: NeverPrevent,
    capture_pointer: False,
    drag_data: [],
    effect_allowed: "",
    drop_accepts: [],
    drop_effect: "",
  )

pub fn default_event_options() -> EventOptions {
  default_event_options_const
}

/// Create a dynamic event handler scoped to the current component's `msg`.
pub fn on(
  event: String,
  options: EventOptions,
  handler: fn(EventPayload) -> Option(msg),
) -> EventHandler(msg) {
  EventHandler(event: event, options: options, handler: handler)
}

/// Create a zero-closure static event handler dispatching `message` on `event`.
pub fn static_handler(
  event: String,
  options: EventOptions,
  message: msg,
) -> EventHandler(msg) {
  StaticHandler(event: event, options: options, message: message)
}

/// Merge two `PreventDefault` settings (`PreventAlways > PreventOnHandled > NeverPrevent`).
pub fn prevent_default_merge(
  a: PreventDefault,
  b: PreventDefault,
) -> PreventDefault {
  case a, b {
    PreventAlways, _ -> PreventAlways
    _, PreventAlways -> PreventAlways
    PreventOnHandled, _ -> PreventOnHandled
    _, PreventOnHandled -> PreventOnHandled
    NeverPrevent, NeverPrevent -> NeverPrevent
  }
}

// --- ViewContext ---

/// Package-internal `ViewContext` factory for `lui/internal/runtime` and `lui/testing/scene`.
@internal
pub fn make_context(
  instance_id: Int,
  get_path: fn() -> String,
  read_shared: fn(String) -> Option(Erased),
  is_running_cmd: fn(String, Option(String)) -> Bool,
) -> ViewContext(msg) {
  ViewContext(
    instance_id: instance_id,
    get_path: get_path,
    read_shared: read_shared,
    is_running_cmd: is_running_cmd,
  )
}

@target(javascript)
/// Package-internal zero-closure live `ViewContext` backed directly by a mounted instance.
@internal
pub fn make_live_context(instance: ffi.ContextInstance) -> ViewContext(msg) {
  LiveViewContext(instance: instance)
}

@target(javascript)
/// Deterministic scoped DOM ID derived from the component instance path (`path-name`).
pub fn id(ctx: ViewContext(msg), name: String) -> String {
  case ctx {
    LiveViewContext(instance) ->
      ffi.ctx_instance_escaped_path(instance)
      <> "-"
      <> ffi.escape_id_segment(name)
    ViewContext(get_path: get_path, ..) -> id_of(get_path(), name, None)
  }
}

@target(erlang)
pub fn id(ctx: ViewContext(msg), name: String) -> String {
  id_of(path(ctx), name, None)
}

@target(javascript)
/// Deterministic keyed scoped DOM ID derived from the component instance path (`path-name-key`).
pub fn id_keyed(ctx: ViewContext(msg), name: String, key: String) -> String {
  case ctx {
    LiveViewContext(instance) ->
      ffi.ctx_instance_escaped_path(instance)
      <> "-"
      <> ffi.escape_id_segment(name)
      <> "-"
      <> ffi.escape_id_segment(key)
    ViewContext(get_path: get_path, ..) -> id_of(get_path(), name, Some(key))
  }
}

@target(erlang)
pub fn id_keyed(ctx: ViewContext(msg), name: String, key: String) -> String {
  id_of(path(ctx), name, Some(key))
}

/// Compute a deterministic scoped ID matching `@effect/ui`'s injective `[A-Za-z0-9]` escaping.
pub fn id_of(path: String, name: String, key: Option(String)) -> String {
  let base = ffi.escape_id_segment(path) <> "-" <> ffi.escape_id_segment(name)
  case key {
    None -> base
    Some(k) -> base <> "-" <> ffi.escape_id_segment(k)
  }
}

@target(javascript)
/// Return the component instance's canonical path string.
pub fn path(ctx: ViewContext(msg)) -> String {
  case ctx {
    LiveViewContext(instance) -> ffi.ctx_instance_path(instance)
    ViewContext(get_path: get_path, ..) -> get_path()
  }
}

@target(erlang)
pub fn path(ctx: ViewContext(msg)) -> String {
  ctx.get_path()
}

@target(javascript)
/// Render a named slot insertion point (`SlotOutlet`).
pub fn slot(name: String) -> Node(msg) {
  slot_engine.register()
  SlotOutlet(name: name)
}

@target(erlang)
pub fn slot(name: String) -> Node(msg) {
  SlotOutlet(name: name)
}

@target(javascript)
/// Read the latest value from the nearest enclosing shared-state owner for `key`.
pub fn read(ctx: ViewContext(msg), key: ReadKey(value)) -> Option(value) {
  let raw_opt = case ctx {
    LiveViewContext(instance) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    ViewContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(erlang)
pub fn read(ctx: ViewContext(msg), key: ReadKey(value)) -> Option(value) {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> None
    Some(raw) -> Some(ffi.unsafe_coerce(raw))
  }
}

@target(javascript)
/// Read shared state with a fallback default value when no enclosing owner exists.
pub fn read_or(
  ctx: ViewContext(msg),
  key: ReadKey(value),
  default: value,
) -> value {
  let raw_opt = case ctx {
    LiveViewContext(instance) ->
      ffi.call_share_read(instance, step.read_key_id(key))
    ViewContext(read_shared: read_shared, ..) ->
      read_shared(step.read_key_id(key))
  }
  case raw_opt {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

@target(erlang)
pub fn read_or(
  ctx: ViewContext(msg),
  key: ReadKey(value),
  default: value,
) -> value {
  case ctx.read_shared(step.read_key_id(key)) {
    None -> default
    Some(raw) -> ffi.unsafe_coerce(raw)
  }
}

@target(javascript)
/// Return `True` if any run of command `name` is currently in flight in this instance.
pub fn is_running(ctx: ViewContext(msg), command_name: String) -> Bool {
  case ctx {
    LiveViewContext(instance) ->
      ffi.call_cmd_is_running(instance, command_name, None)
    ViewContext(is_running_cmd: is_running_cmd, ..) ->
      is_running_cmd(command_name, None)
  }
}

@target(erlang)
pub fn is_running(ctx: ViewContext(msg), command_name: String) -> Bool {
  ctx.is_running_cmd(command_name, None)
}

@target(javascript)
/// Return `True` if a run of `(command_name, group)` is currently in flight in this instance.
pub fn is_running_group(
  ctx: ViewContext(msg),
  command_name: String,
  group: String,
) -> Bool {
  case ctx {
    LiveViewContext(instance) ->
      ffi.call_cmd_is_running(instance, command_name, Some(group))
    ViewContext(is_running_cmd: is_running_cmd, ..) ->
      is_running_cmd(command_name, Some(group))
  }
}

@target(erlang)
pub fn is_running_group(
  ctx: ViewContext(msg),
  command_name: String,
  group: String,
) -> Bool {
  ctx.is_running_cmd(command_name, Some(group))
}

@target(javascript)
/// Runtime instance ID of this `ViewContext`.
pub fn instance_id(ctx: ViewContext(msg)) -> Int {
  case ctx {
    LiveViewContext(instance) -> ffi.ctx_instance_id(instance)
    ViewContext(instance_id: instance_id, ..) -> instance_id
  }
}

@target(erlang)
pub fn instance_id(ctx: ViewContext(msg)) -> Int {
  ctx.instance_id
}

// --- Part Construction & Application ---

const empty_part_const =
  Part(
    class_name: "",
    attrs: [],
    styles: [],
    bound_events: [],
    bound_mounts: [],
  )

pub fn empty_part() -> Part {
  empty_part_const
}

@target(javascript)
/// Package-internal direct zero-remap constructor for `Part` (used by `lui/component.enhance_full`).
@internal
pub fn make_part_direct(
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  bound_events: List(EventHandler(Erased)),
  bound_mounts: List(MountHook(Erased)),
) -> Part {
  case bound_mounts {
    [] -> Nil
    _ -> mount_engine.register()
  }
  Part(
    class_name: class_name,
    attrs: attrs,
    styles: styles,
    bound_events: bound_events,
    bound_mounts: bound_mounts,
  )
}

@target(erlang)
@internal
pub fn make_part_direct(
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  bound_events: List(EventHandler(Erased)),
  bound_mounts: List(MountHook(Erased)),
) -> Part {
  Part(
    class_name: class_name,
    attrs: attrs,
    styles: styles,
    bound_events: bound_events,
    bound_mounts: bound_mounts,
  )
}

/// Compose two headless `Part`s (`b` overlays `a`; token-list attrs merge additively).
pub fn compose_parts(a: Part, b: Part) -> Part {
  let #(merged_class, merged_attrs) =
    merge_part_attrs(
      merge_token_lists(a.class_name, b.class_name),
      a.attrs,
      b.attrs,
    )
  let merged_events = case a.bound_events, b.bound_events {
    [], ys -> ys
    xs, [] -> xs
    xs, ys -> list.append(xs, ys)
  }
  let merged_mounts = case a.bound_mounts, b.bound_mounts {
    [], ys -> ys
    xs, [] -> xs
    xs, ys -> list.append(xs, ys)
  }
  Part(
    class_name: merged_class,
    attrs: merged_attrs,
    styles: merge_styles(a.styles, b.styles),
    bound_events: merged_events,
    bound_mounts: merged_mounts,
  )
}

/// Apply an opaque headless `Part` to an `Element` node.
///
/// - Token-list attributes (`class`, `rel`, `aria-controls`, `aria-describedby`,
///   `aria-flowto`, `aria-labelledby`, `aria-owns`) merge additively without duplicates.
/// - Other part attributes, properties, and styles override existing consumer values.
/// - Part event handlers and mounts attach targeting the headless component owner instance.
pub fn apply_part(node: Node(msg), part: Part) -> Node(msg) {
  case node {
    Element(tag, key, class_name, attrs, styles, events, mounts, children) -> {
      let base_class = case part.class_name {
        "" -> class_name
        pc -> merge_token_lists(class_name, pc)
      }
      let #(next_class, next_attrs) = case part.attrs {
        [] -> #(base_class, attrs)
        pa ->
          case attrs {
            [] ->
              case has_class_attr(pa) {
                False -> #(base_class, pa)
                True -> merge_part_attrs(base_class, [], pa)
              }
            _ -> merge_part_attrs(base_class, attrs, pa)
          }
      }
      let next_styles = case part.styles {
        [] -> styles
        ps ->
          case styles {
            [] -> ps
            _ -> merge_styles(styles, ps)
          }
      }
      let next_events = case part.bound_events {
        [] -> events
        pe ->
          case events {
            [] -> ffi.unsafe_coerce(pe)
            _ -> list.append(events, ffi.unsafe_coerce(pe))
          }
      }
      let next_mounts = case part.bound_mounts {
        [] -> mounts
        pm ->
          case mounts {
            [] -> ffi.unsafe_coerce(pm)
            _ -> list.append(mounts, ffi.unsafe_coerce(pm))
          }
      }
      Element(
        tag: tag,
        key: key,
        class_name: next_class,
        attrs: next_attrs,
        styles: next_styles,
        events: next_events,
        mounts: next_mounts,
        children: children,
      )
    }
    other -> other
  }
}

fn has_class_attr(attrs: List(Attr)) -> Bool {
  case attrs {
    [] -> False
    [Attribute("class", _), ..] -> True
    [_, ..rest] -> has_class_attr(rest)
  }
}

// --- Core Node Constructors & Pipeable Modifiers ---

/// Create an `Element` node with `tag` and `children`.
pub fn element(tag: String, children: List(Node(msg))) -> Node(msg) {
  Element(
    tag: tag,
    key: NoKey,
    class_name: "",
    attrs: [],
    styles: [],
    events: [],
    mounts: [],
    children: children,
  )
}

/// Create a `Text` node.
pub fn text(content: String) -> Node(msg) {
  Text(content: content)
}

/// Create a `Fragment` node.
pub fn fragment(children: List(Node(msg))) -> Node(msg) {
  Fragment(children: children)
}

/// Create an `Empty` node.
pub fn empty() -> Node(msg) {
  Empty
}

/// Conditionally render a node when `cond` is `True`, else `Empty`.
pub fn when(cond: Bool, render: fn() -> Node(msg)) -> Node(msg) {
  case cond {
    True -> render()
    False -> Empty
  }
}

/// Memoize a subtree by 1 argument using fast identity + structural comparison (`identical` fast path with Gleam `==`).
pub fn lazy(key: String, arg: a, render: fn(a) -> Node(msg)) -> Node(msg) {
  let zero = ffi.unsafe_coerce(Nil)
  Lazy(
    key: key,
    arg1: ffi.unsafe_coerce(arg),
    arg2: zero,
    arg3: zero,
    arity: 1,
    render: fn() { render(arg) },
  )
}

/// Memoize a subtree by 2 arguments using fast identity + structural comparison (`identical` fast path with Gleam `==`, no tuple allocation).
pub fn lazy2(
  key: String,
  a: a,
  b: b,
  render: fn(a, b) -> Node(msg),
) -> Node(msg) {
  Lazy(
    key: key,
    arg1: ffi.unsafe_coerce(a),
    arg2: ffi.unsafe_coerce(b),
    arg3: ffi.unsafe_coerce(Nil),
    arity: 2,
    render: fn() { render(a, b) },
  )
}

/// Memoize a subtree by 3 arguments using fast identity + structural comparison (`identical` fast path with Gleam `==`).
pub fn lazy3(
  key: String,
  a: a,
  b: b,
  c: c,
  render: fn(a, b, c) -> Node(msg),
) -> Node(msg) {
  Lazy(
    key: key,
    arg1: ffi.unsafe_coerce(a),
    arg2: ffi.unsafe_coerce(b),
    arg3: ffi.unsafe_coerce(c),
    arity: 3,
    render: fn() { render(a, b, c) },
  )
}

@target(javascript)
/// Package-internal helper to register the tree-shakeable KeepAlive engine.
@internal
pub fn register_keep_alive() -> Nil {
  keep_alive_engine.register(fn(raw_policy) {
    let policy: KeepAlivePolicy = ffi.unsafe_coerce(raw_policy)
    case policy {
      KeepAlways -> keep_alive_engine.KaAlways
      KeepWhenKey(pred) -> keep_alive_engine.KaWhenKey(pred)
      KeepWhenChild(def_id, component_name, child_key, pred) ->
        keep_alive_engine.KaWhenChild(def_id, component_name, child_key, pred)
    }
  })
}

@target(erlang)
@internal
pub fn register_keep_alive() -> Nil {
  Nil
}

@target(javascript)
/// Park a child component's DOM and live state off-screen whenever unrendered.
pub fn keep_alive(key: String, child: Node(msg)) -> Node(msg) {
  register_keep_alive()
  KeepAlive(key: key, policy: KeepAlways, child: child)
}

@target(erlang)
pub fn keep_alive(key: String, child: Node(msg)) -> Node(msg) {
  KeepAlive(key: key, policy: KeepAlways, child: child)
}

@target(javascript)
/// Park a child subtree off-screen conditionally while `keep(key)` returns `True`.
pub fn keep_alive_when(
  key: String,
  keep: fn(String) -> Bool,
  child: Node(msg),
) -> Node(msg) {
  register_keep_alive()
  KeepAlive(key: key, policy: KeepWhenKey(keep), child: child)
}

@target(erlang)
pub fn keep_alive_when(
  key: String,
  keep: fn(String) -> Bool,
  child: Node(msg),
) -> Node(msg) {
  KeepAlive(key: key, policy: KeepWhenKey(keep), child: child)
}

/// Set reconciliation key on an `Element`.
pub fn with_key(node: Node(msg), key: String) -> Node(msg) {
  case node {
    Element(tag, _old_key, cls, attrs, styles, events, mounts, children) ->
      Element(
        tag,
        Keyed(value: key),
        cls,
        attrs,
        styles,
        events,
        mounts,
        children,
      )
    other -> other
  }
}

/// Append one or more space-separated CSS class tokens to an `Element` (deduplicated in order).
pub fn with_class(node: Node(msg), class_name: String) -> Node(msg) {
  case class_name, node {
    "", _ -> node
    _, Element(tag, key, "", attrs, styles, events, mounts, children) ->
      Element(tag, key, class_name, attrs, styles, events, mounts, children)
    _, Element(tag, key, existing, attrs, styles, events, mounts, children) ->
      Element(
        tag,
        key,
        merge_token_lists(existing, class_name),
        attrs,
        styles,
        events,
        mounts,
        children,
      )
    _, other -> other
  }
}

/// Append conditional CSS classes from a `#(class_name, enabled)` list.
pub fn with_classes(
  node: Node(msg),
  classes: List(#(String, Bool)),
) -> Node(msg) {
  let added =
    classes
    |> list.filter_map(fn(pair) {
      case pair.1 && pair.0 != "" {
        True -> Ok(pair.0)
        False -> Error(Nil)
      }
    })
    |> string.join(" ")
  with_class(node, added)
}

/// Set an attribute on an `Element` (replaces existing attribute with the same name).
pub fn with_attr(node: Node(msg), name: String, value: String) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, events, mounts, children) ->
      case name == "class" {
        True ->
          Element(tag, key, value, attrs, styles, events, mounts, children)
        False -> {
          let next_attrs = case attrs {
            [] -> [Attribute(name, value)]
            _ -> upsert_attr(attrs, Attribute(name, value))
          }
          Element(tag, key, cls, next_attrs, styles, events, mounts, children)
        }
      }
    other -> other
  }
}

/// Set a boolean presence attribute (`""` when `True`, omitted/removed when `False`).
pub fn with_bool_attr(
  node: Node(msg),
  name: String,
  enabled: Bool,
) -> Node(msg) {
  case enabled {
    True -> with_attr(node, name, "")
    False ->
      case node {
        Element(_, _, _, [], _, _, _, _) -> node
        Element(tag, key, cls, attrs, styles, events, mounts, children) ->
          case has_attr_name(attrs, name) {
            False -> node
            True ->
              Element(
                tag,
                key,
                cls,
                remove_attr_by_name(attrs, name),
                styles,
                events,
                mounts,
                children,
              )
          }
        other -> other
      }
  }
}

fn has_attr_name(attrs: List(Attr), name: String) -> Bool {
  case attrs {
    [] -> False
    [Attribute(n, _), ..] if n == name -> True
    [_, ..rest] -> has_attr_name(rest, name)
  }
}

/// Set a DOM/host property (including controlled props `value`, `checked`, `selected`, `open`, `popoverOpen`).
pub fn with_prop(node: Node(msg), name: String, value: PropValue) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, events, mounts, children) -> {
      let next_attrs = case attrs {
        [] -> [Property(name, value)]
        _ -> upsert_attr(attrs, Property(name, value))
      }
      Element(tag, key, cls, next_attrs, styles, events, mounts, children)
    }
    other -> other
  }
}

/// Attach a scoped ref key to an `Element`.
pub fn with_ref(node: Node(msg), ref_name: String) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, events, mounts, children) -> {
      let next_attrs = case attrs {
        [] -> [RefKey(ref_name)]
        _ -> list.append(attrs, [RefKey(ref_name)])
      }
      Element(tag, key, cls, next_attrs, styles, events, mounts, children)
    }
    other -> other
  }
}

/// Set an inline CSS style property on an `Element`.
pub fn with_style(node: Node(msg), name: String, value: String) -> Node(msg) {
  case value, node {
    "", _ -> node
    _, Element(tag, key, cls, attrs, styles, events, mounts, children) -> {
      let next_styles = case styles {
        [] -> [#(name, value)]
        _ -> upsert_style(styles, name, value)
      }
      Element(tag, key, cls, attrs, next_styles, events, mounts, children)
    }
    _, other -> other
  }
}

/// Attach an `EventHandler(msg)` to an `Element`.
pub fn with_event(node: Node(msg), handler: EventHandler(msg)) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, [], mounts, children) ->
      Element(tag, key, cls, attrs, styles, [handler], mounts, children)
    Element(tag, key, cls, attrs, styles, events, mounts, children) ->
      Element(
        tag,
        key,
        cls,
        attrs,
        styles,
        list.append(events, [handler]),
        mounts,
        children,
      )
    other -> other
  }
}

@target(javascript)
/// Attach a `Mount(msg)` lifecycle hook to an `Element`.
pub fn with_mount(node: Node(msg), m: Mount(msg)) -> Node(msg) {
  mount_engine.register()
  case node {
    Element(tag, key, cls, attrs, styles, events, [], children) ->
      Element(tag, key, cls, attrs, styles, events, [OwnMount(m)], children)
    Element(tag, key, cls, attrs, styles, events, mounts, children) ->
      Element(
        tag,
        key,
        cls,
        attrs,
        styles,
        events,
        list.append(mounts, [OwnMount(m)]),
        children,
      )
    other -> other
  }
}

@target(erlang)
pub fn with_mount(node: Node(msg), m: Mount(msg)) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, events, [], children) ->
      Element(tag, key, cls, attrs, styles, events, [OwnMount(m)], children)
    Element(tag, key, cls, attrs, styles, events, mounts, children) ->
      Element(
        tag,
        key,
        cls,
        attrs,
        styles,
        events,
        list.append(mounts, [OwnMount(m)]),
        children,
      )
    other -> other
  }
}

/// Append children to an `Element`.
pub fn with_children(node: Node(msg), kids: List(Node(msg))) -> Node(msg) {
  case node {
    Element(tag, key, cls, attrs, styles, events, mounts, []) ->
      Element(tag, key, cls, attrs, styles, events, mounts, kids)
    Element(tag, key, cls, attrs, styles, events, mounts, existing) ->
      Element(
        tag,
        key,
        cls,
        attrs,
        styles,
        events,
        mounts,
        list.append(existing, kids),
      )
    other -> other
  }
}

/// Append a single `Text` child to an `Element`.
pub fn with_text(node: Node(msg), content: String) -> Node(msg) {
  with_children(node, [Text(content)])
}

// --- Normalization & Classification Helpers ---

/// Normalize a child node list: flatten `Fragment`s, drop `Empty` and empty `Text("")`,
/// and coalesce adjacent `Text` nodes into a single `Text` node so SSR and hydration
/// never disagree on text node boundaries.
pub fn normalize_children(children: List(Node(msg))) -> List(Node(msg)) {
  case is_already_normalized(children, False) {
    True -> children
    False ->
      children
      |> flatten_and_coalesce([])
      |> list.reverse
  }
}

fn is_already_normalized(nodes: List(Node(msg)), prev_was_text: Bool) -> Bool {
  case nodes {
    [] -> True
    [Empty, ..] -> False
    [Fragment(_), ..] -> False
    [Text(""), ..] -> False
    [Text(_), ..rest] ->
      case prev_was_text {
        True -> False
        False -> is_already_normalized(rest, True)
      }
    [_, ..rest] -> is_already_normalized(rest, False)
  }
}

fn flatten_and_coalesce(
  nodes: List(Node(msg)),
  acc_rev: List(Node(msg)),
) -> List(Node(msg)) {
  case nodes {
    [] -> acc_rev
    [Empty, ..rest] -> flatten_and_coalesce(rest, acc_rev)
    [Text(""), ..rest] -> flatten_and_coalesce(rest, acc_rev)
    [Fragment(inner), ..rest] -> {
      let next_acc = flatten_and_coalesce(inner, acc_rev)
      flatten_and_coalesce(rest, next_acc)
    }
    [Text(t), ..rest] ->
      case acc_rev {
        [Text(prev), ..tail] ->
          flatten_and_coalesce(rest, [Text(prev <> t), ..tail])
        _ -> flatten_and_coalesce(rest, [Text(t), ..acc_rev])
      }
    [node, ..rest] -> flatten_and_coalesce(rest, [node, ..acc_rev])
  }
}

/// Split two space-separated token strings and deduplicate tokens preserving order.
pub fn merge_token_lists(existing: String, added: String) -> String {
  ffi.merge_token_lists_fast(existing, added)
}

/// Returns `True` for the 7 HTML/ARIA token-list attributes that merge additively
/// across headless `Part` layers (`class`, `rel`, `aria-controls`, `aria-describedby`,
/// `aria-flowto`, `aria-labelledby`, `aria-owns`).
pub fn is_token_list_attr(name: String) -> Bool {
  case name {
    "class"
    | "rel"
    | "aria-controls"
    | "aria-describedby"
    | "aria-flowto"
    | "aria-labelledby"
    | "aria-owns" -> True
    _ -> False
  }
}

/// Returns `True` for the 26 SVG element tags created in the SVG XML namespace.
pub fn is_svg_tag(tag: String) -> Bool {
  ffi.is_svg_tag(tag)
}

/// Returns `True` for the 13 HTML void tags that have no closing tag or children.
pub fn is_void_tag(tag: String) -> Bool {
  case tag {
    "area"
    | "base"
    | "br"
    | "col"
    | "embed"
    | "hr"
    | "img"
    | "input"
    | "link"
    | "meta"
    | "source"
    | "track"
    | "wbr" -> True
    _ -> False
  }
}

// =============================================================================
// Package-Internal Pure-Gleam AST Projections & Constructors
// (Consumed by `lui/internal/kernel`, `lui/internal/runtime`, `lui/html/server`,
//  `lui/component`, and `lui/testing/test_host`.)
// =============================================================================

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

@internal
pub fn node_kind(node: Node(msg)) -> NodeKind {
  case node {
    Element(..) -> ElementKind
    Text(_) -> TextKind
    Child(_) -> ChildKindNode
    Headless(_) -> HeadlessKind
    Lazy(..) -> LazyKind
    Empty -> EmptyKind
    Fragment(_) -> FragmentKind
    KeepAlive(..) -> KeepAliveKind
    SlotOutlet(_) -> SlotKind
  }
}

@internal
pub fn with_element0(
  node: Node(msg),
  on_element: fn(
    String,
    ElementKey,
    String,
    List(Attr),
    List(#(String, String)),
    List(EventHandler(msg)),
    List(MountHook(msg)),
    List(Node(msg)),
  ) -> r,
  fallback: r,
) -> r {
  case node {
    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      on_element(tag, key, class_name, attrs, styles, events, mounts, children)
    _ -> fallback
  }
}

@internal
pub fn with_element3(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  on_element: fn(
    a,
    b,
    c,
    String,
    ElementKey,
    String,
    List(Attr),
    List(#(String, String)),
    List(EventHandler(msg)),
    List(MountHook(msg)),
    List(Node(msg)),
  ) -> r,
  fallback: r,
) -> r {
  case node {
    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      on_element(
        a,
        b,
        c,
        tag,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
      )
    _ -> fallback
  }
}

@internal
pub fn with_element4(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  on_element: fn(
    a,
    b,
    c,
    d,
    String,
    ElementKey,
    String,
    List(Attr),
    List(#(String, String)),
    List(EventHandler(msg)),
    List(MountHook(msg)),
    List(Node(msg)),
  ) -> r,
  fallback: r,
) -> r {
  case node {
    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      on_element(
        a,
        b,
        c,
        d,
        tag,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
      )
    _ -> fallback
  }
}

@internal
pub fn with_element6(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  e: e,
  f: f,
  on_element: fn(
    a,
    b,
    c,
    d,
    e,
    f,
    String,
    ElementKey,
    String,
    List(Attr),
    List(#(String, String)),
    List(EventHandler(msg)),
    List(MountHook(msg)),
    List(Node(msg)),
  ) -> r,
  fallback: r,
) -> r {
  case node {
    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      on_element(
        a,
        b,
        c,
        d,
        e,
        f,
        tag,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
      )
    _ -> fallback
  }
}

@internal
pub fn element_tag(node: Node(msg)) -> String {
  case node {
    Element(tag:, ..) -> tag
    _ -> ""
  }
}

@internal
pub fn element_key(node: Node(msg)) -> ElementKey {
  case node {
    Element(key:, ..) -> key
    _ -> NoKey
  }
}

@internal
pub fn text_content(node: Node(msg)) -> String {
  case node {
    Text(content) -> content
    _ -> ""
  }
}

@internal
pub fn fragment_nodes(node: Node(msg)) -> List(Node(msg)) {
  case node {
    Fragment(children) -> children
    _ -> []
  }
}

@internal
pub fn lazy_render(node: Node(msg)) -> fn() -> Node(msg) {
  case node {
    Lazy(render:, ..) -> render
    _ -> empty
  }
}

@internal
pub fn lazy_key(node: Node(msg)) -> String {
  case node {
    Lazy(key:, ..) -> key
    _ -> ""
  }
}

@internal
pub fn lazy_arg1(node: Node(msg)) -> Erased {
  case node {
    Lazy(arg1:, ..) -> arg1
    _ -> ffi.unsafe_coerce(Nil)
  }
}

@internal
pub fn lazy_arg2(node: Node(msg)) -> Erased {
  case node {
    Lazy(arg2:, ..) -> arg2
    _ -> ffi.unsafe_coerce(Nil)
  }
}

@internal
pub fn lazy_arg3(node: Node(msg)) -> Erased {
  case node {
    Lazy(arg3:, ..) -> arg3
    _ -> ffi.unsafe_coerce(Nil)
  }
}

@internal
pub fn lazy_arity(node: Node(msg)) -> Int {
  case node {
    Lazy(arity:, ..) -> arity
    _ -> 0
  }
}

@internal
pub fn child_identity_matches(
  node: Node(msg),
  key: String,
  name: String,
  token: Int,
) -> Bool {
  case node {
    Child(spec) ->
      spec.key == key
      && spec.component_name == name
      && child_kind_token(spec) == token
    _ -> False
  }
}

@internal
pub fn headless_identity_matches(
  node: Node(msg),
  key: String,
  name: String,
  def_id: Int,
) -> Bool {
  case node {
    Headless(spec) ->
      spec.key == key && spec.component_name == name && spec.def_id == def_id
    _ -> False
  }
}

@internal
pub fn with_child_spec0(
  node: Node(msg),
  on_child: fn(ChildSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Child(spec) -> on_child(spec)
    _ -> fallback
  }
}

@internal
pub fn with_child_spec3(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  on_child: fn(a, b, c, ChildSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Child(spec) -> on_child(a, b, c, spec)
    _ -> fallback
  }
}

@internal
pub fn with_child_spec4(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  on_child: fn(a, b, c, d, ChildSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Child(spec) -> on_child(a, b, c, d, spec)
    _ -> fallback
  }
}

@internal
pub fn with_child_spec6(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  e: e,
  f: f,
  on_child: fn(a, b, c, d, e, f, ChildSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Child(spec) -> on_child(a, b, c, d, e, f, spec)
    _ -> fallback
  }
}

@internal
pub fn with_headless_spec0(
  node: Node(msg),
  on_headless: fn(HeadlessSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Headless(spec) -> on_headless(spec)
    _ -> fallback
  }
}

@internal
pub fn with_headless_spec3(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  on_headless: fn(a, b, c, HeadlessSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Headless(spec) -> on_headless(a, b, c, spec)
    _ -> fallback
  }
}

@internal
pub fn with_headless_spec4(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  on_headless: fn(a, b, c, d, HeadlessSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Headless(spec) -> on_headless(a, b, c, d, spec)
    _ -> fallback
  }
}

@internal
pub fn with_headless_spec6(
  node: Node(msg),
  a: a,
  b: b,
  c: c,
  d: d,
  e: e,
  f: f,
  on_headless: fn(a, b, c, d, e, f, HeadlessSpec(msg)) -> r,
  fallback: r,
) -> r {
  case node {
    Headless(spec) -> on_headless(a, b, c, d, e, f, spec)
    _ -> fallback
  }
}

@internal
pub fn slot_name(node: Node(msg)) -> String {
  case node {
    SlotOutlet(name) -> name
    _ -> ""
  }
}

@internal
pub fn kept_child(node: Node(msg)) -> Node(msg) {
  case node {
    KeepAlive(child:, ..) -> child
    _ -> Empty
  }
}

@internal
pub fn keep_alive_key(node: Node(msg)) -> String {
  case node {
    KeepAlive(key:, ..) -> key
    _ -> ""
  }
}

@internal
pub fn keep_alive_policy(node: Node(msg)) -> KeepAlivePolicy {
  case node {
    KeepAlive(policy:, ..) -> policy
    _ -> KeepAlways
  }
}

@internal
pub type ChildNodeKind {
  NormalChildKind
  LazyChildKind
  FeatureChildKind
  ProvidedSyncKind
  ProvidedLazyKind
}

@internal
pub fn child_kind(spec: ChildSpec(msg)) -> ChildNodeKind {
  case spec.kind {
    NormalChild(_, _) -> NormalChildKind
    LazyChild(_, _) -> LazyChildKind
    FeatureChild(_, _) -> FeatureChildKind
    ProvidedSyncFeature(_, _) -> ProvidedSyncKind
    ProvidedLazyFeature(_, _) -> ProvidedLazyKind
  }
}

@internal
pub fn child_kind_payload(spec: ChildSpec(msg)) -> Erased {
  case spec.kind {
    NormalChild(comp, _) | ProvidedSyncFeature(_, comp) -> comp
    LazyChild(handle, _) | ProvidedLazyFeature(_, handle) -> handle
    FeatureChild(_, _) -> ffi.unsafe_coerce(Nil)
  }
}

@internal
pub fn child_kind_feature_id(spec: ChildSpec(msg)) -> String {
  case spec.kind {
    FeatureChild(feature_id, _) -> feature_id
    NormalChild(_, _)
    | LazyChild(_, _)
    | ProvidedSyncFeature(_, _)
    | ProvidedLazyFeature(_, _) -> ""
  }
}

@internal
pub fn child_kind_token(spec: ChildSpec(msg)) -> Int {
  case spec.kind {
    NormalChild(_, def_id) | LazyChild(_, def_id) -> def_id
    ProvidedSyncFeature(token, _) | ProvidedLazyFeature(token, _) -> token
    FeatureChild(_, token) -> token
  }
}

@internal
pub fn child_name(spec: ChildSpec(msg)) -> String {
  spec.component_name
}

@internal
pub fn child_key(spec: ChildSpec(msg)) -> String {
  spec.key
}

@internal
pub fn child_props(spec: ChildSpec(msg)) -> Erased {
  spec.props
}

@internal
pub fn child_on_emit(
  spec: ChildSpec(msg),
) -> OptCallback(fn(Erased) -> Option(msg)) {
  spec.on_emit
}

@internal
pub fn child_slots(spec: ChildSpec(msg)) -> List(#(String, Node(msg))) {
  spec.slots
}

@internal
pub fn child_loading_fallback(
  spec: ChildSpec(msg),
) -> Option(fn() -> Node(msg)) {
  spec.loading_fallback
}

@internal
pub fn child_fallback(spec: ChildSpec(msg)) -> Option(fn(String) -> Node(msg)) {
  spec.fallback
}

@internal
pub fn child_on_failure(
  spec: ChildSpec(msg),
) -> Option(fn(String) -> Option(msg)) {
  spec.on_failure
}

@internal
pub fn headless_def_id(spec: HeadlessSpec(msg)) -> Int {
  spec.def_id
}

@internal
pub fn headless_name(spec: HeadlessSpec(msg)) -> String {
  spec.component_name
}

@internal
pub fn headless_key(spec: HeadlessSpec(msg)) -> String {
  spec.key
}

@internal
pub fn headless_component(spec: HeadlessSpec(msg)) -> Erased {
  spec.component
}

@internal
pub fn headless_props(spec: HeadlessSpec(msg)) -> Erased {
  spec.props
}

@internal
pub fn headless_on_emit(
  spec: HeadlessSpec(msg),
) -> OptCallback(fn(Erased) -> Option(msg)) {
  spec.on_emit
}

@internal
pub fn headless_render(spec: HeadlessSpec(msg)) -> fn(Erased) -> Node(msg) {
  spec.render
}

@internal
pub fn headless_fallback(
  spec: HeadlessSpec(msg),
) -> Option(fn(String) -> Node(msg)) {
  spec.fallback
}

@internal
pub fn headless_on_failure(
  spec: HeadlessSpec(msg),
) -> Option(fn(String) -> Option(msg)) {
  spec.on_failure
}

// --- Package-Internal Child / Headless / KeepAlive Node Constructors ---

fn make_child_node(
  kind: ChildKind,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  loading_fallback: Option(fn() -> Node(msg)),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  Child(ChildSpec(
    kind: kind,
    component_name: name,
    key: key,
    props: props,
    on_emit: on_emit,
    slots: slots,
    loading_fallback: loading_fallback,
    fallback: fallback,
    on_failure: on_failure,
  ))
}

@internal
pub fn normal_child_node(
  comp: Erased,
  def_id: Int,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  make_child_node(
    NormalChild(comp, def_id),
    name,
    key,
    props,
    on_emit,
    slots,
    None,
    fallback,
    on_failure,
  )
}

@internal
pub fn lazy_child_node(
  handle: Erased,
  def_id: Int,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  loading_fallback: Option(fn() -> Node(msg)),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  make_child_node(
    LazyChild(handle, def_id),
    name,
    key,
    props,
    on_emit,
    slots,
    loading_fallback,
    fallback,
    on_failure,
  )
}

@internal
pub fn feature_child_node(
  feature_id: String,
  token: Int,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  loading_fallback: Option(fn() -> Node(msg)),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  make_child_node(
    FeatureChild(feature_id, token),
    name,
    key,
    props,
    on_emit,
    slots,
    loading_fallback,
    fallback,
    on_failure,
  )
}

@internal
pub fn provided_sync_child_node(
  token: Int,
  comp: Erased,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  loading_fallback: Option(fn() -> Node(msg)),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  make_child_node(
    ProvidedSyncFeature(token, comp),
    name,
    key,
    props,
    on_emit,
    slots,
    loading_fallback,
    fallback,
    on_failure,
  )
}

@internal
pub fn provided_lazy_child_node(
  token: Int,
  handle: Erased,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  slots: List(#(String, Node(msg))),
  loading_fallback: Option(fn() -> Node(msg)),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  make_child_node(
    ProvidedLazyFeature(token, handle),
    name,
    key,
    props,
    on_emit,
    slots,
    loading_fallback,
    fallback,
    on_failure,
  )
}

@internal
pub fn headless_node(
  comp: Erased,
  def_id: Int,
  name: String,
  key: String,
  props: Erased,
  on_emit: OptCallback(fn(Erased) -> Option(msg)),
  render: fn(Erased) -> Node(msg),
  fallback: Option(fn(String) -> Node(msg)),
  on_failure: Option(fn(String) -> Option(msg)),
) -> Node(msg) {
  Headless(HeadlessSpec(
    component: comp,
    def_id: def_id,
    component_name: name,
    key: key,
    props: props,
    on_emit: on_emit,
    render: render,
    fallback: fallback,
    on_failure: on_failure,
  ))
}

@target(javascript)
@internal
pub fn keep_alive_child_node(
  key: String,
  def_id: Int,
  component_name: String,
  child_key: String,
  predicate: fn(Erased, Erased) -> Bool,
  child: Node(msg),
) -> Node(msg) {
  register_keep_alive()
  KeepAlive(
    key: key,
    policy: KeepWhenChild(def_id, component_name, child_key, predicate),
    child: child,
  )
}

@target(erlang)
@internal
pub fn keep_alive_child_node(
  key: String,
  def_id: Int,
  component_name: String,
  child_key: String,
  predicate: fn(Erased, Erased) -> Bool,
  child: Node(msg),
) -> Node(msg) {
  KeepAlive(
    key: key,
    policy: KeepWhenChild(def_id, component_name, child_key, predicate),
    child: child,
  )
}

// --- Package-Internal EventHandler & MountHook Projections ---

@internal
pub type EventHandlerKind {
  StaticEventKind
  DynamicEventKind
  BoundEventKind
}

@internal
pub fn event_handler_kind(handler: EventHandler(msg)) -> EventHandlerKind {
  case handler {
    StaticHandler(..) -> StaticEventKind
    EventHandler(..) -> DynamicEventKind
    BoundEvent(..) -> BoundEventKind
  }
}

@internal
pub fn event_name(handler: EventHandler(msg)) -> String {
  handler.event
}

@internal
pub fn event_options(handler: EventHandler(msg)) -> EventOptions {
  handler.options
}

@internal
pub fn scene_message(
  handler: EventHandler(msg),
  payload: EventPayload,
) -> Option(msg) {
  case handler {
    EventHandler(_, _, f) -> f(payload)
    StaticHandler(_, _, m) -> Some(m)
    BoundEvent(..) -> None
  }
}

@internal
pub fn event_static_erased(handler: EventHandler(msg)) -> Erased {
  case handler {
    StaticHandler(message:, ..) -> ffi.unsafe_coerce(message)
    EventHandler(..) | BoundEvent(..) -> ffi.unsafe_coerce(Nil)
  }
}

@internal
pub fn event_dynamic_erased(
  handler: EventHandler(msg),
) -> fn(EventPayload) -> Option(Erased) {
  case handler {
    EventHandler(handler: f, ..) -> ffi.unsafe_coerce(f)
    StaticHandler(..) | BoundEvent(..) -> fn(_) { None }
  }
}

@internal
pub fn event_bound_owner_id(handler: EventHandler(msg)) -> Int {
  case handler {
    BoundEvent(owner_instance_id:, ..) -> owner_instance_id
    StaticHandler(..) | EventHandler(..) -> 0
  }
}

@internal
pub fn event_bound_depth(handler: EventHandler(msg)) -> Int {
  case handler {
    BoundEvent(owner_depth:, ..) -> owner_depth
    StaticHandler(..) | EventHandler(..) -> 0
  }
}

@internal
pub fn event_bound_dispatch(
  handler: EventHandler(msg),
) -> fn(EventPayload) -> Option(Erased) {
  case handler {
    BoundEvent(dispatch_erased:, ..) -> dispatch_erased
    StaticHandler(..) | EventHandler(..) -> fn(_) { None }
  }
}

@internal
pub fn bind_event_handler(
  handler: EventHandler(msg),
  owner_id: Int,
  owner_depth: Int,
) -> EventHandler(Erased) {
  case handler {
    EventHandler(name, options, f) ->
      BoundEvent(
        event: name,
        options: options,
        owner_instance_id: owner_id,
        owner_depth: owner_depth,
        dispatch_erased: fn(payload) {
          option.map(f(payload), ffi.unsafe_coerce)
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
    BoundEvent(name, options, existing_owner_id, existing_depth, dispatch) ->
      BoundEvent(
        event: name,
        options: options,
        owner_instance_id: existing_owner_id,
        owner_depth: existing_depth,
        dispatch_erased: dispatch,
      )
  }
}

@internal
pub fn make_bound_mount(
  owner_id: Int,
  owner_depth: Int,
  m: Mount(Erased),
) -> MountHook(Erased) {
  BoundMount(owner_instance_id: owner_id, owner_depth: owner_depth, mount: m)
}

@internal
pub fn mount_hook_is_own(hook: MountHook(msg)) -> Bool {
  case hook {
    OwnMount(_) -> True
    BoundMount(..) -> False
  }
}

@internal
pub fn mount_hook_owner_id(hook: MountHook(msg)) -> Int {
  case hook {
    BoundMount(owner_instance_id:, ..) -> owner_instance_id
    OwnMount(_) -> 0
  }
}

@internal
pub fn mount_hook_owner_depth(hook: MountHook(msg)) -> Int {
  case hook {
    BoundMount(owner_depth:, ..) -> owner_depth
    OwnMount(_) -> 0
  }
}

@internal
pub fn mount_hook_mount(hook: MountHook(msg)) -> Mount(Erased) {
  case hook {
    OwnMount(m) -> ffi.unsafe_coerce(m)
    BoundMount(mount: m, ..) -> m
  }
}

// --- Internal Helpers ---

fn merge_part_attrs(
  base_class: String,
  consumer_attrs: List(Attr),
  part_attrs: List(Attr),
) -> #(String, List(Attr)) {
  list.fold(part_attrs, #(base_class, consumer_attrs), fn(acc, attr) {
    let #(cls, attrs) = acc
    case attr {
      Attribute("class", val) -> #(merge_token_lists(cls, val), attrs)
      Attribute(name, val) ->
        case is_token_list_attr(name) {
          True -> #(cls, merge_token_attr(attrs, name, val))
          False -> #(cls, upsert_attr(attrs, attr))
        }
      Property(_, _) -> #(cls, upsert_attr(attrs, attr))
      RefKey(_) -> #(cls, list.append(attrs, [attr]))
    }
  })
}

fn merge_token_attr(
  attrs: List(Attr),
  name: String,
  value: String,
) -> List(Attr) {
  let #(found, rev) =
    list.fold(attrs, #(False, []), fn(acc, item) {
      case item {
        Attribute(n, existing) if n == name -> #(True, [
          Attribute(name, merge_token_lists(existing, value)),
          ..acc.1
        ])
        _ -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([Attribute(name, value), ..rev])
  }
}

fn upsert_attr(attrs: List(Attr), next: Attr) -> List(Attr) {
  let #(found, rev) =
    list.fold(attrs, #(False, []), fn(acc, item) {
      let same = case item, next {
        Attribute(a, _), Attribute(b, _) -> a == b
        Property(a, _), Property(b, _) -> a == b
        _, _ -> False
      }
      case same {
        True -> #(True, [next, ..acc.1])
        False -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([next, ..rev])
  }
}

fn remove_attr_by_name(attrs: List(Attr), name: String) -> List(Attr) {
  list.filter(attrs, fn(item) {
    case item {
      Attribute(n, _) -> n != name
      _ -> True
    }
  })
}

fn upsert_style(
  styles: List(#(String, String)),
  name: String,
  value: String,
) -> List(#(String, String)) {
  let #(found, rev) =
    list.fold(styles, #(False, []), fn(acc, pair) {
      case pair.0 == name {
        True -> #(True, [#(name, value), ..acc.1])
        False -> #(acc.0, [pair, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([#(name, value), ..rev])
  }
}

fn merge_styles(
  base: List(#(String, String)),
  overlay: List(#(String, String)),
) -> List(#(String, String)) {
  list.fold(overlay, base, fn(acc, pair) { upsert_style(acc, pair.0, pair.1) })
}
