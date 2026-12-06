import gleam/option.{type Option, None, Some}
import lui/component.{type Component}
import lui/head.{type ResolvedHead}
import lui/internal/attribute.{type Namespace}
import lui/internal/ffi
import lui/internal/kernel.{type HydrationDomHooks, HydrationDomHooks}
import lui/internal/runtime
import lui/mount.{type HostNode}
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type MountOptions,
  type MountedRoot, type NodeType, Host,
}
import lui/view.{type Attr, type EventOptions, type EventPayload, type PropValue}

/// Opaque handle representing a browser DOM `Node` / `Element`.
pub type DomNode

type HostState

@external(javascript, "../../lui_dom_ffi.mjs", "host_create_checked")
fn ffi_create_checked(
  ns: Namespace,
  tag: String,
) -> kernel.ElementCreation(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "host_write_runtime_attr")
fn ffi_write_runtime_attr(
  node: DomNode,
  name: String,
  value: String,
  had_old: Bool,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_bind_live_events")
fn ffi_bind_live_events(
  state: HostState,
  node: DomNode,
  binding: kernel.ElementEvents(DomNode),
  names_changed: Bool,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_try_apply_adopted")
fn ffi_try_apply_adopted(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Bool

@external(javascript, "../../lui_dom_ffi.mjs", "first_child_or_end")
fn ffi_first_child_or_end(node: DomNode, end: DomNode) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "next_sibling_or_end")
fn ffi_next_sibling_or_end(node: DomNode, end: DomNode) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "create_host_state")
fn ffi_create_host_state(container: DomNode) -> HostState

@external(javascript, "../../lui_dom_ffi.mjs", "set_host_hydrating")
fn ffi_set_host_hydrating(state: HostState) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "enable_dom_head")
fn ffi_enable_dom_head() -> fn(ResolvedHead) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "apply_document_head_for_host")
fn ffi_apply_document_head_for_host(
  state: HostState,
  resolved: ResolvedHead,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "node_namespace")
fn ffi_node_namespace(node: DomNode) -> Namespace

@external(javascript, "../../lui_dom_ffi.mjs", "host_reconcile_adopted_attrs")
fn ffi_reconcile_adopted_attrs(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_capture_dirty_control")
fn ffi_capture_dirty_control(
  state: HostState,
  node: DomNode,
  tag: String,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "create_element")
fn ffi_create_element(tag: String) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "create_svg_element")
fn ffi_create_svg_element(tag: String) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "create_text")
fn ffi_create_text(text: String) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "create_comment")
fn ffi_create_comment(text: String) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "create_container")
fn ffi_create_container() -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "set_text")
fn ffi_set_text(node: DomNode, text: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "set_class")
fn ffi_set_class(node: DomNode, class_name: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "get_attr")
fn ffi_get_attr(node: DomNode, name: String) -> Option(String)

@external(javascript, "../../lui_dom_ffi.mjs", "set_attr")
fn ffi_set_attr(node: DomNode, name: String, value: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "remove_attr")
fn ffi_remove_attr(node: DomNode, name: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "set_style")
fn ffi_set_style(node: DomNode, name: String, value: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "remove_style")
fn ffi_remove_style(node: DomNode, name: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_set_prop")
fn ffi_set_prop(
  state: HostState,
  node: DomNode,
  name: String,
  value: PropValue,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_prop")
fn ffi_remove_prop(state: HostState, node: DomNode, name: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_set_event")
fn ffi_set_event(
  state: HostState,
  node: DomNode,
  event: String,
  options: EventOptions,
  handler: fn(EventPayload) -> EventDispatchResult,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_event")
fn ffi_remove_event(state: HostState, node: DomNode, event: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_clear_events")
fn ffi_clear_events(state: HostState, node: DomNode) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_set_event_record")
fn ffi_set_event_record(
  state: HostState,
  node: DomNode,
  record: Option(HostEventRecord),
  is_first: Bool,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "insert_before")
fn ffi_insert_before(
  parent: DomNode,
  node: DomNode,
  ref: Option(DomNode),
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "append_child")
fn ffi_append_child(parent: DomNode, node: DomNode) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_remove_node")
fn ffi_remove_node(state: HostState, parent: DomNode, node: DomNode) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_clear_children")
fn ffi_clear_children(state: HostState, parent: DomNode) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "first_child")
fn ffi_first_child(node: DomNode) -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "next_sibling")
fn ffi_next_sibling(node: DomNode) -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "parent_node")
fn ffi_parent_node(node: DomNode) -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "node_type")
fn ffi_node_type(node: DomNode) -> NodeType

@external(javascript, "../../lui_dom_ffi.mjs", "tag_name")
fn ffi_tag_name(node: DomNode) -> String

@external(javascript, "../../lui_dom_ffi.mjs", "text_content")
pub fn text_content(node: DomNode) -> String

@external(javascript, "../../lui_dom_ffi.mjs", "host_commit")
fn ffi_commit(state: HostState) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_dispose")
fn ffi_dispose(state: HostState) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "query_selector")
pub fn query_selector(selector: String) -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "get_element_by_id")
pub fn get_element_by_id(id: String) -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "get_document_body")
pub fn get_document_body() -> Option(DomNode)

@external(javascript, "../../lui_dom_ffi.mjs", "set_title")
pub fn set_title(title: String) -> Nil

/// Construct a browser `Host(DomNode)` scoped to `container` with container-level
/// delegated event dispatch, controlled property preservation, and managed head sync.
pub fn make_host(container: DomNode) -> Host(DomNode) {
  let state = ffi_create_host_state(container)
  build_host(
    state,
    Some(fn(node, rec, is_first) {
      ffi_set_event_record(state, node, rec, is_first)
    }),
  )
}

/// Construct a browser `Host(DomNode)` configured for SSR hydration together with
/// internal DOM adoption hooks (namespace inspection, stale attr/style cleanup,
/// and pre-hydration dirty form-control capture).
pub fn make_hydration_host(
  container: DomNode,
) -> #(Host(DomNode), HydrationDomHooks(DomNode)) {
  let state = make_hydrating_state(container)
  #(
    build_host(
      state,
      Some(fn(node, rec, is_first) {
        ffi_set_event_record(state, node, rec, is_first)
      }),
    ),
    build_hydration_hooks(state),
  )
}

/// Construct a browser hydration host and its fast paths using one root state.
pub fn make_browser_adoption(
  container: DomNode,
) -> #(
  Host(DomNode),
  kernel.HydrationDomHooks(DomNode),
  kernel.BrowserOps(DomNode),
  kernel.AdoptionOps(DomNode),
) {
  let state = make_hydrating_state(container)
  #(
    build_host(state, None),
    build_hydration_hooks(state),
    build_browser_ops(state),
    build_adoption_ops(),
  )
}

fn make_hydrating_state(container: DomNode) -> HostState {
  let state = ffi_create_host_state(container)
  ffi_set_host_hydrating(state)
  state
}

fn build_hydration_hooks(state: HostState) -> HydrationDomHooks(DomNode) {
  HydrationDomHooks(
    element_namespace: ffi_node_namespace,
    get_attr: ffi_get_attr,
    reconcile_adopted_attrs: ffi_reconcile_adopted_attrs,
    capture_dirty_control: fn(node, tag) {
      ffi_capture_dirty_control(state, node, tag)
    },
  )
}

fn build_browser_ops(state: HostState) -> kernel.BrowserOps(DomNode) {
  kernel.BrowserOps(
    create_checked: ffi_create_checked,
    write_attr: ffi_write_runtime_attr,
    bind_events: fn(node, binding, names_changed) {
      ffi_bind_live_events(state, node, binding, names_changed)
    },
  )
}

fn build_adoption_ops() -> kernel.AdoptionOps(DomNode) {
  kernel.AdoptionOps(
    try_apply: ffi_try_apply_adopted,
    first_or_end: ffi_first_child_or_end,
    next_or_end: ffi_next_sibling_or_end,
  )
}

fn build_host(
  state: HostState,
  set_event_record: Option(fn(DomNode, Option(HostEventRecord), Bool) -> Nil),
) -> Host(DomNode) {
  let head_enabled = ffi.new_ref(False)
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
    set_event: fn(node, event, opts, handler) {
      ffi_set_event(state, node, event, opts, handler)
    },
    remove_event: fn(node, event) { ffi_remove_event(state, node, event) },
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
  )
}

/// Mount `comp` with `props` into `container` using default `MountOptions`.
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
) -> MountedRoot(msg) {
  mount_with(comp, props, container, renderer.default_mount_options())
}

/// Mount `comp` with `props` into `container` using explicit `MountOptions`.
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: MountOptions,
) -> MountedRoot(msg) {
  let state = ffi_create_host_state(container)
  let host = build_host(state, None)
  let ops = build_browser_ops(state)
  let root_ns =
    kernel.child_namespace_for(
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

/// Look up an element by `element_id` and mount `comp` into it.
pub fn mount_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
) -> Result(MountedRoot(msg), String) {
  mount_by_id_with(comp, props, element_id, renderer.default_mount_options())
}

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

/// Look up an element by CSS `selector` and mount `comp` into it.
pub fn mount_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
) -> Result(MountedRoot(msg), String) {
  mount_selector_with(comp, props, selector, renderer.default_mount_options())
}

/// Look up an element by CSS `selector` and mount `comp` with explicit `MountOptions`.
pub fn mount_selector_with(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  case query_selector(selector) {
    Some(container) -> Ok(mount_with(comp, props, container, opts))
    None -> Error("Element not found for selector: " <> selector)
  }
}

/// Convert an opaque `mount.HostNode` received inside a `Mount` callback to `DomNode`.
pub fn as_dom_node(node: HostNode) -> DomNode {
  ffi.unsafe_coerce(node)
}

/// Convert a `DomNode` to an opaque `mount.HostNode`.
pub fn to_host_node(node: DomNode) -> HostNode {
  ffi.unsafe_coerce(node)
}
