import gleam/option.{type Option, None}
import lui/head.{type ResolvedHead}
import lui/internal/ffi.{type Erased, type MutMap, type MutSet}
import lui/step.{type ListAction}
import lui/view.{
  type Attr, type EventOptions, type EventPayload, type Node,
  type PreventDefault, type PropValue,
}

/// Host DOM/virtual node category (used by hydration cursor and test assertions).
pub type NodeType {
  ElementNode
  TextNode
  CommentNode
  OtherNode
}

/// Result returned from a host event dispatch callback back to the host driver
/// (e.g. `BrowserHost` applies `PreventOnHandled` and `capture_pointer` only when `handled == True`).
pub type EventDispatchResult {
  EventDispatchResult(
    handled: Bool,
    prevent_default: PreventDefault,
    capture_pointer: Bool,
  )
}

/// Delegated per-element event record attached via `Host.set_event_record`
/// (enables O(1) Symbol-expando capture delegation on `BrowserHost` with zero listener churn).
pub type HostEventRecord {
  HostEventRecord(
    event_names: List(String),
    dispatch: fn(String, EventPayload) -> EventDispatchResult,
    options_for: fn(String) -> Option(EventOptions),
  )
}

/// Host-agnostic renderer interface implemented by `BrowserHost`, `TestHost`,
/// `ServerHost`, and `HydrationHost`.
pub type Host(host_node) {
  Host(
    create_element: fn(String) -> host_node,
    create_svg_element: fn(String) -> host_node,
    create_text: fn(String) -> host_node,
    create_comment: fn(String) -> host_node,
    /// Off-DOM container (e.g. `DocumentFragment`) used for `KeepAlive` parking.
    create_container: fn() -> host_node,
    set_text: fn(host_node, String) -> Nil,
    set_class: fn(host_node, String) -> Nil,
    set_attr: fn(host_node, String, String) -> Nil,
    remove_attr: fn(host_node, String) -> Nil,
    set_style: fn(host_node, String, String) -> Nil,
    remove_style: fn(host_node, String) -> Nil,
    set_prop: fn(host_node, String, PropValue) -> Nil,
    remove_prop: fn(host_node, String) -> Nil,
    set_event: fn(
      host_node,
      String,
      EventOptions,
      fn(EventPayload) -> EventDispatchResult,
    ) -> Nil,
    remove_event: fn(host_node, String) -> Nil,
    clear_events: fn(host_node) -> Nil,
    /// Optional fast-path delegated event record attachment (`BrowserHost`).
    /// Third argument is `is_first` (`True` when attaching for the first time).
    set_event_record: Option(
      fn(host_node, Option(HostEventRecord), Bool) -> Nil,
    ),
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
    /// Called at the end of every flush cycle (applies `<dialog>`/`[popover]`, bumps commit count).
    commit: fn() -> Nil,
    /// Whether this host runs element `Mount` lifecycles (`False` for SSR).
    runs_mounts: Bool,
    /// Whether this host tracks controlled properties (`value`, `checked`, `selected`, `open`, `popoverOpen`).
    tracks_controlled: Bool,
    /// Optional hook called when an element has finished its initial creation (used by Hydration cursor).
    made: Option(fn(host_node) -> Nil),
    /// Optional flush scheduler override (defaults to `ffi.schedule_microtask` -> `hops === 0`).
    schedule: Option(fn(fn() -> Nil) -> Nil),
    /// Host teardown hook invoked when `MountedRoot.dispose()` runs.
    dispose_host: fn() -> Nil,
  )
}

/// Configuration options passed to `runtime.mount_root` / `runtime.hydrate_root` / `browser_host.mount_with`.
pub type MountOptions {
  MountOptions(
    root_key: String,
    features: List(#(String, Erased)),
    on_invalidate: Option(fn(List(String)) -> Nil),
    on_list_action: Option(fn(ListAction) -> Nil),
    on_error: Option(fn(String, String, String) -> Nil),
    root_fallback: Option(fn(String) -> Node(Erased)),
    is_server: Bool,
    hydrated_state: Option(MutMap(String, Erased)),
    deferred_paths: Option(MutSet(String)),
    on_head_change: Option(fn(ResolvedHead) -> Nil),
  )
}

/// Handle to a live mounted application root.
pub type MountedRoot(msg) {
  MountedRoot(
    send: fn(msg) -> Nil,
    flush_sync: fn() -> Nil,
    dispose: fn() -> Nil,
    on_adopted: fn(fn() -> Nil) -> Nil,
    is_adopted: fn() -> Bool,
    get_head: fn() -> ResolvedHead,
    /// Internal opaque runtime tree handle inspected by `lui/runtime`, `lui/server`, and `lui/testing/test_host`.
    internal_tree: Erased,
  )
}

/// Serializable structural snapshot of a rendered tree (produced by `runtime.snapshot_tree`
/// and consumed by `lui/server` for HTML + comment-marker + state serialization).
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
    encoded_state: Option(Erased),
    children: List(SnapshotNode),
  )
  SnapFragment(children: List(SnapshotNode))
  SnapEmpty
}

/// Full tree snapshot returned by `runtime.snapshot_tree`.
pub type TreeSnapshot {
  TreeSnapshot(
    root_path: String,
    root_key: String,
    root_node: SnapshotNode,
    head: ResolvedHead,
    states: List(#(String, Erased)),
    deferred: List(String),
    kept: List(#(String, List(#(String, Erased)))),
  )
}

/// Runtime lifecycle event category for diagnostic logs and `Story.from_log`.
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

/// Single entry recorded in a runtime instance log.
pub type LogEntry {
  LogEntry(seq: Int, path: String, kind: LogKind, detail: String)
}

/// Summary of an in-flight or queued command inspected by `TestHost`.
pub type PendingCommandInfo {
  PendingCommandInfo(
    path: String,
    name: String,
    group: Option(String),
    status: String,
  )
}

/// Default `MountOptions` for standard browser or test mounts.
pub fn default_mount_options() -> MountOptions {
  MountOptions(
    root_key: "",
    features: [],
    on_invalidate: None,
    on_list_action: None,
    on_error: None,
    root_fallback: None,
    is_server: False,
    hydrated_state: None,
    deferred_paths: None,
    on_head_change: None,
  )
}

/// Dispatch a message to the mounted root component.
pub fn send(root: MountedRoot(msg), msg: msg) -> Nil {
  root.send(msg)
}

/// Flush all pending dirty renders synchronously.
pub fn flush_sync(root: MountedRoot(msg)) -> Nil {
  root.flush_sync()
}

/// Unmount the root component tree, cancel commands/subscriptions/mounts, and dispose the host.
pub fn dispose(root: MountedRoot(msg)) -> Nil {
  root.dispose()
}

/// Register a callback invoked once SSR hydration adoption completes (or immediately if already adopted).
pub fn on_adopted(root: MountedRoot(msg), cb: fn() -> Nil) -> Nil {
  root.on_adopted(cb)
}

/// Return `True` once mount or SSR hydration adoption has settled.
pub fn is_adopted(root: MountedRoot(msg)) -> Bool {
  root.is_adopted()
}

/// Return the currently resolved document head.
pub fn head(root: MountedRoot(msg)) -> ResolvedHead {
  root.get_head()
}

/// Returns `True` for the 5 controlled HTML properties tracked by `BrowserHost` and `TestHost`.
pub fn is_controlled_prop(name: String) -> Bool {
  case name {
    "value" | "checked" | "selected" | "open" | "popoverOpen" -> True
    _ -> False
  }
}

/// Returns `True` for attribute names whose values must be sanitized against `javascript:`/`vbscript:` URLs.
pub fn is_blocked_url_attr(name: String) -> Bool {
  case name {
    "href"
    | "src"
    | "action"
    | "formaction"
    | "xlink:href"
    | "data"
    | "to"
    | "from"
    | "by"
    | "values" -> True
    _ -> False
  }
}
