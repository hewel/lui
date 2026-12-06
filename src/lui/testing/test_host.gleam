import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/head.{type ResolvedHead}
import lui/internal/ffi.{type MutMap, type Ref, type Vec}
import lui/mount
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type NodeType,
  CommentNode, ElementNode, Host, OtherNode, TextNode,
}
import lui/view.{
  type EventOptions, type EventPayload, type PropValue, BoolProp, FloatProp,
  IntProp, NeverPrevent, PreventAlways, PreventOnHandled, StringProp,
}

/// Classification of an in-memory `TestNode`.
pub type TestNodeKind {
  TestElement(tag: String, is_svg: Bool)
  TestText
  TestComment
  TestContainer
}

/// Detailed outcome of firing an event on a `TestNode`.
pub type FireResult {
  FireResult(handled: Bool, default_prevented: Bool, capture_pointer: Bool)
}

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
    text: Ref(String),
    class_name: Ref(String),
    attrs: MutMap(String, String),
    styles: MutMap(String, String),
    props: MutMap(String, PropValue),
    events: MutMap(
      String,
      #(EventOptions, fn(EventPayload) -> EventDispatchResult),
    ),
    event_record: Ref(Option(HostEventRecord)),
    children: Vec(TestNode),
    parent: Ref(Option(TestNode)),
  )
}

/// Internal mutable bookkeeping for a `TestTree`.
pub opaque type TestTreeState {
  TestTreeState(head: Ref(ResolvedHead), commits: Ref(Int), disposed: Ref(Bool))
}

/// In-memory document tree paired with a `renderer.Host(TestNode)`.
///
/// Pass `tree.root` (or `test_host.root(tree)`) as the mount container to
/// `runtime.mount_root`.
pub type TestTree {
  TestTree(root: TestNode, state: TestTreeState)
}

// --- Host Construction ---

/// Create an in-memory `Host(TestNode)` and its root `TestTree` using the
/// default microtask flush scheduler.
pub fn make_test_host() -> #(Host(TestNode), TestTree) {
  make_test_host_internal(None)
}

/// Create an in-memory `Host(TestNode)` and `TestTree` with a custom flush
/// scheduler override for deterministic scheduling tests.
pub fn make_test_host_with_schedule(
  schedule: fn(fn() -> Nil) -> Nil,
) -> #(Host(TestNode), TestTree) {
  make_test_host_internal(Some(schedule))
}

fn make_test_host_internal(
  schedule: Option(fn(fn() -> Nil) -> Nil),
) -> #(Host(TestNode), TestTree) {
  let root_container = new_node(TestContainer, "")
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
      create_element: fn(tag) { new_node(TestElement(tag, False), "") },
      create_svg_element: fn(tag) { new_node(TestElement(tag, True), "") },
      create_text: fn(content) { new_node(TestText, content) },
      create_comment: fn(content) { new_node(TestComment, content) },
      create_container: fn() { new_node(TestContainer, "") },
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

fn new_node(kind: TestNodeKind, initial_text: String) -> TestNode {
  TestNode(
    id: ffi.next_uid(),
    kind: kind,
    text: ffi.new_ref(initial_text),
    class_name: ffi.new_ref(""),
    attrs: ffi.map_new(),
    styles: ffi.map_new(),
    props: ffi.map_new(),
    events: ffi.map_new(),
    event_record: ffi.new_ref(None),
    children: ffi.vec_new(),
    parent: ffi.new_ref(None),
  )
}

// --- Tree Inspection ---

/// Return the root container node of a `TestTree`.
pub fn root(tree: TestTree) -> TestNode {
  tree.root
}

/// Return the latest `ResolvedHead` applied to this `TestTree`.
pub fn get_head(tree: TestTree) -> ResolvedHead {
  ffi.get_ref(tree.state.head)
}

/// Return the number of host commit cycles performed on this `TestTree`.
pub fn commits(tree: TestTree) -> Int {
  ffi.get_ref(tree.state.commits)
}

/// Return `True` once `dispose_host` has been invoked on this `TestTree`.
pub fn is_disposed(tree: TestTree) -> Bool {
  ffi.get_ref(tree.state.disposed)
}

/// Serialize the entire `TestTree` root to an HTML string.
pub fn tree_html(tree: TestTree) -> String {
  to_html(tree.root)
}

/// Return the concatenated text content of the entire `TestTree`.
pub fn tree_text(tree: TestTree) -> String {
  text_content(tree.root)
}

// --- Node Identity, Conversion & Properties ---

/// Return the unique, stable identity ID of a `TestNode` (preserved across moves).
pub fn node_id(node: TestNode) -> Int {
  node.id
}

/// Return the `TestNodeKind` of a `TestNode`.
pub fn node_kind(node: TestNode) -> TestNodeKind {
  node.kind
}

/// Return the element tag name, or `""` for non-element nodes.
pub fn tag_name(node: TestNode) -> String {
  case node.kind {
    TestElement(tag, _) -> tag
    TestText | TestComment | TestContainer -> ""
  }
}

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

/// Return all attributes currently set on a `TestNode` (excluding `class`).
pub fn get_attrs(node: TestNode) -> List(#(String, String)) {
  ffi.map_entries(node.attrs)
}

/// Read the CSS class string of a `TestNode` (`""` if none).
pub fn get_class(node: TestNode) -> String {
  ffi.get_ref(node.class_name)
}

/// Return `True` if `node` has all whitespace-separated CSS class tokens in `class_name`.
pub fn has_class(node: TestNode, class_name: String) -> Bool {
  let wanted = split_ws(class_name)
  case wanted {
    [] -> False
    _ -> {
      let actual = split_ws(ffi.get_ref(node.class_name))
      list.all(wanted, fn(tok) { list.contains(actual, tok) })
    }
  }
}

/// Read an inline CSS style property from a `TestNode`.
pub fn get_style(node: TestNode, name: String) -> Option(String) {
  ffi.map_get(node.styles, name)
}

/// Return all inline CSS style properties currently set on a `TestNode`.
pub fn get_styles(node: TestNode) -> List(#(String, String)) {
  ffi.map_entries(node.styles)
}

/// Read a DOM/host property value (`value`, `checked`, `selected`, `open`, etc.).
pub fn get_prop(node: TestNode, name: String) -> Option(PropValue) {
  ffi.map_get(node.props, name)
}

/// Read the string `"value"` property of a form control, falling back to its `"value"` attribute.
pub fn get_value(node: TestNode) -> Option(String) {
  case ffi.map_get(node.props, "value") {
    Some(StringProp(s)) -> Some(s)
    Some(IntProp(i)) -> Some(int.to_string(i))
    Some(FloatProp(f)) -> Some(float.to_string(f))
    Some(BoolProp(True)) -> Some("true")
    Some(BoolProp(False)) -> Some("false")
    _ -> get_attr(node, "value")
  }
}

/// Read the boolean `"checked"` property of a checkbox/radio control, falling back to its attribute.
pub fn get_checked(node: TestNode) -> Bool {
  case ffi.map_get(node.props, "checked") {
    Some(BoolProp(b)) -> b
    _ -> option.is_some(get_attr(node, "checked"))
  }
}

/// Return the direct child list of a `TestNode` in document order.
pub fn get_children(node: TestNode) -> List(TestNode) {
  ffi.vec_to_list(node.children)
}

/// Return the current parent of a `TestNode`, if attached.
pub fn get_parent(node: TestNode) -> Option(TestNode) {
  ffi.get_ref(node.parent)
}

/// Convert an opaque `mount.HostNode` received inside a `Mount` callback to a `TestNode`.
pub fn as_test_node(node: mount.HostNode) -> TestNode {
  ffi.unsafe_coerce(node)
}

/// Convert a `TestNode` into an opaque `mount.HostNode`.
pub fn to_host_node(node: TestNode) -> mount.HostNode {
  ffi.unsafe_coerce(node)
}

// --- HTML & Text Serialization ---

/// Serialize a `TestNode` (and its subtree) into an HTML string.
pub fn to_html(node: TestNode) -> String {
  case node.kind {
    TestText -> escape_html_text(ffi.get_ref(node.text))
    TestComment -> "<!--" <> ffi.get_ref(node.text) <> "-->"
    TestContainer ->
      node.children
      |> ffi.vec_to_list
      |> list.map(to_html)
      |> string.concat
    TestElement(tag, is_svg) -> {
      let attrs_str = serialize_element_attrs(node)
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

fn serialize_element_attrs(node: TestNode) -> String {
  let class_part = case ffi.get_ref(node.class_name) {
    "" -> []
    cls -> [" class=\"" <> escape_html_attr(cls) <> "\""]
  }
  let attr_entries = ffi.map_entries(node.attrs)
  let attr_parts =
    list.map(attr_entries, fn(pair) {
      let #(name, value) = pair
      case value == "" && is_boolean_attr(name) {
        True -> " " <> name
        False -> " " <> name <> "=\"" <> escape_html_attr(value) <> "\""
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
      [" style=\"" <> escape_html_attr(joined) <> "\""]
    }
  }
  list.flatten([class_part, attr_parts, style_part])
  |> string.concat
}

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

/// Find all element nodes in pre-order matching `predicate`.
pub fn query_all(
  root: TestNode,
  predicate: fn(TestNode) -> Bool,
) -> List(TestNode) {
  collect_matching(root, predicate, [])
  |> list.reverse
}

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
      |> list.fold(next_acc, fn(a, child) {
        collect_matching(child, predicate, a)
      })
    TestText | TestComment -> next_acc
  }
}

/// Find all element nodes matching `tag` (case-insensitive) in document order.
pub fn query_all_by_tag(root: TestNode, tag: String) -> List(TestNode) {
  let target = string.lowercase(tag)
  query_all(root, fn(node) {
    case node.kind {
      TestElement(t, _) -> string.lowercase(t) == target
      _ -> False
    }
  })
}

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
        list.all(wanted, fn(tok) { list.contains(actual, tok) })
      })
  }
}

/// Find the first element node with `id == id` in document order.
pub fn query_by_id(root: TestNode, id: String) -> Option(TestNode) {
  query_by_attr(root, "id", id)
}

/// Find the first element node with attribute `name == value` in document order.
pub fn query_by_attr(
  root: TestNode,
  name: String,
  value: String,
) -> Option(TestNode) {
  find_first(root, fn(node) { get_attr(node, name) == Some(value) })
}

/// Find all element nodes with attribute `name == value` in document order.
pub fn query_all_by_attr(
  root: TestNode,
  name: String,
  value: String,
) -> List(TestNode) {
  query_all(root, fn(node) { get_attr(node, name) == Some(value) })
}

/// Find the first element node with `data-testid == test_id`.
pub fn query_by_test_id(root: TestNode, test_id: String) -> Option(TestNode) {
  query_by_attr(root, "data-testid", test_id)
}

/// Find the innermost element node matching `text` (prefers exact trimmed match
/// before falling back to innermost substring match).
pub fn query_by_text(root: TestNode, text: String) -> Option(TestNode) {
  case query_all_by_text(root, text) {
    [first, ..] -> Some(first)
    [] -> None
  }
}

/// Find all innermost element nodes matching `text` (exact trimmed matches first;
/// if none, innermost substring matches).
pub fn query_all_by_text(root: TestNode, text: String) -> List(TestNode) {
  let target_trimmed = string.trim(text)
  let exact =
    collect_innermost_text(root, fn(n) {
      string.trim(text_content(n)) == target_trimmed
    })
  case exact {
    [] ->
      collect_innermost_text(root, fn(n) {
        string.contains(text_content(n), text)
      })
    found -> found
  }
}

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

/// Fire an event on `node`, bubbling up its parent chain for bubbling events
/// until a listener handles it (`handled == True`). Returns `True` if handled.
pub fn fire_event(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Bool {
  fire_event_detailed(node, event_name, payload).handled
}

/// Fire an event on `node` with bubbling up the parent chain, returning full
/// `FireResult(handled, default_prevented, capture_pointer)` details.
pub fn fire_event_detailed(
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> FireResult {
  let allow_bubble = !is_non_bubbling_event(event_name)
  bubble_event(node, event_name, payload, allow_bubble, False, False)
}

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

// --- Internal Host Mutation Helpers ---

fn set_node_attr(node: TestNode, name: String, value: String) -> Nil {
  case name == "class" {
    True -> ffi.set_ref(node.class_name, value)
    False ->
      case renderer.is_blocked_url_attr(name) && ffi.is_blocked_url(value) {
        True -> {
          let _ = ffi.map_delete(node.attrs, name)
          Nil
        }
        False -> ffi.map_set(node.attrs, name, value)
      }
  }
}

fn remove_node_attr(node: TestNode, name: String) -> Nil {
  case name == "class" {
    True -> ffi.set_ref(node.class_name, "")
    False -> {
      let _ = ffi.map_delete(node.attrs, name)
      Nil
    }
  }
}

fn set_node_style(node: TestNode, name: String, value: String) -> Nil {
  case value == "" {
    True -> {
      let _ = ffi.map_delete(node.styles, name)
      Nil
    }
    False -> ffi.map_set(node.styles, name, value)
  }
}

fn remove_node_style(node: TestNode, name: String) -> Nil {
  let _ = ffi.map_delete(node.styles, name)
  Nil
}

fn set_node_prop(node: TestNode, name: String, value: PropValue) -> Nil {
  case value {
    StringProp(v) ->
      case renderer.is_blocked_url_attr(name) && ffi.is_blocked_url(v) {
        True -> {
          let _ = ffi.map_delete(node.props, name)
          Nil
        }
        False -> ffi.map_set(node.props, name, value)
      }
    _ -> ffi.map_set(node.props, name, value)
  }
}

fn remove_node_prop(node: TestNode, name: String) -> Nil {
  let _ = ffi.map_delete(node.props, name)
  Nil
}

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

fn clear_node_children(parent: TestNode) -> Nil {
  detach_all_children(parent.children, 0)
  ffi.vec_clear(parent.children)
}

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

fn clear_events_recursive(node: TestNode) -> Nil {
  ffi.set_ref(node.event_record, None)
  ffi.map_clear(node.events)
  clear_events_in_vec(node.children, 0)
}

fn clear_events_in_vec(children: Vec(TestNode), index: Int) -> Nil {
  case ffi.vec_get_opt(children, index) {
    None -> Nil
    Some(child) -> {
      let _ = clear_events_recursive(child)
      clear_events_in_vec(children, index + 1)
    }
  }
}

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

fn get_node_type(node: TestNode) -> NodeType {
  case node.kind {
    TestElement(_, _) -> ElementNode
    TestText -> TextNode
    TestComment -> CommentNode
    TestContainer -> OtherNode
  }
}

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

fn vec_remove_at(v: Vec(a), index: Int) -> Nil {
  let len = ffi.vec_length(v)
  shift_left(v, index, len - 1)
  let _ = ffi.vec_pop(v)
  Nil
}

fn shift_left(v: Vec(a), index: Int, last: Int) -> Nil {
  case index < last {
    True -> {
      ffi.vec_set(v, index, ffi.vec_get(v, index + 1))
      shift_left(v, index + 1, last)
    }
    False -> Nil
  }
}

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

fn shift_right(v: Vec(a), cursor: Int, target: Int) -> Nil {
  case cursor > target {
    True -> {
      ffi.vec_set(v, cursor, ffi.vec_get(v, cursor - 1))
      shift_right(v, cursor - 1, target)
    }
    False -> Nil
  }
}

// --- Formatting & Token Helpers ---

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
