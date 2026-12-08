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
import gleam/string
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/internal/attribute.{type Namespace, Html, Svg}
@target(javascript)
import lui/internal/ffi.{type MutMap, type Ref, type Vec}
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/internal/policy
@target(javascript)
import lui/mount
@target(javascript)
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type HydrationHost,
  type NodeType, CommentNode, ElementNode, EventDispatchResult, Host,
  HostEventRecord, HydrationHost, OtherNode, TextNode,
}
@target(javascript)
import lui/view.{
  type Attr, type EventHandler, type EventOptions, type EventPayload, type Node,
  type PropValue, Attribute, BoolProp, ChildKindNode, DynamicProp, ElementKind,
  EmptyKind, FloatProp, FragmentKind, HeadlessKind, IntProp, KeepAliveKind,
  LazyKind, ModalProp, NeverPrevent, PreventAlways, PreventOnHandled, Property,
  RefKey, SlotKind, StringProp, TextKind,
}

@target(javascript)
/// Classification of an in-memory `TestNode`.
pub type TestNodeKind {
  TestElement(tag: String, is_svg: Bool)
  TestText
  TestComment
  TestContainer
}

@target(javascript)
/// Detailed outcome of firing an event on a `TestNode`.
pub type FireResult {
  FireResult(handled: Bool, default_prevented: Bool, capture_pointer: Bool)
}

@target(javascript)
/// Mutable in-memory DOM node implementing `renderer.Host(TestNode)`.
///
/// Each node carries a unique, stable `id` assigned once at creation so tests
/// can verify DOM node reuse across keyed moves (`swap`, `reverse`, etc.).
/// Always compare nodes by `node_id(node)` rather than structural `==` since
/// parent/child links form a doubly-linked tree.
pub opaque type TestNode {
  TestNode(
    id: Int,
    kind: TestNodeKind,
    key: Option(String),
    text: Ref(String),
    class_name: Ref(String),
    attrs: MutMap(String, String),
    styles: MutMap(String, String),
    props: MutMap(String, PropValue),
    prehydrate_dirty: MutMap(String, PropValue),
    prehydrate_baseline: MutMap(String, PropValue),
    events: MutMap(
      String,
      #(EventOptions, fn(EventPayload) -> EventDispatchResult),
    ),
    event_record: Ref(Option(HostEventRecord)),
    children: Vec(TestNode),
    parent: Ref(Option(TestNode)),
  )
}

@target(javascript)
/// Internal mutable bookkeeping for a `TestTree`.
pub opaque type TestTreeState {
  TestTreeState(head: Ref(ResolvedHead), commits: Ref(Int), disposed: Ref(Bool))
}

@target(javascript)
/// In-memory document tree paired with a `renderer.Host(TestNode)`.
///
/// Pass `tree.root` (or `test_host.root(tree)`) as the mount container.
pub type TestTree {
  TestTree(root: TestNode, state: TestTreeState)
}

@target(javascript)
/// Projected immutable view snapshot backed by a fresh `TestNode` tree for
/// `lui/testing/scene`.
@internal
pub type ProjectedScene(msg) {
  ProjectedScene(
    root: TestNode,
    child_specs: List(#(String, String)),
    take_dispatched: fn() -> List(msg),
  )
}

// --- Host Construction ---

@target(javascript)
/// Create an in-memory `Host(TestNode)` and its root `TestTree` using the
/// default microtask flush scheduler.
pub fn make_test_host() -> #(Host(TestNode), TestTree) {
  make_test_host_internal(None)
}

@target(javascript)
/// Create an in-memory `Host(TestNode)` and `TestTree` with a custom flush
/// scheduler override for deterministic scheduling tests.
pub fn make_test_host_with_schedule(
  schedule: fn(fn() -> Nil) -> Nil,
) -> #(Host(TestNode), TestTree) {
  make_test_host_internal(Some(schedule))
}

@target(javascript)
/// Create an in-memory `HydrationHost(TestNode)` and `TestTree` supporting
/// namespace inspection, attribute lookup, pre-hydration dirty-control capture,
/// and stale attribute/style reconciliation on adopted elements.
pub fn make_hydration_host() -> #(HydrationHost(TestNode), TestTree) {
  let #(host, tree) = make_test_host_internal(None)
  let hydration_host =
    HydrationHost(
      host: host,
      is_svg_element: is_svg_node,
      get_attr: get_attr,
      capture_dirty_control: capture_dirty_control,
      reconcile_adopted_attrs: reconcile_adopted_attrs,
    )
  #(hydration_host, tree)
}

@target(javascript)
fn make_test_host_internal(
  schedule: Option(fn(fn() -> Nil) -> Nil),
) -> #(Host(TestNode), TestTree) {
  let root_container = new_node(TestContainer, None, "")
  let head_ref = ffi.new_ref(head.empty_resolved())
  let commits_ref = ffi.new_ref(0)
  let disposed_ref = ffi.new_ref(False)

  let tree =
    TestTree(
      root: root_container,
      state: TestTreeState(
        head: head_ref,
        commits: commits_ref,
        disposed: disposed_ref,
      ),
    )

  let host =
    Host(
      create_element: fn(tag) { new_node(TestElement(tag, False), None, "") },
      create_svg_element: fn(tag) { new_node(TestElement(tag, True), None, "") },
      create_text: fn(content) { new_node(TestText, None, content) },
      create_comment: fn(content) { new_node(TestComment, None, content) },
      create_container: fn() { new_node(TestContainer, None, "") },
      set_text: fn(node, content) { ffi.set_ref(node.text, content) },
      set_class: fn(node, cls) { ffi.set_ref(node.class_name, cls) },
      set_attr: set_node_attr,
      remove_attr: remove_node_attr,
      set_style: set_node_style,
      remove_style: remove_node_style,
      set_prop: set_node_prop,
      remove_prop: remove_node_prop,
      set_event: fn(node, event_name, opts, handler) {
        ffi.map_set(node.events, event_name, #(opts, handler))
      },
      remove_event: fn(node, event_name) {
        let _ = ffi.map_delete(node.events, event_name)
        Nil
      },
      clear_events: fn(node) {
        ffi.map_clear(node.events)
        ffi.set_ref(node.event_record, None)
      },
      set_event_record: Some(fn(node: TestNode, rec, _is_first) {
        ffi.set_ref(node.event_record, rec)
      }),
      insert_before: insert_node_before,
      append_child: fn(parent, child) {
        insert_node_before(parent, child, None)
      },
      remove_node: remove_child_node,
      clear_children: clear_node_children,
      first_child: fn(node) { ffi.vec_get_opt(node.children, 0) },
      next_sibling: get_next_sibling,
      parent_node: fn(node) { ffi.get_ref(node.parent) },
      node_type: get_node_type,
      tag_name: tag_name,
      apply_head: fn(resolved) { ffi.set_ref(head_ref, resolved) },
      commit: fn() { ffi.set_ref(commits_ref, ffi.get_ref(commits_ref) + 1) },
      runs_mounts: True,
      tracks_controlled: True,
      made: None,
      schedule: schedule,
      dispose_host: fn() { ffi.set_ref(disposed_ref, True) },
    )

  #(host, tree)
}

@target(javascript)
fn new_node(
  kind: TestNodeKind,
  key: Option(String),
  initial_text: String,
) -> TestNode {
  ffi.register_test_node(TestNode(
    id: ffi.next_uid(),
    kind: kind,
    key: key,
    text: ffi.new_ref(initial_text),
    class_name: ffi.new_ref(""),
    attrs: ffi.map_new(),
    styles: ffi.map_new(),
    props: ffi.map_new(),
    prehydrate_dirty: ffi.map_new(),
    prehydrate_baseline: ffi.map_new(),
    events: ffi.map_new(),
    event_record: ffi.new_ref(None),
    children: ffi.vec_new(),
    parent: ffi.new_ref(None),
  ))
}

// --- Tree Inspection ---

@target(javascript)
/// Return the root container node of a `TestTree`.
pub fn root(tree: TestTree) -> TestNode {
  tree.root
}

@target(javascript)
/// Return the latest `ResolvedHead` applied to this `TestTree`.
pub fn get_head(tree: TestTree) -> ResolvedHead {
  ffi.get_ref(tree.state.head)
}

@target(javascript)
/// Return the number of host commit cycles performed on this `TestTree`.
pub fn commits(tree: TestTree) -> Int {
  ffi.get_ref(tree.state.commits)
}

@target(javascript)
/// Return `True` once `dispose_host` has been invoked on this `TestTree`.
pub fn is_disposed(tree: TestTree) -> Bool {
  ffi.get_ref(tree.state.disposed)
}

@target(javascript)
/// Serialize the entire `TestTree` root to an HTML string.
pub fn tree_html(tree: TestTree) -> String {
  to_html(tree.root)
}

@target(javascript)
/// Return the concatenated text content of the entire `TestTree`.
pub fn tree_text(tree: TestTree) -> String {
  text_content(tree.root)
}

// --- Node Identity, Conversion & Properties ---

@target(javascript)
/// Return the unique, stable identity ID of a `TestNode` (preserved across moves).
pub fn node_id(node: TestNode) -> Int {
  node.id
}

@target(javascript)
/// Return the `TestNodeKind` of a `TestNode`.
pub fn node_kind(node: TestNode) -> TestNodeKind {
  node.kind
}

@target(javascript)
/// Return the optional VDOM key captured when projecting a `view.Node`.
@internal
pub fn node_key(node: TestNode) -> Option(String) {
  node.key
}

@target(javascript)
/// Return the element tag name, or `""` for non-element nodes.
pub fn tag_name(node: TestNode) -> String {
  case node.kind {
    TestElement(tag, _) -> tag
    TestText | TestComment | TestContainer -> ""
  }
}

@target(javascript)
/// Read an attribute value from a `TestNode` (also supports `"class"`).
pub fn get_attr(node: TestNode, name: String) -> Option(String) {
  case name == "class" {
    True ->
      case ffi.get_ref(node.class_name) {
        "" -> None
        cls -> Some(cls)
      }
    False -> ffi.map_get(node.attrs, name)
  }
}

@target(javascript)
/// Return all attributes currently set on a `TestNode` (excluding `class`).
pub fn get_attrs(node: TestNode) -> List(#(String, String)) {
  ffi.map_entries(node.attrs)
}

@target(javascript)
/// Read the CSS class string of a `TestNode` (`""` if none).
pub fn get_class(node: TestNode) -> String {
  ffi.get_ref(node.class_name)
}

@target(javascript)
/// Return `True` if `node` has all whitespace-separated CSS class tokens in `class_name`.
pub fn has_class(node: TestNode, class_name: String) -> Bool {
  let wanted = split_ws(class_name)
  case wanted {
    [] -> False
    _ -> {
      let actual = split_ws(ffi.get_ref(node.class_name))
      list.all(wanted, fn(token) { list.contains(actual, token) })
    }
  }
}

@target(javascript)
/// Read an inline CSS style property from a `TestNode`.
pub fn get_style(node: TestNode, name: String) -> Option(String) {
  ffi.map_get(node.styles, name)
}

@target(javascript)
/// Return all inline CSS style properties currently set on a `TestNode`.
pub fn get_styles(node: TestNode) -> List(#(String, String)) {
  ffi.map_entries(node.styles)
}

@target(javascript)
/// Read a DOM/host property value (`value`, `checked`, `selected`, `open`, etc.).
pub fn get_prop(node: TestNode, name: String) -> Option(PropValue) {
  ffi.map_get(node.props, name)
}

@target(javascript)
/// Return all DOM/host property entries currently set on a `TestNode`.
pub fn get_props(node: TestNode) -> List(#(String, PropValue)) {
  ffi.map_entries(node.props)
}

@target(javascript)
/// Read the string `"value"` property of a form control, falling back to its `"value"` attribute.
pub fn get_value(node: TestNode) -> Option(String) {
  case ffi.map_get(node.props, "value") {
    Some(StringProp(s)) -> Some(s)
    Some(IntProp(i)) -> Some(int.to_string(i))
    Some(FloatProp(f)) -> Some(float.to_string(f))
    Some(BoolProp(True)) -> Some("true")
    Some(BoolProp(False)) -> Some("false")
    Some(ModalProp) | Some(DynamicProp(_)) | None -> get_attr(node, "value")
  }
}

@target(javascript)
/// Read the boolean `"checked"` property of a checkbox/radio control, falling back to its attribute.
pub fn get_checked(node: TestNode) -> Bool {
  case ffi.map_get(node.props, "checked") {
    Some(BoolProp(b)) -> b
    Some(StringProp(_))
    | Some(IntProp(_))
    | Some(FloatProp(_))
    | Some(ModalProp)
    | Some(DynamicProp(_))
    | None -> option.is_some(get_attr(node, "checked"))
  }
}

@target(javascript)
/// Return the direct child list of a `TestNode` in document order.
pub fn get_children(node: TestNode) -> List(TestNode) {
  ffi.vec_to_list(node.children)
}

@target(javascript)
/// Return the current parent of a `TestNode`, if attached.
pub fn get_parent(node: TestNode) -> Option(TestNode) {
  ffi.get_ref(node.parent)
}

@target(javascript)
/// Convert an opaque `mount.HostNode` received inside a `Mount` callback to a `TestNode`.
pub fn to_test_node(node: mount.HostNode) -> Result(TestNode, String) {
  case ffi.is_test_node(node) {
    True -> Ok(ffi.unsafe_coerce(node))
    False -> Error("HostNode is not a TestNode")
  }
}

@target(javascript)
/// Convert a `TestNode` into an opaque `mount.HostNode`.
pub fn to_host_node(node: TestNode) -> mount.HostNode {
  ffi.unsafe_coerce(node)
}

// --- HTML & Text Serialization ---

@target(javascript)
/// Serialize a `TestNode` (and its subtree) into an HTML string.
pub fn to_html(node: TestNode) -> String {
  case node.kind {
    TestText -> policy.escape_text(ffi.get_ref(node.text))
    TestComment -> "<!--" <> ffi.get_ref(node.text) <> "-->"
    TestContainer ->
      node.children
      |> ffi.vec_to_list
      |> list.map(to_html)
      |> string.concat
    TestElement(tag, is_svg) -> {
      let attrs_str = serialize_element_attrs(node, is_svg)
      case !is_svg && view.is_void_tag(tag) {
        True -> "<" <> tag <> attrs_str <> ">"
        False -> {
          let inner =
            node.children
            |> ffi.vec_to_list
            |> list.map(to_html)
            |> string.concat
          "<" <> tag <> attrs_str <> ">" <> inner <> "</" <> tag <> ">"
        }
      }
    }
  }
}

@target(javascript)
fn serialize_element_attrs(node: TestNode, is_svg: Bool) -> String {
  let class_part = case ffi.get_ref(node.class_name) {
    "" -> []
    cls -> [" class=\"" <> policy.escape_attr(cls) <> "\""]
  }
  let attr_entries = ffi.map_entries(node.attrs)
  let attr_parts =
    list.map(attr_entries, fn(pair) {
      let #(name, value) = pair
      case !is_svg && value == "" && policy.is_html_boolean_attr(name) {
        True -> " " <> name
        False -> " " <> name <> "=\"" <> policy.escape_attr(value) <> "\""
      }
    })
  let style_entries = ffi.map_entries(node.styles)
  let has_style_attr = ffi.map_has(node.attrs, "style")
  let style_part = case style_entries, has_style_attr {
    [], _ -> []
    _, True -> []
    entries, False -> {
      let joined =
        entries
        |> list.map(fn(pair) { pair.0 <> ": " <> pair.1 })
        |> string.join("; ")
      [" style=\"" <> policy.escape_attr(joined) <> "\""]
    }
  }
  list.flatten([class_part, attr_parts, style_part])
  |> string.concat
}

@target(javascript)
/// Return the concatenated plain text content of `node` and its descendants
/// (comments are ignored, matching DOM `textContent`).
pub fn text_content(node: TestNode) -> String {
  case node.kind {
    TestText -> ffi.get_ref(node.text)
    TestComment -> ""
    TestContainer | TestElement(_, _) ->
      node.children
      |> ffi.vec_to_list
      |> list.map(text_content)
      |> string.concat
  }
}

// --- Tree Queries ---

@target(javascript)
/// Find all element nodes in pre-order matching `predicate`.
pub fn query_all(
  root: TestNode,
  predicate: fn(TestNode) -> Bool,
) -> List(TestNode) {
  collect_matching(root, predicate, [])
  |> list.reverse
}

@target(javascript)
fn collect_matching(
  node: TestNode,
  predicate: fn(TestNode) -> Bool,
  acc_rev: List(TestNode),
) -> List(TestNode) {
  let next_acc = case node.kind {
    TestElement(_, _) ->
      case predicate(node) {
        True -> [node, ..acc_rev]
        False -> acc_rev
      }
    TestContainer | TestText | TestComment -> acc_rev
  }
  case node.kind {
    TestElement(_, _) | TestContainer ->
      node.children
      |> ffi.vec_to_list
      |> list.fold(next_acc, fn(acc, child) {
        collect_matching(child, predicate, acc)
      })
    TestText | TestComment -> next_acc
  }
}

@target(javascript)
/// Find all element nodes matching `tag` (case-insensitive) in document order.
pub fn query_all_by_tag(root: TestNode, tag: String) -> List(TestNode) {
  let target = string.lowercase(tag)
  query_all(root, fn(node) {
    case node.kind {
      TestElement(t, _) -> string.lowercase(t) == target
      TestText | TestComment | TestContainer -> False
    }
  })
}

@target(javascript)
/// Find all element nodes containing CSS class token(s) in `class_name` in document order.
pub fn query_all_by_class(
  root: TestNode,
  class_name: String,
) -> List(TestNode) {
  let wanted = split_ws(class_name)
  case wanted {
    [] -> []
    _ ->
      query_all(root, fn(node) {
        let actual = split_ws(ffi.get_ref(node.class_name))
        list.all(wanted, fn(token) { list.contains(actual, token) })
      })
  }
}

@target(javascript)
/// Find the first element node with `id == id` in document order.
pub fn query_by_id(root: TestNode, id: String) -> Option(TestNode) {
  query_by_attr(root, "id", id)
}

@target(javascript)
/// Find the first element node with attribute `name == value` in document order.
pub fn query_by_attr(
  root: TestNode,
  name: String,
  value: String,
) -> Option(TestNode) {
  find_first(root, fn(node) { get_attr(node, name) == Some(value) })
}

@target(javascript)
/// Find all element nodes with attribute `name == value` in document order.
pub fn query_all_by_attr(
  root: TestNode,
  name: String,
  value: String,
) -> List(TestNode) {
  query_all(root, fn(node) { get_attr(node, name) == Some(value) })
}

@target(javascript)
/// Find the first element node with `data-testid == test_id`.
pub fn query_by_test_id(root: TestNode, test_id: String) -> Option(TestNode) {
  query_by_attr(root, "data-testid", test_id)
}

@target(javascript)
/// Find the innermost element node matching `text` (prefers exact trimmed match
/// before falling back to innermost substring match).
pub fn query_by_text(root: TestNode, text: String) -> Option(TestNode) {
  case query_all_by_text(root, text) {
    [first, ..] -> Some(first)
    [] -> None
  }
}

@target(javascript)
/// Find all innermost element nodes matching `text` (exact trimmed matches first;
/// if none, innermost substring matches).
pub fn query_all_by_text(root: TestNode, text: String) -> List(TestNode) {
  let target_trimmed = string.trim(text)
  let exact =
    collect_innermost_text(root, fn(node) {
      string.trim(text_content(node)) == target_trimmed
    })
  case exact {
    [] ->
      collect_innermost_text(root, fn(node) {
        string.contains(text_content(node), text)
      })
    found -> found
  }
}

@target(javascript)
fn collect_innermost_text(
  node: TestNode,
  matches: fn(TestNode) -> Bool,
) -> List(TestNode) {
  case node.kind {
    TestText | TestComment -> []
    TestContainer ->
      node.children
      |> ffi.vec_to_list
      |> list.flat_map(fn(child) { collect_innermost_text(child, matches) })
    TestElement(_, _) -> {
      let child_matches =
        node.children
        |> ffi.vec_to_list
        |> list.flat_map(fn(child) { collect_innermost_text(child, matches) })
      case child_matches {
        [] ->
          case matches(node) {
            True -> [node]
            False -> []
          }
        found -> found
      }
    }
  }
}

@target(javascript)
fn find_first(
  node: TestNode,
  predicate: fn(TestNode) -> Bool,
) -> Option(TestNode) {
  case node.kind {
    TestElement(_, _) ->
      case predicate(node) {
        True -> Some(node)
        False -> find_in_children(node.children, 0, predicate)
      }
    TestContainer -> find_in_children(node.children, 0, predicate)
    TestText | TestComment -> None
  }
}

@target(javascript)
fn find_in_children(
  children: Vec(TestNode),
  index: Int,
  predicate: fn(TestNode) -> Bool,
) -> Option(TestNode) {
  case ffi.vec_get_opt(children, index) {
    None -> None
    Some(child) ->
      case find_first(child, predicate) {
        Some(found) -> Some(found)
        None -> find_in_children(children, index + 1, predicate)
      }
  }
}

// --- Event Firing & Bubbling ---

@target(javascript)
/// Fire an event on `node`, bubbling up its parent chain for bubbling events
/// until a listener handles it (`handled == True`). Returns `True` if handled.
pub fn fire_event(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Bool {
  fire_event_detailed(node, event_name, payload).handled
}

@target(javascript)
/// Fire an event on `node` with bubbling up the parent chain, returning full
/// `FireResult(handled, default_prevented, capture_pointer)` details.
pub fn fire_event_detailed(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> FireResult {
  case event_name == "input" || event_name == "change" {
    True -> {
      ffi.map_clear(node.prehydrate_dirty)
      ffi.map_clear(node.prehydrate_baseline)
    }
    False -> Nil
  }
  let allow_bubble = !policy.is_direct_event(event_name)
  bubble_event(node, event_name, payload, allow_bubble, False, False)
}

@target(javascript)
fn bubble_event(
  current: TestNode,
  event_name: String,
  payload: EventPayload,
  allow_bubble: Bool,
  prev_prevented: Bool,
  prev_capture: Bool,
) -> FireResult {
  case dispatch_on_node(current, event_name, payload) {
    Some(res) -> {
      let node_prevented = case res.prevent_default {
        PreventAlways -> True
        PreventOnHandled -> res.handled
        NeverPrevent -> False
      }
      let next_prevented = prev_prevented || node_prevented
      let next_capture = prev_capture || { res.handled && res.capture_pointer }
      case res.handled {
        True ->
          FireResult(
            handled: True,
            default_prevented: next_prevented,
            capture_pointer: next_capture,
          )
        False ->
          bubble_to_parent(
            current,
            event_name,
            payload,
            allow_bubble,
            next_prevented,
            next_capture,
          )
      }
    }
    None ->
      bubble_to_parent(
        current,
        event_name,
        payload,
        allow_bubble,
        prev_prevented,
        prev_capture,
      )
  }
}

@target(javascript)
fn bubble_to_parent(
  current: TestNode,
  event_name: String,
  payload: EventPayload,
  allow_bubble: Bool,
  prev_prevented: Bool,
  prev_capture: Bool,
) -> FireResult {
  case allow_bubble {
    False ->
      FireResult(
        handled: False,
        default_prevented: prev_prevented,
        capture_pointer: prev_capture,
      )
    True ->
      case ffi.get_ref(current.parent) {
        None ->
          FireResult(
            handled: False,
            default_prevented: prev_prevented,
            capture_pointer: prev_capture,
          )
        Some(parent) ->
          bubble_event(
            parent,
            event_name,
            payload,
            True,
            prev_prevented,
            prev_capture,
          )
      }
  }
}

@target(javascript)
fn dispatch_on_node(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Option(EventDispatchResult) {
  case ffi.get_ref(node.event_record) {
    Some(record) ->
      case list.contains(record.event_names, event_name) {
        True -> Some(record.dispatch(event_name, payload))
        False -> dispatch_direct_event(node, event_name, payload)
      }
    None -> dispatch_direct_event(node, event_name, payload)
  }
}

@target(javascript)
fn dispatch_direct_event(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Option(EventDispatchResult) {
  case ffi.map_get(node.events, event_name) {
    Some(#(_opts, handler)) -> Some(handler(payload))
    None -> None
  }
}

// --- View Projection for lui/testing/scene ---

@target(javascript)
/// Project a pure `view.Node(msg)` onto a fresh `TestNode` tree using the
/// unified namespace, attribute policy, locator, bubbling, and HTML serializer
/// engine. Child and headless boundaries are recorded as `#(name, key)` pairs
/// without mounting them.
@internal
pub fn project_view(
  node: Node(msg),
  slots: Dict(String, Node(msg)),
) -> ProjectedScene(msg) {
  let root_container = new_node(TestContainer, None, "")
  let child_specs = ffi.vec_new()
  let dispatched = ffi.new_ref([])
  project_into(root_container, Html, node, slots, child_specs, dispatched)
  ProjectedScene(
    root: root_container,
    child_specs: ffi.vec_to_list(child_specs),
    take_dispatched: fn() {
      let messages = ffi.get_ref(dispatched)
      ffi.set_ref(dispatched, [])
      messages
    },
  )
}

@target(javascript)
fn project_into(
  parent: TestNode,
  parent_ns: Namespace,
  node: Node(msg),
  slots: Dict(String, Node(msg)),
  child_specs: Vec(#(String, String)),
  dispatched: Ref(List(msg)),
) -> Nil {
  case view.node_kind(node) {
    EmptyKind -> Nil
    TextKind ->
      case view.text_content(node) {
        "" -> Nil
        content ->
          insert_single_before(parent, new_node(TestText, None, content), None)
      }
    FragmentKind ->
      list.each(view.fragment_nodes(node), fn(child) {
        project_into(parent, parent_ns, child, slots, child_specs, dispatched)
      })
    LazyKind -> {
      let render_fn = view.lazy_render(node)
      project_into(
        parent,
        parent_ns,
        render_fn(),
        slots,
        child_specs,
        dispatched,
      )
    }
    KeepAliveKind ->
      project_into(
        parent,
        parent_ns,
        view.kept_child(node),
        slots,
        child_specs,
        dispatched,
      )
    ChildKindNode ->
      view.with_child_spec0(
        node,
        fn(spec) {
          ffi.vec_push(child_specs, #(
            view.child_name(spec),
            view.child_key(spec),
          ))
        },
        Nil,
      )
    HeadlessKind ->
      view.with_headless_spec0(
        node,
        fn(spec) {
          ffi.vec_push(child_specs, #(
            view.headless_name(spec),
            view.headless_key(spec),
          ))
        },
        Nil,
      )
    ElementKind ->
      view.with_element0(
        node,
        fn(tag, key, initial_class, attrs, styles, events, _mounts, children) {
          let el_ns = path_ns.resolve_element_namespace(parent_ns, tag)
          let is_svg = case el_ns {
            Svg -> True
            Html -> False
          }
          let element =
            new_node(
              TestElement(tag, is_svg),
              view.element_key_to_option(key),
              "",
            )
          ffi.set_ref(element.class_name, initial_class)
          list.each(attrs, fn(attr) {
            case attr {
              Attribute("class", value) ->
                case initial_class == "" {
                  True -> ffi.set_ref(element.class_name, value)
                  False -> Nil
                }
              Attribute(name, value) -> set_node_attr(element, name, value)
              Property(name, value) -> set_node_prop(element, name, value)
              RefKey(_) -> Nil
            }
          })
          list.each(styles, fn(pair) { set_node_style(element, pair.0, pair.1) })
          attach_scene_events(element, events, dispatched)
          insert_single_before(parent, element, None)
          let child_ns = path_ns.child_namespace_for(el_ns, tag)
          list.each(children, fn(child) {
            project_into(
              element,
              child_ns,
              child,
              slots,
              child_specs,
              dispatched,
            )
          })
        },
        Nil,
      )
    SlotKind ->
      case dict.get(slots, view.slot_name(node)) {
        Ok(slot_node) ->
          project_into(
            parent,
            parent_ns,
            slot_node,
            slots,
            child_specs,
            dispatched,
          )
        Error(_) -> Nil
      }
  }
}

@target(javascript)
fn attach_scene_events(
  element: TestNode,
  handlers: List(EventHandler(msg)),
  dispatched: Ref(List(msg)),
) -> Nil {
  case handlers {
    [] -> Nil
    _ -> {
      let names = list.map(handlers, view.event_name)
      let record =
        HostEventRecord(
          event_names: names,
          dispatch: fn(event_name, payload) {
            let #(msgs_rev, prevent_default, capture_pointer) =
              list.fold(handlers, #([], NeverPrevent, False), fn(acc, handler) {
                let #(acc_msgs, acc_pd, acc_cp) = acc
                case view.event_name(handler) == event_name {
                  False -> acc
                  True -> {
                    let options = view.event_options(handler)
                    let next_pd =
                      view.prevent_default_merge(
                        acc_pd,
                        options.prevent_default,
                      )
                    let next_cp = acc_cp || options.capture_pointer
                    case view.scene_message(handler, payload) {
                      Some(message) -> #(
                        [message, ..acc_msgs],
                        next_pd,
                        next_cp,
                      )
                      None -> #(acc_msgs, next_pd, next_cp)
                    }
                  }
                }
              })
            let messages = list.reverse(msgs_rev)
            let handled = messages != []
            case handled {
              True -> ffi.set_ref(dispatched, messages)
              False -> Nil
            }
            EventDispatchResult(
              handled: handled,
              prevent_default: prevent_default,
              capture_pointer: capture_pointer,
            )
          },
          options_for: fn(event_name) {
            case
              list.find(handlers, fn(handler) {
                view.event_name(handler) == event_name
              })
            {
              Ok(handler) -> Some(view.event_options(handler))
              Error(_) -> None
            }
          },
        )
      ffi.set_ref(element.event_record, Some(record))
    }
  }
}

// --- Hydration Hooks for TestNode ---

@target(javascript)
fn is_svg_node(node: TestNode) -> Bool {
  case node.kind {
    TestElement(_, True) -> True
    TestElement(_, False) | TestText | TestComment | TestContainer -> False
  }
}

@target(javascript)
fn node_namespace(node: TestNode) -> Namespace {
  case node.kind {
    TestElement(_, True) -> Svg
    TestElement(_, False) | TestText | TestComment | TestContainer -> Html
  }
}

@target(javascript)
fn capture_dirty_control(node: TestNode, tag: String) -> Nil {
  case node.kind {
    TestElement(_, False) ->
      case ffi.ascii_lower(tag) {
        "input" -> capture_dirty_input(node)
        "textarea" -> capture_dirty_textarea(node)
        "option" -> capture_dirty_option(node)
        "select" -> capture_dirty_select(node)
        _ -> Nil
      }
    TestElement(_, True) | TestText | TestComment | TestContainer -> Nil
  }
}

@target(javascript)
fn capture_dirty_input(node: TestNode) -> Nil {
  let input_type =
    case ffi.map_get(node.props, "type") {
      Some(StringProp(t)) -> t
      _ -> option.unwrap(get_attr(node, "type"), "text")
    }
    |> ffi.ascii_lower
  case input_type == "checkbox" || input_type == "radio" {
    True -> {
      let default_checked = option.is_some(get_attr(node, "checked"))
      let live_checked = get_checked(node)
      case live_checked != default_checked {
        True ->
          ffi.map_set(node.prehydrate_dirty, "checked", BoolProp(live_checked))
        False -> Nil
      }
    }
    False -> {
      let default_value = option.unwrap(get_attr(node, "value"), "")
      let live_value = option.unwrap(get_value(node), "")
      case live_value != default_value {
        True ->
          ffi.map_set(node.prehydrate_dirty, "value", StringProp(live_value))
        False -> Nil
      }
    }
  }
}

@target(javascript)
fn capture_dirty_textarea(node: TestNode) -> Nil {
  let default_value = text_content(node)
  let live_value = option.unwrap(get_value(node), default_value)
  case live_value != default_value {
    True -> ffi.map_set(node.prehydrate_dirty, "value", StringProp(live_value))
    False -> Nil
  }
}

@target(javascript)
fn capture_dirty_option(node: TestNode) -> Nil {
  let effective_default = case find_owning_select(node) {
    Some(select_node) -> {
      let #(options, _, default_indices, _) =
        compute_select_effective_defaults(select_node)
      option_index_of(options, node.id, 0)
      |> option.map(fn(index) { list.contains(default_indices, index) })
      |> option.unwrap(option.is_some(get_attr(node, "selected")))
    }
    None -> option.is_some(get_attr(node, "selected"))
  }
  let live_selected = option_live_selected(node, effective_default)
  case live_selected != effective_default {
    True ->
      ffi.map_set(node.prehydrate_dirty, "selected", BoolProp(live_selected))
    False -> Nil
  }
}

@target(javascript)
fn capture_dirty_select(node: TestNode) -> Nil {
  let #(options, is_multiple, default_indices, default_value) =
    compute_select_effective_defaults(node)
  let any_option_dirty =
    list.index_fold(options, False, fn(dirty_acc, opt, index) {
      let effective_default = list.contains(default_indices, index)
      let live_selected = option_live_selected(opt, effective_default)
      case live_selected != effective_default {
        True -> {
          ffi.map_set(opt.prehydrate_dirty, "selected", BoolProp(live_selected))
          True
        }
        False -> dirty_acc
      }
    })
  let live_value = select_live_value(node, options, default_value)
  let select_dirty =
    any_option_dirty
    || { !is_multiple && options != [] && live_value != default_value }
  case select_dirty {
    True -> ffi.map_set(node.prehydrate_dirty, "value", StringProp(live_value))
    False -> Nil
  }
}

@target(javascript)
fn find_owning_select(node: TestNode) -> Option(TestNode) {
  case ffi.get_ref(node.parent) {
    None -> None
    Some(parent) ->
      case parent.kind {
        TestElement(tag, False) ->
          case ffi.ascii_lower(tag) {
            "select" -> Some(parent)
            "optgroup" -> find_owning_select(parent)
            _ -> None
          }
        TestElement(_, True) | TestText | TestComment | TestContainer -> None
      }
  }
}

@target(javascript)
fn collect_select_options(node: TestNode) -> List(TestNode) {
  node.children
  |> ffi.vec_to_list
  |> list.flat_map(fn(child) {
    case child.kind {
      TestElement(tag, False) ->
        case ffi.ascii_lower(tag) {
          "option" -> [child]
          "optgroup" -> collect_select_options(child)
          _ -> []
        }
      TestElement(_, True) | TestText | TestComment | TestContainer -> []
    }
  })
}

@target(javascript)
fn compute_select_effective_defaults(
  select_node: TestNode,
) -> #(List(TestNode), Bool, List(Int), String) {
  let options = collect_select_options(select_node)
  let is_multiple = option.is_some(get_attr(select_node, "multiple"))
  let size_gt_one = case get_attr(select_node, "size") {
    Some(raw_size) ->
      case int.parse(string.trim(raw_size)) {
        Ok(n) -> n > 1
        Error(_) -> False
      }
    None -> False
  }
  let explicit_indices =
    list.index_fold(options, [], fn(acc, opt, index) {
      case option.is_some(get_attr(opt, "selected")) {
        True -> [index, ..acc]
        False -> acc
      }
    })
    |> list.reverse
  let default_indices = case is_multiple {
    True -> explicit_indices
    False ->
      case list.last(explicit_indices) {
        Ok(last_idx) -> [last_idx]
        Error(_) ->
          case size_gt_one {
            True -> []
            False ->
              case first_enabled_option_index(options, 0) {
                Some(idx) -> [idx]
                None -> []
              }
          }
      }
  }
  let default_value = case default_indices {
    [first_idx, ..] ->
      case list_nth(options, first_idx) {
        Some(opt) -> option_value_text(opt)
        None -> ""
      }
    [] -> ""
  }
  #(options, is_multiple, default_indices, default_value)
}

@target(javascript)
fn first_enabled_option_index(
  options: List(TestNode),
  index: Int,
) -> Option(Int) {
  case options {
    [] -> None
    [opt, ..rest] ->
      case is_option_disabled(opt) {
        True -> first_enabled_option_index(rest, index + 1)
        False -> Some(index)
      }
  }
}

@target(javascript)
fn is_option_disabled(opt: TestNode) -> Bool {
  case option.is_some(get_attr(opt, "disabled")) {
    True -> True
    False ->
      case ffi.get_ref(opt.parent) {
        Some(parent) ->
          case parent.kind {
            TestElement(tag, False) ->
              ffi.ascii_lower(tag) == "optgroup"
              && option.is_some(get_attr(parent, "disabled"))
            TestElement(_, True) | TestText | TestComment | TestContainer ->
              False
          }
        None -> False
      }
  }
}

@target(javascript)
fn option_live_selected(opt: TestNode, fallback_default: Bool) -> Bool {
  case ffi.map_get(opt.props, "selected") {
    Some(BoolProp(b)) -> b
    _ -> fallback_default
  }
}

@target(javascript)
fn option_value_text(opt: TestNode) -> String {
  case get_attr(opt, "value") {
    Some(v) -> v
    None -> text_content(opt)
  }
}

@target(javascript)
fn select_live_value(
  select_node: TestNode,
  options: List(TestNode),
  fallback_default: String,
) -> String {
  case get_value(select_node) {
    Some(v) -> v
    None ->
      case
        list.find(options, fn(opt) {
          case ffi.map_get(opt.props, "selected") {
            Some(BoolProp(True)) -> True
            _ -> False
          }
        })
      {
        Ok(selected_opt) -> option_value_text(selected_opt)
        Error(_) -> fallback_default
      }
  }
}

@target(javascript)
fn option_index_of(
  options: List(TestNode),
  target_id: Int,
  index: Int,
) -> Option(Int) {
  case options {
    [] -> None
    [opt, ..rest] ->
      case opt.id == target_id {
        True -> Some(index)
        False -> option_index_of(rest, target_id, index + 1)
      }
  }
}

@target(javascript)
fn list_nth(items: List(a), index: Int) -> Option(a) {
  case items, index {
    [], _ -> None
    [head, ..], 0 -> Some(head)
    [_, ..tail], n if n > 0 -> list_nth(tail, n - 1)
    _, _ -> None
  }
}

@target(javascript)
fn reconcile_adopted_attrs(
  node: TestNode,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Nil {
  case node.kind {
    TestElement(tag, is_svg) -> {
      let ns = case is_svg {
        True -> Svg
        False -> Html
      }
      case path_ns.is_html_custom_element(ns, tag) {
        // Custom elements own their own light DOM attributes and inline styles.
        True -> Nil
        False -> {
          let desired_attrs: MutMap(String, Bool) = ffi.map_new()
          let desired_styles: MutMap(String, Bool) = ffi.map_new()
          case class_name != "" {
            True -> ffi.map_set(desired_attrs, "class", True)
            False -> Nil
          }
          list.each(attrs, fn(attr) {
            case attr {
              Attribute("class", value) ->
                case value != "" {
                  True -> ffi.map_set(desired_attrs, "class", True)
                  False -> Nil
                }
              Attribute(name, value) ->
                case
                  attribute.valid_attribute_name(ns, name)
                  && !policy.blocked_url_attr(ns, name, value)
                {
                  True -> {
                    let key = case is_svg {
                      True -> name
                      False -> ffi.ascii_lower(name)
                    }
                    ffi.map_set(desired_attrs, key, True)
                  }
                  False -> Nil
                }
              Property(prop_name, prop_val) ->
                case prop_name {
                  "value" -> ffi.map_set(desired_attrs, "value", True)
                  "checked" ->
                    case prop_is_truthy(prop_val) {
                      True -> ffi.map_set(desired_attrs, "checked", True)
                      False -> Nil
                    }
                  "selected" ->
                    case prop_is_truthy(prop_val) {
                      True -> ffi.map_set(desired_attrs, "selected", True)
                      False -> Nil
                    }
                  "open" ->
                    case prop_val {
                      ModalProp -> Nil
                      other ->
                        case prop_is_truthy(other) {
                          True -> ffi.map_set(desired_attrs, "open", True)
                          False -> Nil
                        }
                    }
                  _ -> Nil
                }
              RefKey(_) -> Nil
            }
          })
          list.each(styles, fn(pair) {
            let #(style_name, _style_val) = pair
            case attribute.valid_style_name(style_name) {
              True ->
                ffi.map_set(
                  desired_styles,
                  normalize_style_key(style_name),
                  True,
                )
              False -> Nil
            }
          })
          case ffi.map_size(desired_styles) > 0 {
            True -> ffi.map_set(desired_attrs, "style", True)
            False -> Nil
          }
          case ffi.map_has(desired_attrs, "class") {
            True -> Nil
            False -> ffi.set_ref(node.class_name, "")
          }
          list.each(ffi.map_entries(node.attrs), fn(pair) {
            let #(raw_name, _val) = pair
            let check_name = case is_svg {
              True -> raw_name
              False -> ffi.ascii_lower(raw_name)
            }
            case ffi.map_has(desired_attrs, check_name) {
              True -> Nil
              False -> {
                let _ = ffi.map_delete(node.attrs, raw_name)
                Nil
              }
            }
          })
          case ffi.map_size(desired_styles) == 0 {
            True -> ffi.map_clear(node.styles)
            False ->
              list.each(ffi.map_entries(node.styles), fn(pair) {
                let #(raw_style, _val) = pair
                case
                  ffi.map_has(desired_styles, normalize_style_key(raw_style))
                {
                  True -> Nil
                  False -> {
                    let _ = ffi.map_delete(node.styles, raw_style)
                    Nil
                  }
                }
              })
          }
        }
      }
    }
    TestText | TestComment | TestContainer -> Nil
  }
}

@target(javascript)
fn prop_is_truthy(value: PropValue) -> Bool {
  case value {
    BoolProp(b) -> b
    StringProp(s) -> s != ""
    IntProp(i) -> i != 0
    FloatProp(f) -> f != 0.0
    ModalProp -> False
    DynamicProp(_) -> True
  }
}

@target(javascript)
fn normalize_style_key(name: String) -> String {
  case string.starts_with(name, "--") {
    True -> name
    False -> ffi.ascii_lower(name)
  }
}

// --- Internal Host Mutation Helpers ---

@target(javascript)
fn set_node_attr(node: TestNode, name: String, value: String) -> Nil {
  case name == "class" {
    True -> ffi.set_ref(node.class_name, value)
    False ->
      case policy.blocked_url_attr(node_namespace(node), name, value) {
        True -> {
          let _ = ffi.map_delete(node.attrs, name)
          Nil
        }
        False -> ffi.map_set(node.attrs, name, value)
      }
  }
}

@target(javascript)
fn remove_node_attr(node: TestNode, name: String) -> Nil {
  case name == "class" {
    True -> ffi.set_ref(node.class_name, "")
    False -> {
      let _ = ffi.map_delete(node.attrs, name)
      Nil
    }
  }
}

@target(javascript)
fn set_node_style(node: TestNode, name: String, value: String) -> Nil {
  case value == "" {
    True -> {
      let _ = ffi.map_delete(node.styles, name)
      Nil
    }
    False -> ffi.map_set(node.styles, name, value)
  }
}

@target(javascript)
fn remove_node_style(node: TestNode, name: String) -> Nil {
  let _ = ffi.map_delete(node.styles, name)
  Nil
}

@target(javascript)
fn set_node_prop(node: TestNode, name: String, value: PropValue) -> Nil {
  case value {
    StringProp(v) ->
      case policy.blocked_url_attr(node_namespace(node), name, v) {
        True -> {
          let _ = ffi.map_delete(node.props, name)
          Nil
        }
        False -> write_controlled_or_ordinary_prop(node, name, value)
      }
    BoolProp(_) | IntProp(_) | FloatProp(_) | ModalProp | DynamicProp(_) ->
      write_controlled_or_ordinary_prop(node, name, value)
  }
}

@target(javascript)
fn write_controlled_or_ordinary_prop(
  node: TestNode,
  name: String,
  value: PropValue,
) -> Nil {
  case policy.is_controlled_prop(name) {
    False -> ffi.map_set(node.props, name, value)
    True ->
      case ffi.map_get(node.prehydrate_dirty, name) {
        None -> ffi.map_set(node.props, name, value)
        Some(dirty_value) ->
          case ffi.map_get(node.prehydrate_baseline, name) {
            None -> {
              // Preserve the pre-hydration user value on the initial SSR prop write.
              ffi.map_set(node.prehydrate_baseline, name, value)
              ffi.map_set(node.props, name, dirty_value)
            }
            Some(baseline) ->
              case value == baseline {
                True -> ffi.map_set(node.props, name, dirty_value)
                False -> {
                  let _ = ffi.map_delete(node.prehydrate_dirty, name)
                  let _ = ffi.map_delete(node.prehydrate_baseline, name)
                  ffi.map_set(node.props, name, value)
                }
              }
          }
      }
  }
}

@target(javascript)
fn remove_node_prop(node: TestNode, name: String) -> Nil {
  let _ = ffi.map_delete(node.props, name)
  let _ = ffi.map_delete(node.prehydrate_dirty, name)
  let _ = ffi.map_delete(node.prehydrate_baseline, name)
  Nil
}

@target(javascript)
fn insert_node_before(
  parent: TestNode,
  child: TestNode,
  before: Option(TestNode),
) -> Nil {
  case parent.id == child.id {
    True -> Nil
    False ->
      case child.kind {
        // DocumentFragment semantics: move all children out of a container when inserted.
        TestContainer -> {
          let moved = ffi.vec_to_list(child.children)
          ffi.vec_clear(child.children)
          list.each(moved, fn(item) {
            ffi.set_ref(item.parent, None)
            insert_single_before(parent, item, before)
          })
        }
        TestElement(_, _) | TestText | TestComment ->
          insert_single_before(parent, child, before)
      }
  }
}

@target(javascript)
fn insert_single_before(
  parent: TestNode,
  child: TestNode,
  before: Option(TestNode),
) -> Nil {
  case before {
    Some(ref_node) if ref_node.id == child.id -> Nil
    _ -> {
      detach_from_parent(child)
      case before {
        None -> ffi.vec_push(parent.children, child)
        Some(ref_node) ->
          case find_child_index(parent.children, ref_node.id, 0) {
            Some(idx) -> vec_insert_at(parent.children, idx, child)
            None -> ffi.vec_push(parent.children, child)
          }
      }
      ffi.set_ref(child.parent, Some(parent))
    }
  }
}

@target(javascript)
fn detach_from_parent(child: TestNode) -> Nil {
  case ffi.get_ref(child.parent) {
    None -> Nil
    Some(old_parent) -> {
      case find_child_index(old_parent.children, child.id, 0) {
        Some(idx) -> vec_remove_at(old_parent.children, idx)
        None -> Nil
      }
      ffi.set_ref(child.parent, None)
    }
  }
}

@target(javascript)
fn remove_child_node(parent: TestNode, child: TestNode) -> Nil {
  case find_child_index(parent.children, child.id, 0) {
    Some(idx) -> {
      vec_remove_at(parent.children, idx)
      ffi.set_ref(child.parent, None)
      clear_events_recursive(child)
    }
    None -> Nil
  }
}

@target(javascript)
fn clear_node_children(parent: TestNode) -> Nil {
  detach_all_children(parent.children, 0)
  ffi.vec_clear(parent.children)
}

@target(javascript)
fn detach_all_children(children: Vec(TestNode), index: Int) -> Nil {
  case ffi.vec_get_opt(children, index) {
    None -> Nil
    Some(child) -> {
      ffi.set_ref(child.parent, None)
      clear_events_recursive(child)
      detach_all_children(children, index + 1)
    }
  }
}

@target(javascript)
fn clear_events_recursive(node: TestNode) -> Nil {
  ffi.set_ref(node.event_record, None)
  ffi.map_clear(node.events)
  clear_events_in_vec(node.children, 0)
}

@target(javascript)
fn clear_events_in_vec(children: Vec(TestNode), index: Int) -> Nil {
  case ffi.vec_get_opt(children, index) {
    None -> Nil
    Some(child) -> {
      let _ = clear_events_recursive(child)
      clear_events_in_vec(children, index + 1)
    }
  }
}

@target(javascript)
fn get_next_sibling(node: TestNode) -> Option(TestNode) {
  case ffi.get_ref(node.parent) {
    None -> None
    Some(parent) ->
      case find_child_index(parent.children, node.id, 0) {
        Some(idx) -> ffi.vec_get_opt(parent.children, idx + 1)
        None -> None
      }
  }
}

@target(javascript)
fn get_node_type(node: TestNode) -> NodeType {
  case node.kind {
    TestElement(_, _) -> ElementNode
    TestText -> TextNode
    TestComment -> CommentNode
    TestContainer -> OtherNode
  }
}

@target(javascript)
fn find_child_index(
  children: Vec(TestNode),
  target_id: Int,
  index: Int,
) -> Option(Int) {
  case ffi.vec_get_opt(children, index) {
    None -> None
    Some(node) ->
      case node.id == target_id {
        True -> Some(index)
        False -> find_child_index(children, target_id, index + 1)
      }
  }
}

@target(javascript)
fn vec_remove_at(v: Vec(a), index: Int) -> Nil {
  let len = ffi.vec_length(v)
  shift_left(v, index, len - 1)
  let _ = ffi.vec_pop(v)
  Nil
}

@target(javascript)
fn shift_left(v: Vec(a), index: Int, last: Int) -> Nil {
  case index < last {
    True -> {
      ffi.vec_set(v, index, ffi.vec_get(v, index + 1))
      shift_left(v, index + 1, last)
    }
    False -> Nil
  }
}

@target(javascript)
fn vec_insert_at(v: Vec(a), index: Int, value: a) -> Nil {
  let len = ffi.vec_length(v)
  case index >= len {
    True -> ffi.vec_push(v, value)
    False -> {
      ffi.vec_push(v, ffi.vec_get(v, len - 1))
      shift_right(v, len - 1, index)
      ffi.vec_set(v, index, value)
    }
  }
}

@target(javascript)
fn shift_right(v: Vec(a), cursor: Int, target: Int) -> Nil {
  case cursor > target {
    True -> {
      ffi.vec_set(v, cursor, ffi.vec_get(v, cursor - 1))
      shift_right(v, cursor - 1, target)
    }
    False -> Nil
  }
}

// --- Token Helpers ---

@target(javascript)
/// Split a whitespace-delimited class list into non-empty tokens.
@internal
pub fn split_ws(raw: String) -> List(String) {
  raw
  |> string.split(" ")
  |> list.flat_map(fn(s) { string.split(s, "\t") })
  |> list.flat_map(fn(s) { string.split(s, "\n") })
  |> list.flat_map(fn(s) { string.split(s, "\r") })
  |> list.map(string.trim)
  |> list.filter(fn(t) { t != "" })
}

@internal
pub type JsOnlyTarget
