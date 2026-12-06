import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/command.{type Command}
import lui/component.{type Component, type SharedKey, type UpdateContext}
import lui/head.{type ResolvedHead}
import lui/internal/ffi.{type Erased}
import lui/internal/kernel
import lui/renderer
import lui/step.{type OwnerSend}
import lui/view.{
  type Attr, type EventHandler, type EventPayload, type Node,
  type PreventDefault, type PropValue, type ViewContext, Attribute, BoolProp,
  BoundEvent, Child, Element, Empty, EventHandler, FloatProp, Fragment, Headless,
  InputPayload, IntProp, KeepAlive, Lazy, NeverPrevent, PreventAlways,
  PreventOnHandled, Property, RefKey, SlotOutlet, StaticHandler, StringProp,
  Text,
}

/// Snapshot of a rendered element inside a `Scene` for view assertions.
pub type SceneElement {
  SceneElement(
    tag: String,
    key: Option(String),
    class_name: String,
    attrs: List(#(String, String)),
    props: List(#(String, PropValue)),
    styles: List(#(String, String)),
    text: String,
    html: String,
  )
}

/// Pure single-component view and interaction test harness.
///
/// Renders `comp.view` without mounting child components or requiring a host DOM,
/// supports injecting `shared` context values and named `slots`, fires events
/// with parent-chain bubbling through `comp.update`, and captures emitted events,
/// commands, and upward owner sends.
pub opaque type Scene(props, model, msg, event) {
  Scene(
    comp: Component(props, model, msg, event),
    instance_id: Int,
    path: String,
    props: props,
    model: model,
    slots: Dict(String, Node(msg)),
    shared_values: Dict(String, Erased),
    running_commands: List(#(String, Option(String))),
    emitted_events: List(event),
    commands: List(Command(msg)),
    owner_sends: List(OwnerSend),
    last_handled: Bool,
    last_default_prevented: Bool,
  )
}

type FlatNode(msg) {
  FlatElement(
    tag: String,
    key: Option(String),
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    events: List(EventHandler(msg)),
    children: List(FlatNode(msg)),
  )
  FlatText(content: String)
  FlatChild(component_name: String, key: String)
}

// --- Construction & Configuration ---

/// Create a `Scene` by running `comp.init(props)`.
pub fn render(
  comp: Component(props, model, msg, event),
  props: props,
) -> Scene(props, model, msg, event) {
  let initial = comp.init(props)
  Scene(
    comp: comp,
    instance_id: ffi.next_uid(),
    path: kernel.child_segment(comp.name, ""),
    props: props,
    model: initial.model,
    slots: dict.new(),
    shared_values: dict.new(),
    running_commands: [],
    emitted_events: initial.emitted_events,
    commands: list.flat_map(initial.commands, command.flatten),
    owner_sends: initial.owner_sends,
    last_handled: False,
    last_default_prevented: False,
  )
}

/// Inject or replace a typed shared-state context value readable by `view.read`
/// and `component.update_read`.
pub fn with_shared(
  scene: Scene(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  value: value,
) -> Scene(props, model, msg, event) {
  let key_id = step.shared_key_id(key)
  let next_shared =
    dict.insert(scene.shared_values, key_id, ffi.unsafe_coerce(value))
  Scene(..scene, shared_values: next_shared)
}

/// Update a shared-state value and dispatch any matching `with_read_on_change`
/// messages declared on the component.
pub fn notify_shared(
  scene: Scene(props, model, msg, event),
  key: SharedKey(value, owner_msg),
  value: value,
) -> Scene(props, model, msg, event) {
  let key_id = step.shared_key_id(key)
  let raw = ffi.unsafe_coerce(value)
  let updated =
    Scene(..scene, shared_values: dict.insert(scene.shared_values, key_id, raw))
  let triggered =
    list.filter_map(updated.comp.reads, fn(spec) {
      case spec.key_id == key_id, spec.on_change {
        True, Some(on_change) ->
          case on_change(raw) {
            Some(m) -> Ok(m)
            None -> Error(Nil)
          }
        _, _ -> Error(Nil)
      }
    })
  send_all(updated, triggered)
}

/// Provide a named slot node substituted wherever `view.slot(ctx, name)` appears.
pub fn with_slot(
  scene: Scene(props, model, msg, event),
  name: String,
  content: Node(msg),
) -> Scene(props, model, msg, event) {
  Scene(..scene, slots: dict.insert(scene.slots, name, content))
}

/// Provide multiple named slot nodes at once.
pub fn with_slots(
  scene: Scene(props, model, msg, event),
  slots: List(#(String, Node(msg))),
) -> Scene(props, model, msg, event) {
  list.fold(slots, scene, fn(acc, pair) { with_slot(acc, pair.0, pair.1) })
}

/// Mark a command `name` as currently running so `view.is_running(ctx, name)` returns `True`.
pub fn with_running(
  scene: Scene(props, model, msg, event),
  command_name: String,
) -> Scene(props, model, msg, event) {
  Scene(..scene, running_commands: [
    #(command_name, None),
    ..scene.running_commands
  ])
}

/// Mark a grouped command `(name, group)` as currently running so `view.is_running_group` returns `True`.
pub fn with_running_group(
  scene: Scene(props, model, msg, event),
  command_name: String,
  group: String,
) -> Scene(props, model, msg, event) {
  Scene(..scene, running_commands: [
    #(command_name, Some(group)),
    ..scene.running_commands
  ])
}

/// Override the canonical component instance path used by `view.id` and `view.path`.
pub fn with_path(
  scene: Scene(props, model, msg, event),
  path: String,
) -> Scene(props, model, msg, event) {
  Scene(..scene, path: path)
}

/// Jump directly to `next_model` without re-running `init`.
pub fn given(
  scene: Scene(props, model, msg, event),
  next_model: model,
) -> Scene(props, model, msg, event) {
  Scene(..scene, model: next_model)
}

/// Replace current `props` without re-running `init`.
pub fn update_props(
  scene: Scene(props, model, msg, event),
  next_props: props,
) -> Scene(props, model, msg, event) {
  Scene(..scene, props: next_props)
}

/// Clear accumulated `emitted`, `commands`, and `owner_sends`.
pub fn clear_effects(
  scene: Scene(props, model, msg, event),
) -> Scene(props, model, msg, event) {
  Scene(..scene, emitted_events: [], commands: [], owner_sends: [])
}

// --- Direct Message Dispatch ---

/// Dispatch a message directly through `comp.update`.
pub fn send(
  scene: Scene(props, model, msg, event),
  msg: msg,
) -> Scene(props, model, msg, event) {
  let ctx = make_update_ctx(scene)
  let next = scene.comp.update(ctx, scene.model, msg)
  let next_cmds = list.flat_map(next.commands, command.flatten)
  Scene(
    ..scene,
    model: next.model,
    emitted_events: list.append(scene.emitted_events, next.emitted_events),
    commands: list.append(scene.commands, next_cmds),
    owner_sends: list.append(scene.owner_sends, next.owner_sends),
  )
}

/// Dispatch a list of messages sequentially through `send`.
pub fn send_all(
  scene: Scene(props, model, msg, event),
  msgs: List(msg),
) -> Scene(props, model, msg, event) {
  list.fold(msgs, scene, send)
}

// --- View-Driven Interactions ---

/// Click the first element matching `id == id` (fires `"click"` with bubbling).
pub fn click_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_id(scene, id, "click", view.EmptyPayload)
}

/// Click the innermost element matching `text` (fires `"click"` with bubbling).
pub fn click_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_text(scene, text, "click", view.EmptyPayload)
}

/// Click the first element matching attribute `name == value`.
pub fn click_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_attr(scene, name, value, "click", view.EmptyPayload)
}

/// Click the first element matching `tag` (case-insensitive).
pub fn click_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_tag(scene, tag, "click", view.EmptyPayload)
}

/// Click the first element containing CSS class token(s) `class_name`.
pub fn click_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_class(scene, class_name, "click", view.EmptyPayload)
}

/// Dispatch an `"input"` event with `value` on the element matching `id`.
pub fn input_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
  value: String,
) -> Result(Scene(props, model, msg, event), String) {
  let payload =
    InputPayload(
      value: value,
      data: None,
      input_type: "insertText",
      is_composing: False,
    )
  fire_by_id(scene, id, "input", payload)
}

/// Fire `(event_name, payload)` on the first element matching `id == id`.
pub fn fire_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let nodes = render_flat(scene)
  case
    find_first_chain(nodes, [], fn(n) { flat_get_attr(n, "id") == Some(id) })
  {
    Some(chain) -> Ok(dispatch_chain(scene, chain, event_name, payload))
    None -> Error("No element found with id: " <> id)
  }
}

/// Fire `(event_name, payload)` on the innermost element matching `text`.
pub fn fire_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let nodes = render_flat(scene)
  case find_text_chain(nodes, text) {
    Some(chain) -> Ok(dispatch_chain(scene, chain, event_name, payload))
    None -> Error("No element found with text: " <> text)
  }
}

/// Fire `(event_name, payload)` on the first element matching attribute `name == value`.
pub fn fire_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let nodes = render_flat(scene)
  case
    find_first_chain(nodes, [], fn(n) { flat_get_attr(n, name) == Some(value) })
  {
    Some(chain) -> Ok(dispatch_chain(scene, chain, event_name, payload))
    None -> Error("No element found with " <> name <> "=" <> value)
  }
}

/// Fire `(event_name, payload)` on the first element matching `tag` (case-insensitive).
pub fn fire_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let target = string.lowercase(tag)
  let nodes = render_flat(scene)
  case
    find_first_chain(nodes, [], fn(n) {
      case n {
        FlatElement(tag: t, ..) -> string.lowercase(t) == target
        _ -> False
      }
    })
  {
    Some(chain) -> Ok(dispatch_chain(scene, chain, event_name, payload))
    None -> Error("No element found with tag: " <> tag)
  }
}

/// Fire `(event_name, payload)` on the first element containing CSS class token(s) `class_name`.
pub fn fire_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let wanted = split_ws(class_name)
  case wanted {
    [] -> Error("Empty class query")
    _ -> {
      let nodes = render_flat(scene)
      case
        find_first_chain(nodes, [], fn(n) {
          case n {
            FlatElement(class_name: cls, ..) -> {
              let actual = split_ws(cls)
              list.all(wanted, fn(tok) { list.contains(actual, tok) })
            }
            _ -> False
          }
        })
      {
        Some(chain) -> Ok(dispatch_chain(scene, chain, event_name, payload))
        None -> Error("No element found with class: " <> class_name)
      }
    }
  }
}

// --- Inspection & Queries ---

/// Return the current component `model`.
pub fn model(scene: Scene(props, model, msg, event)) -> model {
  scene.model
}

/// Return the current component `props`.
pub fn props(scene: Scene(props, model, msg, event)) -> props {
  scene.props
}

/// Return all output events emitted by this component (in FIFO order).
pub fn emitted(scene: Scene(props, model, msg, event)) -> List(event) {
  scene.emitted_events
}

/// Return all flattened commands queued by this component (in FIFO order).
pub fn commands(scene: Scene(props, model, msg, event)) -> List(Command(msg)) {
  scene.commands
}

/// Return all upward `OwnerSend` records sent by this component.
pub fn owner_sends(scene: Scene(props, model, msg, event)) -> List(OwnerSend) {
  scene.owner_sends
}

/// Return all typed messages sent upward to a specific `SharedKey` owner.
pub fn owner_sends_for(
  scene: Scene(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> List(owner_msg) {
  let target_id = step.shared_key_id(key)
  list.filter_map(scene.owner_sends, fn(item) {
    case item.key_id == target_id {
      True -> Ok(ffi.unsafe_coerce(item.message))
      False -> Error(Nil)
    }
  })
}

/// Evaluate the component's document `head` (and optional `head_reducer`).
pub fn head(scene: Scene(props, model, msg, event)) -> ResolvedHead {
  let entries = case scene.comp.head {
    None -> []
    Some(f) -> f(scene.model, scene.props)
  }
  let reducer = case scene.comp.head_reducer {
    None -> None
    Some(r) -> Some(fn(h) { r(scene.model, scene.props, h) })
  }
  head.fold_head_tree(
    head.HeadNode(
      path: scene.path,
      entries: entries,
      reducer: reducer,
      children: [],
    ),
  )
}

/// Return `True` if the most recent fired event was handled (`Some(msg)`).
pub fn last_handled(scene: Scene(props, model, msg, event)) -> Bool {
  scene.last_handled
}

/// Return `True` if the most recent fired event triggered `preventDefault`.
pub fn last_default_prevented(scene: Scene(props, model, msg, event)) -> Bool {
  scene.last_default_prevented
}

/// Render and return the raw `view.Node(msg)` produced by `comp.view`.
pub fn view_node(scene: Scene(props, model, msg, event)) -> Node(msg) {
  let ctx = make_view_ctx(scene)
  scene.comp.view(ctx, scene.model, scene.props)
}

/// Render the component's view and serialize it to an HTML string.
pub fn html(scene: Scene(props, model, msg, event)) -> String {
  render_flat(scene)
  |> list.map(flat_to_html)
  |> string.concat
}

/// Render the component's view and return its concatenated plain text content.
pub fn text(scene: Scene(props, model, msg, event)) -> String {
  render_flat(scene)
  |> list.map(flat_text)
  |> string.concat
}

/// Query the first rendered element with `id == id`.
pub fn query_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
) -> Option(SceneElement) {
  query_by_attr(scene, "id", id)
}

/// Query the first rendered element with attribute `name == value`.
pub fn query_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
) -> Option(SceneElement) {
  let nodes = render_flat(scene)
  case find_first_node(nodes, fn(n) { flat_get_attr(n, name) == Some(value) }) {
    Some(node) -> to_scene_element(node)
    None -> None
  }
}

/// Query the first rendered element with `data-testid == test_id`.
pub fn query_by_test_id(
  scene: Scene(props, model, msg, event),
  test_id: String,
) -> Option(SceneElement) {
  query_by_attr(scene, "data-testid", test_id)
}

/// Query the innermost rendered element matching `text`.
pub fn query_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
) -> Option(SceneElement) {
  let nodes = render_flat(scene)
  case find_text_chain(nodes, text) {
    Some([target, ..]) -> to_scene_element(target)
    _ -> None
  }
}

/// Query all rendered elements matching `tag` (case-insensitive) in document order.
pub fn query_all_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
) -> List(SceneElement) {
  let target = string.lowercase(tag)
  let nodes = render_flat(scene)
  collect_elements(nodes, fn(n) {
    case n {
      FlatElement(tag: t, ..) -> string.lowercase(t) == target
      _ -> False
    }
  })
}

/// Query all rendered elements containing CSS class token(s) in `class_name`.
pub fn query_all_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
) -> List(SceneElement) {
  let wanted = split_ws(class_name)
  case wanted {
    [] -> []
    _ -> {
      let nodes = render_flat(scene)
      collect_elements(nodes, fn(n) {
        case n {
          FlatElement(class_name: cls, ..) -> {
            let actual = split_ws(cls)
            list.all(wanted, fn(tok) { list.contains(actual, tok) })
          }
          _ -> False
        }
      })
    }
  }
}

/// List `#(component_name, key)` pairs for all `Child` and `Headless` component nodes
/// declared in the current view.
pub fn child_specs(
  scene: Scene(props, model, msg, event),
) -> List(#(String, String)) {
  render_flat(scene)
  |> collect_child_specs([])
  |> list.reverse
}

/// Read an attribute from a `SceneElement` (supports `"class"`).
pub fn get_attr(el: SceneElement, name: String) -> Option(String) {
  case name == "class" {
    True ->
      case el.class_name {
        "" -> None
        cls -> Some(cls)
      }
    False ->
      case list.find(el.attrs, fn(pair) { pair.0 == name }) {
        Ok(#(_, v)) -> Some(v)
        Error(_) -> None
      }
  }
}

/// Read a DOM/host property from a `SceneElement`.
pub fn get_prop(el: SceneElement, name: String) -> Option(PropValue) {
  case list.find(el.props, fn(pair) { pair.0 == name }) {
    Ok(#(_, v)) -> Some(v)
    Error(_) -> None
  }
}

/// Read the string `"value"` property of a `SceneElement`, falling back to its `"value"` attribute.
pub fn get_value(el: SceneElement) -> Option(String) {
  case get_prop(el, "value") {
    Some(StringProp(s)) -> Some(s)
    Some(IntProp(i)) -> Some(int.to_string(i))
    Some(FloatProp(f)) -> Some(float.to_string(f))
    Some(BoolProp(True)) -> Some("true")
    Some(BoolProp(False)) -> Some("false")
    _ -> get_attr(el, "value")
  }
}

/// Read the boolean `"checked"` property of a `SceneElement`, falling back to its attribute.
pub fn get_checked(el: SceneElement) -> Bool {
  case get_prop(el, "checked") {
    Some(BoolProp(b)) -> b
    _ -> option.is_some(get_attr(el, "checked"))
  }
}

// --- Internal View Materialization ---

fn make_update_ctx(
  scene: Scene(props, model, msg, event),
) -> UpdateContext(props) {
  component.make_update_context(scene.props, fn(key_id) {
    case dict.get(scene.shared_values, key_id) {
      Ok(v) -> Some(v)
      Error(_) -> None
    }
  })
}

fn make_view_ctx(scene: Scene(props, model, msg, event)) -> ViewContext(msg) {
  view.make_context(
    scene.instance_id,
    fn() { scene.path },
    fn(key_id) {
      case dict.get(scene.shared_values, key_id) {
        Ok(v) -> Some(v)
        Error(_) -> None
      }
    },
    fn(name, group) {
      list.any(scene.running_commands, fn(entry) {
        case group {
          None -> entry.0 == name
          Some(g) -> entry.0 == name && entry.1 == Some(g)
        }
      })
    },
  )
}

fn render_flat(scene: Scene(props, model, msg, event)) -> List(FlatNode(msg)) {
  let root = view_node(scene)
  flatten_node(root, scene.slots)
}

fn flatten_node(
  node: Node(msg),
  slots: Dict(String, Node(msg)),
) -> List(FlatNode(msg)) {
  case node {
    Empty -> []
    Text("") -> []
    Text(content) -> [FlatText(content)]
    Fragment(children) ->
      list.flat_map(children, fn(c) { flatten_node(c, slots) })
    Lazy(_, _, _, _, _, render_fn) -> flatten_node(render_fn(), slots)
    KeepAlive(_, _, child) -> flatten_node(child, slots)
    SlotOutlet(name) ->
      case dict.get(slots, name) {
        Ok(slot_node) -> flatten_node(slot_node, slots)
        Error(_) -> []
      }
    Child(spec) -> [
      FlatChild(component_name: spec.component_name, key: spec.key),
    ]
    Headless(spec) -> [
      FlatChild(component_name: spec.component_name, key: spec.key),
    ]
    Element(tag, key, class_name, attrs, styles, events, _mounts, children) -> {
      let flat_children =
        list.flat_map(children, fn(c) { flatten_node(c, slots) })
      [
        FlatElement(
          tag: tag,
          key: key,
          class_name: class_name,
          attrs: attrs,
          styles: styles,
          events: events,
          children: flat_children,
        ),
      ]
    }
  }
}

fn to_scene_element(node: FlatNode(msg)) -> Option(SceneElement) {
  case node {
    FlatElement(tag, key, class_name, attrs, styles, _events, _children) -> {
      let attr_pairs =
        list.filter_map(attrs, fn(a) {
          case a {
            Attribute(n, v) ->
              case renderer.is_blocked_url_attr(n) && ffi.is_blocked_url(v) {
                True -> Error(Nil)
                False -> Ok(#(n, v))
              }
            Property(_, _) | RefKey(_) -> Error(Nil)
          }
        })
      let prop_pairs =
        list.filter_map(attrs, fn(a) {
          case a {
            Property(n, v) -> Ok(#(n, v))
            Attribute(_, _) | RefKey(_) -> Error(Nil)
          }
        })
      Some(SceneElement(
        tag: tag,
        key: key,
        class_name: class_name,
        attrs: attr_pairs,
        props: prop_pairs,
        styles: styles,
        text: flat_text(node),
        html: flat_to_html(node),
      ))
    }
    FlatText(_) | FlatChild(_, _) -> None
  }
}

// --- Internal Event Dispatch & Bubbling ---

fn dispatch_chain(
  scene: Scene(props, model, msg, event),
  chain: List(FlatNode(msg)),
  event_name: String,
  payload: EventPayload,
) -> Scene(props, model, msg, event) {
  let allow_bubble = !is_non_bubbling_event(event_name)
  bubble_chain(scene, chain, event_name, payload, allow_bubble, False)
}

fn bubble_chain(
  scene: Scene(props, model, msg, event),
  chain: List(FlatNode(msg)),
  event_name: String,
  payload: EventPayload,
  allow_bubble: Bool,
  prev_prevented: Bool,
) -> Scene(props, model, msg, event) {
  case chain {
    [] ->
      Scene(
        ..scene,
        last_handled: False,
        last_default_prevented: prev_prevented,
      )
    [FlatElement(events: events, ..), ..rest] -> {
      let #(msgs, merged_pd) =
        collect_element_events(events, event_name, payload)
      let handled = msgs != []
      let node_prevented = case merged_pd {
        PreventAlways -> True
        PreventOnHandled -> handled
        NeverPrevent -> False
      }
      let next_prevented = prev_prevented || node_prevented
      case handled {
        True -> {
          let updated = send_all(scene, msgs)
          Scene(
            ..updated,
            last_handled: True,
            last_default_prevented: next_prevented,
          )
        }
        False ->
          case allow_bubble {
            True ->
              bubble_chain(
                scene,
                rest,
                event_name,
                payload,
                True,
                next_prevented,
              )
            False ->
              Scene(
                ..scene,
                last_handled: False,
                last_default_prevented: next_prevented,
              )
          }
      }
    }
    [_, ..rest] ->
      case allow_bubble {
        True ->
          bubble_chain(scene, rest, event_name, payload, True, prev_prevented)
        False ->
          Scene(
            ..scene,
            last_handled: False,
            last_default_prevented: prev_prevented,
          )
      }
  }
}

fn collect_element_events(
  events: List(EventHandler(msg)),
  event_name: String,
  payload: EventPayload,
) -> #(List(msg), PreventDefault) {
  let #(msgs_rev, pd) =
    list.fold(events, #([], NeverPrevent), fn(acc, handler) {
      let #(acc_msgs, acc_pd) = acc
      case handler {
        EventHandler(ev, opts, f) if ev == event_name -> {
          let next_pd = view.prevent_default_merge(acc_pd, opts.prevent_default)
          case f(payload) {
            Some(m) -> #([m, ..acc_msgs], next_pd)
            None -> #(acc_msgs, next_pd)
          }
        }
        StaticHandler(ev, opts, message) if ev == event_name -> {
          let next_pd = view.prevent_default_merge(acc_pd, opts.prevent_default)
          #([message, ..acc_msgs], next_pd)
        }
        EventHandler(_, _, _)
        | StaticHandler(_, _, _)
        | BoundEvent(_, _, _, _, _) -> acc
      }
    })
  #(list.reverse(msgs_rev), pd)
}

fn is_non_bubbling_event(name: String) -> Bool {
  case name {
    "focus"
    | "blur"
    | "mouseenter"
    | "mouseleave"
    | "pointerenter"
    | "pointerleave"
    | "scroll"
    | "toggle"
    | "load"
    | "error"
    | "close"
    | "cancel" -> True
    _ -> False
  }
}

// --- Internal Queries & Serialization ---

fn find_first_chain(
  nodes: List(FlatNode(msg)),
  ancestors: List(FlatNode(msg)),
  pred: fn(FlatNode(msg)) -> Bool,
) -> Option(List(FlatNode(msg))) {
  case nodes {
    [] -> None
    [node, ..rest] ->
      case node {
        FlatElement(children: children, ..) -> {
          let chain = [node, ..ancestors]
          case pred(node) {
            True -> Some(chain)
            False ->
              case find_first_chain(children, chain, pred) {
                Some(found) -> Some(found)
                None -> find_first_chain(rest, ancestors, pred)
              }
          }
        }
        FlatText(_) | FlatChild(_, _) -> find_first_chain(rest, ancestors, pred)
      }
  }
}

fn find_first_node(
  nodes: List(FlatNode(msg)),
  pred: fn(FlatNode(msg)) -> Bool,
) -> Option(FlatNode(msg)) {
  case find_first_chain(nodes, [], pred) {
    Some([target, ..]) -> Some(target)
    _ -> None
  }
}

fn find_text_chain(
  nodes: List(FlatNode(msg)),
  text: String,
) -> Option(List(FlatNode(msg))) {
  let trimmed = string.trim(text)
  let exact =
    collect_innermost_text_chains(nodes, [], fn(n) {
      string.trim(flat_text(n)) == trimmed
    })
  case exact {
    [first, ..] -> Some(first)
    [] ->
      case
        collect_innermost_text_chains(nodes, [], fn(n) {
          string.contains(flat_text(n), text)
        })
      {
        [first, ..] -> Some(first)
        [] -> None
      }
  }
}

fn collect_innermost_text_chains(
  nodes: List(FlatNode(msg)),
  ancestors: List(FlatNode(msg)),
  pred: fn(FlatNode(msg)) -> Bool,
) -> List(List(FlatNode(msg))) {
  list.flat_map(nodes, fn(node) {
    case node {
      FlatElement(children: children, ..) -> {
        let chain = [node, ..ancestors]
        let child_matches = collect_innermost_text_chains(children, chain, pred)
        case child_matches {
          [] ->
            case pred(node) {
              True -> [chain]
              False -> []
            }
          found -> found
        }
      }
      FlatText(_) | FlatChild(_, _) -> []
    }
  })
}

fn collect_elements(
  nodes: List(FlatNode(msg)),
  pred: fn(FlatNode(msg)) -> Bool,
) -> List(SceneElement) {
  collect_elements_rev(nodes, pred, [])
  |> list.reverse
}

fn collect_elements_rev(
  nodes: List(FlatNode(msg)),
  pred: fn(FlatNode(msg)) -> Bool,
  acc_rev: List(SceneElement),
) -> List(SceneElement) {
  list.fold(nodes, acc_rev, fn(acc, node) {
    case node {
      FlatElement(children: children, ..) -> {
        let next_acc = case pred(node) {
          True ->
            case to_scene_element(node) {
              Some(el) -> [el, ..acc]
              None -> acc
            }
          False -> acc
        }
        collect_elements_rev(children, pred, next_acc)
      }
      FlatText(_) | FlatChild(_, _) -> acc
    }
  })
}

fn collect_child_specs(
  nodes: List(FlatNode(msg)),
  acc_rev: List(#(String, String)),
) -> List(#(String, String)) {
  list.fold(nodes, acc_rev, fn(acc, node) {
    case node {
      FlatChild(name, key) -> [#(name, key), ..acc]
      FlatElement(children: children, ..) -> collect_child_specs(children, acc)
      FlatText(_) -> acc
    }
  })
}

fn flat_get_attr(node: FlatNode(msg), name: String) -> Option(String) {
  case node {
    FlatElement(class_name: cls, attrs: attrs, ..) ->
      case name == "class" {
        True ->
          case cls {
            "" -> None
            _ -> Some(cls)
          }
        False -> find_attr_value(attrs, name)
      }
    FlatText(_) | FlatChild(_, _) -> None
  }
}

fn find_attr_value(attrs: List(Attr), name: String) -> Option(String) {
  case attrs {
    [] -> None
    [Attribute(n, v), ..rest] ->
      case n == name {
        True ->
          case renderer.is_blocked_url_attr(n) && ffi.is_blocked_url(v) {
            True -> None
            False -> Some(v)
          }
        False -> find_attr_value(rest, name)
      }
    [_, ..rest] -> find_attr_value(rest, name)
  }
}

fn flat_text(node: FlatNode(msg)) -> String {
  case node {
    FlatText(content) -> content
    FlatChild(_, _) -> ""
    FlatElement(children: children, ..) ->
      children
      |> list.map(flat_text)
      |> string.concat
  }
}

fn flat_to_html(node: FlatNode(msg)) -> String {
  case node {
    FlatText(content) -> escape_html_text(content)
    FlatChild(_, _) -> ""
    FlatElement(
      tag: tag,
      class_name: class_name,
      attrs: attrs,
      styles: styles,
      children: children,
      ..,
    ) -> {
      let attrs_str = serialize_attrs(class_name, attrs, styles)
      case !view.is_svg_tag(tag) && view.is_void_tag(tag) {
        True -> "<" <> tag <> attrs_str <> ">"
        False -> {
          let inner =
            children
            |> list.map(flat_to_html)
            |> string.concat
          "<" <> tag <> attrs_str <> ">" <> inner <> "</" <> tag <> ">"
        }
      }
    }
  }
}

fn serialize_attrs(
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> String {
  let class_part = case class_name {
    "" -> []
    cls -> [" class=\"" <> escape_html_attr(cls) <> "\""]
  }
  let attr_parts =
    list.filter_map(attrs, fn(a) {
      case a {
        Attribute("class", _) -> Error(Nil)
        Attribute(name, value) ->
          case renderer.is_blocked_url_attr(name) && ffi.is_blocked_url(value) {
            True -> Error(Nil)
            False ->
              case value == "" && is_boolean_attr(name) {
                True -> Ok(" " <> name)
                False ->
                  Ok(" " <> name <> "=\"" <> escape_html_attr(value) <> "\"")
              }
          }
        Property(_, _) | RefKey(_) -> Error(Nil)
      }
    })
  let has_style_attr =
    list.any(attrs, fn(a) {
      case a {
        Attribute("style", _) -> True
        _ -> False
      }
    })
  let style_part = case styles, has_style_attr {
    [], _ -> []
    _, True -> []
    pairs, False -> {
      let joined =
        pairs
        |> list.map(fn(p) { p.0 <> ": " <> p.1 })
        |> string.join("; ")
      [" style=\"" <> escape_html_attr(joined) <> "\""]
    }
  }
  list.flatten([class_part, attr_parts, style_part])
  |> string.concat
}

fn split_ws(raw: String) -> List(String) {
  raw
  |> string.split(" ")
  |> list.flat_map(fn(s) { string.split(s, "\t") })
  |> list.flat_map(fn(s) { string.split(s, "\n") })
  |> list.flat_map(fn(s) { string.split(s, "\r") })
  |> list.map(string.trim)
  |> list.filter(fn(t) { t != "" })
}

fn escape_html_text(s: String) -> String {
  s
  |> string.replace(in: _, each: "&", with: "&amp;")
  |> string.replace(in: _, each: "<", with: "&lt;")
  |> string.replace(in: _, each: ">", with: "&gt;")
}

fn escape_html_attr(s: String) -> String {
  s
  |> escape_html_text
  |> string.replace(in: _, each: "\"", with: "&quot;")
}

fn is_boolean_attr(name: String) -> Bool {
  case name {
    "disabled"
    | "hidden"
    | "checked"
    | "selected"
    | "readonly"
    | "required"
    | "multiple"
    | "open"
    | "autofocus"
    | "novalidate"
    | "defer"
    | "async"
    | "controls"
    | "loop"
    | "muted"
    | "playsinline"
    | "autoplay" -> True
    _ -> False
  }
}
