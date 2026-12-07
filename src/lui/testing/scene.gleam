@target(javascript)
import gleam/dict.{type Dict}
@target(javascript)
import gleam/float
@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/command.{type Command}
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/step.{type OwnerSend, type ReadKey, type SharedKey}
@target(javascript)
import lui/testing/story.{type Story}
@target(javascript)
import lui/testing/test_host.{type ProjectedScene, type TestNode}
@target(javascript)
import lui/view.{
  type EventPayload, type Node, type PropValue, type ViewContext, BoolProp,
  DynamicProp, FloatProp, InputPayload, IntProp, ModalProp, StringProp,
}

@target(javascript)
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

@target(javascript)
/// Pure single-component view and interaction test harness.
///
/// Delegates state transitions, effects, head resolution, and shared state to
/// `lui/testing/story`, and projects `component.render_view` onto fresh
/// `lui/testing/test_host` trees so `scene`, `test_host`, and `play` share one
/// DOM, locator, bubbling, and HTML serialization engine without mounting child
/// components.
pub opaque type Scene(props, model, msg, event) {
  Scene(
    comp: Component(props, model, msg, event),
    story: Story(props, model, msg, event),
    instance_id: Int,
    path: String,
    slots: Dict(String, Node(msg)),
    running_commands: List(#(String, Option(String))),
    last_handled: Bool,
    last_default_prevented: Bool,
  )
}

// --- Construction & Configuration ---

@target(javascript)
/// Create a `Scene` by running the component's `init(props)`.
pub fn render(
  comp: Component(props, model, msg, event),
  props: props,
) -> Scene(props, model, msg, event) {
  let data = component.logic_data(component.component_logic(comp))
  Scene(
    comp: comp,
    story: story.start(comp, props),
    instance_id: ffi.next_uid(),
    path: path_ns.child_segment(data.name, ""),
    slots: dict.new(),
    running_commands: [],
    last_handled: False,
    last_default_prevented: False,
  )
}

@target(javascript)
/// Inject or replace a typed shared-state context value readable by `view.read`
/// and `component.update_read`.
pub fn with_shared(
  scene: Scene(props, model, msg, event),
  key: ReadKey(value),
  value: value,
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.with_shared(scene.story, key, value))
}

@target(javascript)
/// Update a shared-state value and dispatch any matching `with_read_on_change`
/// messages declared on the component.
pub fn notify_shared(
  scene: Scene(props, model, msg, event),
  key: ReadKey(value),
  value: value,
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.notify_shared(scene.story, key, value))
}

@target(javascript)
/// Provide a named slot node substituted wherever `view.slot(name)` appears.
pub fn with_slot(
  scene: Scene(props, model, msg, event),
  name: String,
  content: Node(msg),
) -> Scene(props, model, msg, event) {
  Scene(..scene, slots: dict.insert(scene.slots, name, content))
}

@target(javascript)
/// Provide multiple named slot nodes at once.
pub fn with_slots(
  scene: Scene(props, model, msg, event),
  slots: List(#(String, Node(msg))),
) -> Scene(props, model, msg, event) {
  list.fold(slots, scene, fn(acc, pair) { with_slot(acc, pair.0, pair.1) })
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
/// Override the canonical component instance path used by `view.id`, `view.path`, and `head`.
pub fn with_path(
  scene: Scene(props, model, msg, event),
  path: String,
) -> Scene(props, model, msg, event) {
  Scene(..scene, path: path)
}

@target(javascript)
/// Jump directly to `next_model` without re-running `init`.
pub fn given(
  scene: Scene(props, model, msg, event),
  next_model: model,
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.given(scene.story, next_model))
}

@target(javascript)
/// Replace current `props` without re-running `init`.
pub fn update_props(
  scene: Scene(props, model, msg, event),
  next_props: props,
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.update_props(scene.story, next_props))
}

@target(javascript)
/// Clear accumulated `emitted`, `commands`, and `owner_sends`.
pub fn clear_effects(
  scene: Scene(props, model, msg, event),
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.clear_effects(scene.story))
}

// --- Direct Message Dispatch ---

@target(javascript)
/// Dispatch a message directly through the component's `update`.
pub fn send(
  scene: Scene(props, model, msg, event),
  msg: msg,
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.send(scene.story, msg))
}

@target(javascript)
/// Dispatch a list of messages sequentially through `send`.
pub fn send_all(
  scene: Scene(props, model, msg, event),
  msgs: List(msg),
) -> Scene(props, model, msg, event) {
  Scene(..scene, story: story.send_all(scene.story, msgs))
}

// --- View-Driven Interactions ---

@target(javascript)
/// Click the first element matching `id == id` (fires `"click"` with bubbling).
pub fn click_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_id(scene, id, "click", view.EmptyPayload)
}

@target(javascript)
/// Click the innermost element matching `text` (fires `"click"` with bubbling).
pub fn click_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_text(scene, text, "click", view.EmptyPayload)
}

@target(javascript)
/// Click the first element matching attribute `name == value`.
pub fn click_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_attr(scene, name, value, "click", view.EmptyPayload)
}

@target(javascript)
/// Click the first element matching `tag` (case-insensitive).
pub fn click_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_tag(scene, tag, "click", view.EmptyPayload)
}

@target(javascript)
/// Click the first element containing CSS class token(s) `class_name`.
pub fn click_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
) -> Result(Scene(props, model, msg, event), String) {
  fire_by_class(scene, class_name, "click", view.EmptyPayload)
}

@target(javascript)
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

@target(javascript)
/// Fire `(event_name, payload)` on the first element matching `id == id`.
pub fn fire_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let projected = project_scene(scene)
  case test_host.query_by_id(projected.root, id) {
    Some(target) ->
      Ok(dispatch_on_target(scene, projected, target, event_name, payload))
    None -> Error("No element found with id: " <> id)
  }
}

@target(javascript)
/// Fire `(event_name, payload)` on the innermost element matching `text`.
pub fn fire_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let projected = project_scene(scene)
  case test_host.query_by_text(projected.root, text) {
    Some(target) ->
      Ok(dispatch_on_target(scene, projected, target, event_name, payload))
    None -> Error("No element found with text: " <> text)
  }
}

@target(javascript)
/// Fire `(event_name, payload)` on the first element matching attribute `name == value`.
pub fn fire_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let projected = project_scene(scene)
  case test_host.query_by_attr(projected.root, name, value) {
    Some(target) ->
      Ok(dispatch_on_target(scene, projected, target, event_name, payload))
    None -> Error("No element found with " <> name <> "=" <> value)
  }
}

@target(javascript)
/// Fire `(event_name, payload)` on the first element matching `tag` (case-insensitive).
pub fn fire_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  let projected = project_scene(scene)
  case test_host.query_all_by_tag(projected.root, tag) {
    [target, ..] ->
      Ok(dispatch_on_target(scene, projected, target, event_name, payload))
    [] -> Error("No element found with tag: " <> tag)
  }
}

@target(javascript)
/// Fire `(event_name, payload)` on the first element containing CSS class token(s) `class_name`.
pub fn fire_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Scene(props, model, msg, event), String) {
  case test_host.split_ws(class_name) {
    [] -> Error("Empty class query")
    _ -> {
      let projected = project_scene(scene)
      case test_host.query_all_by_class(projected.root, class_name) {
        [target, ..] ->
          Ok(dispatch_on_target(scene, projected, target, event_name, payload))
        [] -> Error("No element found with class: " <> class_name)
      }
    }
  }
}

// --- Inspection & Queries ---

@target(javascript)
/// Return the current component `model`.
pub fn model(scene: Scene(props, model, msg, event)) -> model {
  story.model(scene.story)
}

@target(javascript)
/// Return the current component `props`.
pub fn props(scene: Scene(props, model, msg, event)) -> props {
  story.props(scene.story)
}

@target(javascript)
/// Return all output events emitted by this component (in FIFO order).
pub fn emitted(scene: Scene(props, model, msg, event)) -> List(event) {
  story.emitted(scene.story)
}

@target(javascript)
/// Return all flattened commands queued by this component (in FIFO order).
pub fn commands(scene: Scene(props, model, msg, event)) -> List(Command(msg)) {
  story.commands(scene.story)
}

@target(javascript)
/// Return all upward `OwnerSend` records sent by this component.
pub fn owner_sends(scene: Scene(props, model, msg, event)) -> List(OwnerSend) {
  story.owner_sends(scene.story)
}

@target(javascript)
/// Return all typed messages sent upward to a specific `SharedKey` owner.
pub fn owner_sends_for(
  scene: Scene(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> List(owner_msg) {
  story.owner_sends_for(scene.story, key)
}

@target(javascript)
/// Evaluate the component's document `head` (and optional `head_reducer`).
pub fn head(scene: Scene(props, model, msg, event)) -> ResolvedHead {
  story.head_at(scene.story, scene.path)
}

@target(javascript)
/// Return `True` if the most recent fired event was handled (`Some(msg)`).
pub fn last_handled(scene: Scene(props, model, msg, event)) -> Bool {
  scene.last_handled
}

@target(javascript)
/// Return `True` if the most recent fired event triggered `preventDefault`.
pub fn last_default_prevented(scene: Scene(props, model, msg, event)) -> Bool {
  scene.last_default_prevented
}

@target(javascript)
/// Render and return the raw `view.Node(msg)` produced by the component's `view`.
pub fn view_node(scene: Scene(props, model, msg, event)) -> Node(msg) {
  let ctx = make_view_ctx(scene)
  component.render_view(
    scene.comp,
    ctx,
    story.model(scene.story),
    story.props(scene.story),
  )
}

@target(javascript)
/// Render the component's view and serialize it to an HTML string.
pub fn html(scene: Scene(props, model, msg, event)) -> String {
  test_host.to_html(project_scene(scene).root)
}

@target(javascript)
/// Render the component's view and return its concatenated plain text content.
pub fn text(scene: Scene(props, model, msg, event)) -> String {
  test_host.text_content(project_scene(scene).root)
}

@target(javascript)
/// Query the first rendered element with `id == id`.
pub fn query_by_id(
  scene: Scene(props, model, msg, event),
  id: String,
) -> Option(SceneElement) {
  query_by_attr(scene, "id", id)
}

@target(javascript)
/// Query the first rendered element with attribute `name == value`.
pub fn query_by_attr(
  scene: Scene(props, model, msg, event),
  name: String,
  value: String,
) -> Option(SceneElement) {
  test_host.query_by_attr(project_scene(scene).root, name, value)
  |> option.map(to_scene_element)
}

@target(javascript)
/// Query the first rendered element with `data-testid == test_id`.
pub fn query_by_test_id(
  scene: Scene(props, model, msg, event),
  test_id: String,
) -> Option(SceneElement) {
  query_by_attr(scene, "data-testid", test_id)
}

@target(javascript)
/// Query the innermost rendered element matching `text`.
pub fn query_by_text(
  scene: Scene(props, model, msg, event),
  text: String,
) -> Option(SceneElement) {
  test_host.query_by_text(project_scene(scene).root, text)
  |> option.map(to_scene_element)
}

@target(javascript)
/// Query all rendered elements matching `tag` (case-insensitive) in document order.
pub fn query_all_by_tag(
  scene: Scene(props, model, msg, event),
  tag: String,
) -> List(SceneElement) {
  test_host.query_all_by_tag(project_scene(scene).root, tag)
  |> list.map(to_scene_element)
}

@target(javascript)
/// Query all rendered elements containing CSS class token(s) in `class_name`.
pub fn query_all_by_class(
  scene: Scene(props, model, msg, event),
  class_name: String,
) -> List(SceneElement) {
  test_host.query_all_by_class(project_scene(scene).root, class_name)
  |> list.map(to_scene_element)
}

@target(javascript)
/// List `#(component_name, key)` pairs for all `Child` and `Headless` component nodes
/// declared in the current view.
pub fn child_specs(
  scene: Scene(props, model, msg, event),
) -> List(#(String, String)) {
  project_scene(scene).child_specs
}

@target(javascript)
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

@target(javascript)
/// Read a DOM/host property from a `SceneElement`.
pub fn get_prop(el: SceneElement, name: String) -> Option(PropValue) {
  case list.find(el.props, fn(pair) { pair.0 == name }) {
    Ok(#(_, v)) -> Some(v)
    Error(_) -> None
  }
}

@target(javascript)
/// Read the string `"value"` property of a `SceneElement`, falling back to its `"value"` attribute.
pub fn get_value(el: SceneElement) -> Option(String) {
  case get_prop(el, "value") {
    Some(StringProp(s)) -> Some(s)
    Some(IntProp(i)) -> Some(int.to_string(i))
    Some(FloatProp(f)) -> Some(float.to_string(f))
    Some(BoolProp(True)) -> Some("true")
    Some(BoolProp(False)) -> Some("false")
    Some(ModalProp) | Some(DynamicProp(_)) | None -> get_attr(el, "value")
  }
}

@target(javascript)
/// Read the boolean `"checked"` property of a `SceneElement`, falling back to its attribute.
pub fn get_checked(el: SceneElement) -> Bool {
  case get_prop(el, "checked") {
    Some(BoolProp(b)) -> b
    Some(StringProp(_))
    | Some(IntProp(_))
    | Some(FloatProp(_))
    | Some(ModalProp)
    | Some(DynamicProp(_))
    | None -> option.is_some(get_attr(el, "checked"))
  }
}

// --- Internal View Projection & Dispatch Helpers ---

@target(javascript)
fn make_view_ctx(scene: Scene(props, model, msg, event)) -> ViewContext(msg) {
  view.make_context(
    scene.instance_id,
    fn() { scene.path },
    fn(key_id) { story.read_shared_raw(scene.story, key_id) },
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

@target(javascript)
fn project_scene(
  scene: Scene(props, model, msg, event),
) -> ProjectedScene(msg) {
  test_host.project_view(view_node(scene), scene.slots)
}

@target(javascript)
fn dispatch_on_target(
  scene: Scene(props, model, msg, event),
  projected: ProjectedScene(msg),
  target: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Scene(props, model, msg, event) {
  let result = test_host.fire_event_detailed(target, event_name, payload)
  let messages = projected.take_dispatched()
  let next_story = case result.handled {
    True -> story.send_all(scene.story, messages)
    False -> scene.story
  }
  Scene(
    ..scene,
    story: next_story,
    last_handled: result.handled,
    last_default_prevented: result.default_prevented,
  )
}

@target(javascript)
fn to_scene_element(node: TestNode) -> SceneElement {
  SceneElement(
    tag: test_host.tag_name(node),
    key: test_host.node_key(node),
    class_name: test_host.get_class(node),
    attrs: test_host.get_attrs(node),
    props: test_host.get_props(node),
    styles: test_host.get_styles(node),
    text: test_host.text_content(node),
    html: test_host.to_html(node),
  )
}

@internal
pub type JsOnlyTarget
