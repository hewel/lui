@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/internal/attribute.{type Namespace}
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/internal/kernel
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/internal/runtime
@target(javascript)
import lui/mount.{type HostNode}
@target(javascript)
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type MountOptions,
  type MountedRoot, type NodeType, Host,
}
@target(javascript)
import lui/view.{type EventOptions, type EventPayload, type PropValue}

@target(javascript)
/// Opaque handle representing a browser DOM `Node` / `Element`.
pub type DomNode

@target(javascript)
/// Package-internal per-root mutable browser host state shared with `lui/internal/dom_adoption`.
@internal
pub type HostState

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_create_checked_or")
fn ffi_create_checked_or(
  ns: Namespace,
  tag: String,
  invalid_sentinel: DomNode,
) -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_insert_before_raw")
fn ffi_insert_before_raw(
  parent: DomNode,
  node: DomNode,
  ref: DomNode,
  end_sentinel: DomNode,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_write_runtime_attr")
fn ffi_write_runtime_attr(
  node: DomNode,
  name: String,
  value: String,
  had_old: Bool,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_bind_live_events")
fn ffi_bind_live_events(
  state: HostState,
  node: DomNode,
  binding: kernel.ElementEvents(DomNode),
  names_changed: Bool,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_host_state")
fn ffi_create_host_state(container: DomNode) -> HostState

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "enable_dom_head")
fn ffi_enable_dom_head() -> fn(ResolvedHead) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "apply_document_head_for_host")
fn ffi_apply_document_head_for_host(
  state: HostState,
  resolved: ResolvedHead,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "node_namespace")
fn ffi_node_namespace(node: DomNode) -> Namespace

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_element")
fn ffi_create_element(tag: String) -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_svg_element")
fn ffi_create_svg_element(tag: String) -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_text")
fn ffi_create_text(text: String) -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_comment")
fn ffi_create_comment(text: String) -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "create_container")
fn ffi_create_container() -> DomNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "set_text")
fn ffi_set_text(node: DomNode, text: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "set_class")
fn ffi_set_class(node: DomNode, class_name: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "set_attr")
fn ffi_set_attr(node: DomNode, name: String, value: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "remove_attr")
fn ffi_remove_attr(node: DomNode, name: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "set_style")
fn ffi_set_style(node: DomNode, name: String, value: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "remove_style")
fn ffi_remove_style(node: DomNode, name: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_set_prop")
fn ffi_set_prop(
  state: HostState,
  node: DomNode,
  name: String,
  value: PropValue,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_prop")
fn ffi_remove_prop(state: HostState, node: DomNode, name: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_set_event")
fn ffi_set_event(
  state: HostState,
  node: DomNode,
  event: String,
  options: EventOptions,
  handler: fn(EventPayload) -> EventDispatchResult,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_event")
fn ffi_remove_event(state: HostState, node: DomNode, event: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_clear_events")
fn ffi_clear_events(state: HostState, node: DomNode) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_set_event_record")
fn ffi_set_event_record(
  state: HostState,
  node: DomNode,
  record: Option(HostEventRecord),
  is_first: Bool,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "insert_before")
fn ffi_insert_before(
  parent: DomNode,
  node: DomNode,
  ref: Option(DomNode),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "append_child")
fn ffi_append_child(parent: DomNode, node: DomNode) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_node")
fn ffi_remove_node(state: HostState, parent: DomNode, node: DomNode) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_clear_children")
fn ffi_clear_children(state: HostState, parent: DomNode) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "first_child")
fn ffi_first_child(node: DomNode) -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "next_sibling")
fn ffi_next_sibling(node: DomNode) -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "parent_node")
fn ffi_parent_node(node: DomNode) -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "node_type")
fn ffi_node_type(node: DomNode) -> NodeType

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "tag_name")
fn ffi_tag_name(node: DomNode) -> String

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "text_content")
pub fn text_content(node: DomNode) -> String

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_commit")
fn ffi_commit(state: HostState) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "host_dispose")
fn ffi_dispose(state: HostState) -> Nil

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "query_selector")
pub fn query_selector(selector: String) -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "try_query_selector")
@internal
pub fn try_query_selector(selector: String) -> Result(Option(DomNode), String)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "try_to_dom_node")
fn ffi_try_to_dom_node(node: HostNode) -> Result(DomNode, String)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "browser_to_host_node")
fn ffi_browser_to_host_node(node: DomNode) -> HostNode

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "get_element_by_id")
pub fn get_element_by_id(id: String) -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "get_document_body")
pub fn get_document_body() -> Option(DomNode)

@target(javascript)
@external(javascript, "../../lui_dom_ffi.mjs", "set_title")
pub fn set_title(title: String) -> Nil

@target(javascript)
fn noop_set_event(
  _node: DomNode,
  _event: String,
  _options: EventOptions,
  _handler: fn(EventPayload) -> EventDispatchResult,
) -> Nil {
  Nil
}

@target(javascript)
fn noop_remove_event(_node: DomNode, _event: String) -> Nil {
  Nil
}

@target(javascript)
/// Construct a browser `Host(DomNode)` scoped to `container` with container-level
/// delegated event dispatch, controlled property preservation, and managed head sync.
pub fn make_host(container: DomNode) -> Host(DomNode) {
  let state = ffi_create_host_state(container)
  build_host_with_events(
    state,
    fn(node, event, opts, handler) {
      ffi_set_event(state, node, event, opts, handler)
    },
    fn(node, event) { ffi_remove_event(state, node, event) },
    Some(fn(node, rec, is_first) {
      ffi_set_event_record(state, node, rec, is_first)
    }),
  )
}

@target(javascript)
@internal
pub fn create_host_state(container: DomNode) -> HostState {
  ffi_create_host_state(container)
}

@target(javascript)
@internal
pub fn node_namespace(node: DomNode) -> Namespace {
  ffi_node_namespace(node)
}

@target(javascript)
@internal
pub fn build_browser_ops(state: HostState) -> kernel.BrowserOps(DomNode) {
  kernel.BrowserOps(
    create_checked_or: ffi_create_checked_or,
    insert_before_raw: ffi_insert_before_raw,
    write_attr: ffi_write_runtime_attr,
    bind_events: fn(node, binding, names_changed) {
      ffi_bind_live_events(state, node, binding, names_changed)
    },
  )
}

@target(javascript)
/// Build an internal live-event browser host for `mount_with` and `dom_adoption.browser`
/// without referencing generic `host_set_event` / `host_remove_event` / `host_set_event_record`.
@internal
pub fn build_live_host(state: HostState) -> Host(DomNode) {
  build_host_with_events(state, noop_set_event, noop_remove_event, None)
}

@target(javascript)
fn build_host_with_events(
  state: HostState,
  set_event: fn(
    DomNode,
    String,
    EventOptions,
    fn(EventPayload) -> EventDispatchResult,
  ) -> Nil,
  remove_event: fn(DomNode, String) -> Nil,
  set_event_record: Option(fn(DomNode, Option(HostEventRecord), Bool) -> Nil),
) -> Host(DomNode) {
  let head_enabled = ffi.new_ref(False)
  ffi.mark_browser_host(
    Host(
      create_element: ffi_create_element,
      create_svg_element: ffi_create_svg_element,
      create_text: ffi_create_text,
      create_comment: ffi_create_comment,
      create_container: ffi_create_container,
      set_text: ffi_set_text,
      set_class: ffi_set_class,
      set_attr: ffi_set_attr,
      remove_attr: ffi_remove_attr,
      set_style: ffi_set_style,
      remove_style: ffi_remove_style,
      set_prop: fn(node, name, value) { ffi_set_prop(state, node, name, value) },
      remove_prop: fn(node, name) { ffi_remove_prop(state, node, name) },
      set_event: set_event,
      remove_event: remove_event,
      clear_events: fn(node) { ffi_clear_events(state, node) },
      set_event_record: set_event_record,
      insert_before: ffi_insert_before,
      append_child: ffi_append_child,
      remove_node: fn(parent, node) { ffi_remove_node(state, parent, node) },
      clear_children: fn(parent) { ffi_clear_children(state, parent) },
      first_child: ffi_first_child,
      next_sibling: ffi_next_sibling,
      parent_node: ffi_parent_node,
      node_type: ffi_node_type,
      tag_name: ffi_tag_name,
      apply_head: fn(resolved) {
        case ffi.get_ref(head_enabled) {
          True -> Nil
          False -> {
            ffi.set_ref(head_enabled, True)
            let _ = ffi_enable_dom_head()
            Nil
          }
        }
        ffi_apply_document_head_for_host(state, resolved)
      },
      commit: fn() { ffi_commit(state) },
      runs_mounts: True,
      tracks_controlled: True,
      made: None,
      schedule: None,
      dispose_host: fn() { ffi_dispose(state) },
    ),
  )
}

@target(javascript)
/// Mount `comp` with `props` into `container` using default `MountOptions`.
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
) -> MountedRoot(msg) {
  mount_with(comp, props, container, renderer.default_mount_options())
}

@target(javascript)
/// Mount `comp` with `props` into `container` using explicit `MountOptions`.
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: MountOptions,
) -> MountedRoot(msg) {
  let state = ffi_create_host_state(container)
  let host = build_live_host(state)
  let ops = build_browser_ops(state)
  let root_ns =
    path_ns.child_namespace_for(
      ffi_node_namespace(container),
      ffi_tag_name(container),
    )
  runtime.mount_root_with_browser_ops(
    host,
    container,
    comp,
    props,
    opts,
    root_ns,
    ops,
  )
}

@target(javascript)
/// Look up an element by `element_id` and mount `comp` into it.
pub fn mount_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
) -> Result(MountedRoot(msg), String) {
  mount_by_id_with(comp, props, element_id, renderer.default_mount_options())
}

@target(javascript)
/// Look up an element by `element_id` and mount `comp` with explicit `MountOptions`.
pub fn mount_by_id_with(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  case get_element_by_id(element_id) {
    Some(container) -> Ok(mount_with(comp, props, container, opts))
    None -> Error("Element not found with id: " <> element_id)
  }
}

@target(javascript)
/// Look up an element by CSS `selector` and mount `comp` into it.
pub fn mount_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
) -> Result(MountedRoot(msg), String) {
  mount_selector_with(comp, props, selector, renderer.default_mount_options())
}

@target(javascript)
/// Look up an element by CSS `selector` and mount `comp` with explicit `MountOptions`.
pub fn mount_selector_with(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  case try_query_selector(selector) {
    Ok(Some(container)) -> Ok(mount_with(comp, props, container, opts))
    Ok(None) -> Error("Element not found for selector: " <> selector)
    Error(err) -> Error(err)
  }
}

@target(javascript)
/// Safely convert an opaque `mount.HostNode` received inside a `Mount` callback to `DomNode`,
/// returning `Error` if the node did not originate from a DOM host.
pub fn to_dom_node(node: HostNode) -> Result(DomNode, String) {
  ffi_try_to_dom_node(node)
}

@target(javascript)
/// Convert a `DomNode` to an opaque `mount.HostNode`, recording browser-host provenance.
pub fn to_host_node(node: DomNode) -> HostNode {
  ffi_browser_to_host_node(node)
}

@internal
pub type JsOnlyTarget
