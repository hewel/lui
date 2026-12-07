@target(javascript)
import gleam/json.{type Json}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/internal/ffi.{type Erased, type MutSet}
@target(javascript)
import lui/internal/policy
@target(javascript)
import lui/step.{type ListAction}
@target(javascript)
import lui/view.{
  type Attr, type EventOptions, type EventPayload, type Node,
  type PreventDefault, type PropValue,
}

@target(javascript)
/// Host DOM/virtual node category (used by hydration cursor and test assertions).
pub type NodeType {
  ElementNode
  TextNode
  CommentNode
  OtherNode
}

@target(javascript)
/// Result returned from a host event dispatch callback back to the host driver
/// (e.g. `BrowserHost` applies `PreventOnHandled` and `capture_pointer` only when `handled == True`).
pub type EventDispatchResult {
  EventDispatchResult(
    handled: Bool,
    prevent_default: PreventDefault,
    capture_pointer: Bool,
  )
}

@target(javascript)
/// Delegated per-element event record attached via `Host.set_event_record`
/// (enables O(1) Symbol-expando capture delegation on `BrowserHost` with zero listener churn).
pub type HostEventRecord {
  HostEventRecord(
    event_names: List(String),
    dispatch: fn(String, EventPayload) -> EventDispatchResult,
    options_for: fn(String) -> Option(EventOptions),
  )
}

@target(javascript)
/// Host-agnostic renderer interface implemented by `BrowserHost`, `TestHost`,
/// and custom render hosts.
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

@target(javascript)
/// Host-parameterized hydration capabilities paired with a `Host(h)` (used by
/// `hydrate.hydrate_on_host` and `lui/testing/play.hydrate`).
pub type HydrationHost(h) {
  HydrationHost(
    host: Host(h),
    is_svg_element: fn(h) -> Bool,
    get_attr: fn(h, String) -> Option(String),
    capture_dirty_control: fn(h, String) -> Nil,
    reconcile_adopted_attrs: fn(h, String, List(Attr), List(#(String, String))) ->
      Nil,
  )
}

@target(javascript)
/// Configuration options passed to `browser_host.mount_with` and `hydrate` entrypoints.
pub opaque type MountOptions {
  MountOptions(
    root_key: String,
    features: List(#(String, Erased)),
    on_invalidate: Option(fn(List(String)) -> Nil),
    on_list_action: Option(fn(ListAction) -> Nil),
    on_error: Option(fn(String, String, String) -> Nil),
    root_fallback: Option(fn(String) -> Node(Erased)),
    is_server: Bool,
    deferred_paths: Option(MutSet(String)),
    on_head_change: Option(fn(ResolvedHead) -> Nil),
  )
}

@target(javascript)
/// Handle to a live mounted application root.
pub opaque type MountedRoot(msg) {
  MountedRoot(
    send: fn(msg) -> Nil,
    flush_sync: fn() -> Nil,
    dispose: fn() -> Nil,
    on_adopted: fn(fn() -> Nil) -> Nil,
    is_adopted: fn() -> Bool,
    get_head: fn() -> ResolvedHead,
    internal_tree: Erased,
  )
}

@target(javascript)
/// Serializable structural snapshot of a rendered tree (produced by `runtime.snapshot_tree`).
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
    encoded_state: Option(Json),
    children: List(SnapshotNode),
  )
  SnapFragment(children: List(SnapshotNode))
  SnapEmpty
}

@target(javascript)
/// Full tree snapshot returned by `runtime.snapshot_tree`.
pub type TreeSnapshot {
  TreeSnapshot(
    root_path: String,
    root_key: String,
    root_node: SnapshotNode,
    head: ResolvedHead,
    states: List(#(String, Json)),
    deferred: List(String),
    kept: List(#(String, List(#(String, Json)))),
  )
}

@target(javascript)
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

@target(javascript)
/// Single entry recorded in a runtime instance log.
pub type LogEntry {
  LogEntry(seq: Int, path: String, kind: LogKind, detail: String)
}

@target(javascript)
/// Summary of an in-flight or queued command inspected by `TestHost`.
pub type PendingCommandInfo {
  PendingCommandInfo(
    path: String,
    name: String,
    group: Option(String),
    status: String,
  )
}

@target(javascript)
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
    deferred_paths: None,
    on_head_change: None,
  )
}

@target(javascript)
/// Set the canonical root component key used for SSR/hydration path stability.
pub fn with_root_key(opts: MountOptions, root_key: String) -> MountOptions {
  MountOptions(..opts, root_key: root_key)
}

@target(javascript)
/// Attach a runtime error callback receiving `(path, phase, message)`.
pub fn with_on_error(
  opts: MountOptions,
  on_error: fn(String, String, String) -> Nil,
) -> MountOptions {
  MountOptions(..opts, on_error: Some(on_error))
}

@target(javascript)
/// Attach a callback invoked when components emit pagination `ListAction`s.
pub fn with_on_list_action(
  opts: MountOptions,
  on_list_action: fn(ListAction) -> Nil,
) -> MountOptions {
  MountOptions(..opts, on_list_action: Some(on_list_action))
}

@target(javascript)
/// Attach a callback invoked whenever the resolved document `ResolvedHead` changes.
pub fn with_on_head_change(
  opts: MountOptions,
  on_head_change: fn(ResolvedHead) -> Nil,
) -> MountOptions {
  MountOptions(..opts, on_head_change: Some(on_head_change))
}

@target(javascript)
/// Compose an invalidation callback onto `opts`, invoking `on_invalidate` before
/// any previously registered callback.
pub fn add_on_invalidate(
  opts: MountOptions,
  on_invalidate: fn(List(String)) -> Nil,
) -> MountOptions {
  let next = case opts.on_invalidate {
    None -> on_invalidate
    Some(previous) -> fn(keys) {
      on_invalidate(keys)
      previous(keys)
    }
  }
  MountOptions(..opts, on_invalidate: Some(next))
}

@target(javascript)
/// Package-internal feature map setter (replaces any prior entry for `feature_id`).
@internal
pub fn put_feature(
  opts: MountOptions,
  feature_id: String,
  comp: Erased,
) -> MountOptions {
  let #(found, rev) =
    list.fold(opts.features, #(False, []), fn(acc, entry) {
      case entry.0 == feature_id {
        True -> #(True, [#(feature_id, comp), ..acc.1])
        False -> #(acc.0, [entry, ..acc.1])
      }
    })
  let next_features = case found {
    True -> list.reverse(rev)
    False -> list.reverse([#(feature_id, comp), ..rev])
  }
  MountOptions(..opts, features: next_features)
}

@target(javascript)
@internal
pub fn with_server_mode(opts: MountOptions, is_server: Bool) -> MountOptions {
  MountOptions(..opts, is_server: is_server)
}

@target(javascript)
@internal
pub fn with_deferred_paths(
  opts: MountOptions,
  deferred_paths: Option(MutSet(String)),
) -> MountOptions {
  MountOptions(..opts, deferred_paths: deferred_paths)
}

@target(javascript)
@internal
pub fn with_root_fallback(
  opts: MountOptions,
  fallback: Option(fn(String) -> Node(Erased)),
) -> MountOptions {
  MountOptions(..opts, root_fallback: fallback)
}

@target(javascript)
@internal
pub fn mount_root_key(opts: MountOptions) -> String {
  opts.root_key
}

@target(javascript)
@internal
pub fn mount_features(opts: MountOptions) -> List(#(String, Erased)) {
  opts.features
}

@target(javascript)
@internal
pub fn mount_on_invalidate(
  opts: MountOptions,
) -> Option(fn(List(String)) -> Nil) {
  opts.on_invalidate
}

@target(javascript)
@internal
pub fn mount_on_list_action(
  opts: MountOptions,
) -> Option(fn(ListAction) -> Nil) {
  opts.on_list_action
}

@target(javascript)
@internal
pub fn mount_on_error(
  opts: MountOptions,
) -> Option(fn(String, String, String) -> Nil) {
  opts.on_error
}

@target(javascript)
@internal
pub fn mount_root_fallback(
  opts: MountOptions,
) -> Option(fn(String) -> Node(Erased)) {
  opts.root_fallback
}

@target(javascript)
@internal
pub fn mount_is_server(opts: MountOptions) -> Bool {
  opts.is_server
}

@target(javascript)
@internal
pub fn mount_deferred_paths(opts: MountOptions) -> Option(MutSet(String)) {
  opts.deferred_paths
}

@target(javascript)
@internal
pub fn mount_on_head_change(
  opts: MountOptions,
) -> Option(fn(ResolvedHead) -> Nil) {
  opts.on_head_change
}

@target(javascript)
/// Package-internal `MountedRoot` constructor used by `lui/internal/runtime`.
@internal
pub fn make_mounted_root(
  send: fn(msg) -> Nil,
  flush_sync: fn() -> Nil,
  dispose: fn() -> Nil,
  on_adopted: fn(fn() -> Nil) -> Nil,
  is_adopted: fn() -> Bool,
  get_head: fn() -> ResolvedHead,
  internal_tree: Erased,
) -> MountedRoot(msg) {
  MountedRoot(
    send: send,
    flush_sync: flush_sync,
    dispose: dispose,
    on_adopted: on_adopted,
    is_adopted: is_adopted,
    get_head: get_head,
    internal_tree: internal_tree,
  )
}

@target(javascript)
/// Package-internal handle to the underlying runtime tree.
@internal
pub fn mounted_root_tree(root: MountedRoot(msg)) -> Erased {
  root.internal_tree
}

@target(javascript)
/// Dispatch a message to the mounted root component.
pub fn send(root: MountedRoot(msg), msg: msg) -> Nil {
  root.send(msg)
}

@target(javascript)
/// Flush all pending dirty renders synchronously.
pub fn flush_sync(root: MountedRoot(msg)) -> Nil {
  root.flush_sync()
}

@target(javascript)
/// Unmount the root component tree, cancel commands/subscriptions/mounts, and dispose the host.
pub fn dispose(root: MountedRoot(msg)) -> Nil {
  root.dispose()
}

@target(javascript)
/// Register a callback invoked once SSR hydration adoption completes (or immediately if already adopted).
pub fn on_adopted(root: MountedRoot(msg), cb: fn() -> Nil) -> Nil {
  root.on_adopted(cb)
}

@target(javascript)
/// Return `True` once mount or SSR hydration adoption has settled.
pub fn is_adopted(root: MountedRoot(msg)) -> Bool {
  root.is_adopted()
}

@target(javascript)
/// Return the currently resolved document head.
pub fn head(root: MountedRoot(msg)) -> ResolvedHead {
  root.get_head()
}

@target(javascript)
/// Returns `True` for the 5 controlled HTML properties tracked by `BrowserHost` and `TestHost`.
pub fn is_controlled_prop(name: String) -> Bool {
  policy.is_controlled_prop(name)
}

@internal
pub type JsOnlyTarget
