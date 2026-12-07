@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/result
@target(javascript)
import lui/codec
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/html/hydrate.{type HydrateOptions}
@target(javascript)
import lui/internal/ffi.{type Ref}
@target(javascript)
import lui/internal/runtime
@target(javascript)
import lui/renderer.{
  type Host, type HydrationHost, type LogEntry, type MountOptions,
  type MountedRoot, type PendingCommandInfo, type TreeSnapshot,
}
@target(javascript)
import lui/testing/test_host.{type FireResult, type TestNode, type TestTree}
@target(javascript)
import lui/view.{type EventPayload, EmptyPayload, InputPayload, SubmitPayload}

@target(javascript)
/// Live multi-component integration test driver running a component tree on
/// the in-memory `TestHost` with synchronous flushing and DOM queries.
pub opaque type Play(props, model, msg, event) {
  Play(
    mounted: MountedRoot(msg),
    tree: TestTree,
    last_fire: Ref(Option(FireResult)),
  )
}

// --- Mounting, Hydration & Lifecycle ---

@target(javascript)
/// Mount `comp` with `props` onto a fresh in-memory `TestHost` using default
/// `MountOptions`, and synchronously flush initial renders.
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
) -> Play(props, model, msg, event) {
  mount_with(comp, props, renderer.default_mount_options())
}

@target(javascript)
/// Mount `comp` with `props` and custom `MountOptions` onto a fresh `TestHost`,
/// and synchronously flush initial renders.
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> Play(props, model, msg, event) {
  let #(host, tree) = test_host.make_test_host()
  let mounted = runtime.mount_root_logged(host, tree.root, comp, props, opts)
  renderer.flush_sync(mounted)
  Play(mounted: mounted, tree: tree, last_fire: ffi.new_ref(None))
}

@target(javascript)
/// Mount `comp` with `props`, custom `MountOptions`, and a custom flush
/// `schedule` override for deterministic flush-coalescing tests without eagerly
/// draining scheduled follow-up work.
pub fn mount_with_schedule(
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  schedule: fn(fn() -> Nil) -> Nil,
) -> Play(props, model, msg, event) {
  let #(host, tree) = test_host.make_test_host_with_schedule(schedule)
  let mounted = runtime.mount_root_logged(host, tree.root, comp, props, opts)
  Play(mounted: mounted, tree: tree, last_fire: ffi.new_ref(None))
}

@target(javascript)
/// Mount `comp` with `props` using default `MountOptions`, pass the live `Play`
/// driver to `run`, and guarantee idempotent disposal even if `run` throws.
pub fn with_mounted(
  comp: Component(props, model, msg, event),
  props: props,
  run: fn(Play(props, model, msg, event)) -> a,
) -> a {
  with_mounted_options(comp, props, renderer.default_mount_options(), run)
}

@target(javascript)
/// Mount `comp` with `props` and custom `MountOptions`, pass the live `Play`
/// driver to `run`, and guarantee idempotent disposal even if `run` throws.
pub fn with_mounted_options(
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  run: fn(Play(props, model, msg, event)) -> a,
) -> a {
  let p = mount_with(comp, props, opts)
  ffi.try_finally(fn() { run(p) }, fn() { dispose(p) })
}

@target(javascript)
/// Mount `comp` with `props` and custom `MountOptions` onto a caller-created
/// `(Host(TestNode), TestTree)` pair without eagerly draining scheduled work.
pub fn mount_on_host(
  host: Host(TestNode),
  tree: TestTree,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> Play(props, model, msg, event) {
  let mounted = runtime.mount_root_logged(host, tree.root, comp, props, opts)
  Play(mounted: mounted, tree: tree, last_fire: ffi.new_ref(None))
}

@target(javascript)
/// Hydrate `comp` onto a caller-seeded `TestTree` via a `HydrationHost(TestNode)`.
/// Enables test-only event/lifecycle recording so `emitted(p)` and `log(p)` work on hydrated roots.
pub fn hydrate(
  host: HydrationHost(TestNode),
  tree: TestTree,
  comp: Component(props, model, msg, event),
  props: props,
  opts: HydrateOptions,
) -> Play(props, model, msg, event) {
  let mounted =
    hydrate.hydrate_on_host_logged(host, tree.root, comp, props, opts)
  renderer.flush_sync(mounted)
  Play(mounted: mounted, tree: tree, last_fire: ffi.new_ref(None))
}

@target(javascript)
/// Unmount the live component tree, cancel active commands/subscriptions/mounts,
/// and dispose the underlying `TestHost`.
pub fn dispose(p: Play(props, model, msg, event)) -> Nil {
  renderer.dispose(p.mounted)
}

// --- Message Dispatch, Props & Flushing ---

@target(javascript)
/// Dispatch `msg` to the mounted root component and synchronously flush pending renders.
pub fn send(p: Play(props, model, msg, event), msg: msg) -> Nil {
  renderer.send(p.mounted, msg)
  renderer.flush_sync(p.mounted)
}

@target(javascript)
/// Dispatch `msg` to the mounted root component without flushing immediately
/// (call `flush(p)` afterward to settle batched updates).
pub fn send_async(p: Play(props, model, msg, event), msg: msg) -> Nil {
  renderer.send(p.mounted, msg)
}

@target(javascript)
/// Synchronously flush all pending dirty renders and host commits.
pub fn flush(p: Play(props, model, msg, event)) -> Nil {
  renderer.flush_sync(p.mounted)
}

@target(javascript)
/// Update the mounted root component's `props` and synchronously flush.
pub fn set_props(p: Play(props, model, msg, event), next_props: props) -> Nil {
  runtime.set_root_props(p.mounted, next_props)
  renderer.flush_sync(p.mounted)
}

// --- DOM Event Interactions ---

@target(javascript)
/// Fire `"click"` on `node` (bubbling up its parent chain), synchronously flush,
/// and return `True` if any listener handled the click.
pub fn click_node(p: Play(props, model, msg, event), node: TestNode) -> Bool {
  fire_node(p, node, "click", EmptyPayload)
}

@target(javascript)
/// Find the element with `id == id`, click it, synchronously flush, and return
/// `Ok(handled)` or `Error(reason)` if no matching element exists.
pub fn click_by_id(
  p: Play(props, model, msg, event),
  id: String,
) -> Result(Bool, String) {
  case test_host.query_by_id(p.tree.root, id) {
    Some(node) -> Ok(click_node(p, node))
    None -> Error("No element found with id: " <> id)
  }
}

@target(javascript)
/// Find the innermost element matching `text`, click it (bubbling up its parent chain),
/// synchronously flush, and return `Ok(handled)` or `Error(reason)` if not found.
pub fn click_by_text(
  p: Play(props, model, msg, event),
  text: String,
) -> Result(Bool, String) {
  case test_host.query_by_text(p.tree.root, text) {
    Some(node) -> Ok(click_node(p, node))
    None -> Error("No element found with text: " <> text)
  }
}

@target(javascript)
/// Find the first element with attribute `name == value`, click it, and synchronously flush.
pub fn click_by_attr(
  p: Play(props, model, msg, event),
  name: String,
  value: String,
) -> Result(Bool, String) {
  case test_host.query_by_attr(p.tree.root, name, value) {
    Some(node) -> Ok(click_node(p, node))
    None -> Error("No element found with " <> name <> "=" <> value)
  }
}

@target(javascript)
/// Fire `(event_name, payload)` on `node`, synchronously flush, and return `True` if handled.
pub fn fire_node(
  p: Play(props, model, msg, event),
  node: TestNode,
  event_name: String,
  payload: EventPayload,
) -> Bool {
  let result = test_host.fire_event_detailed(node, event_name, payload)
  ffi.set_ref(p.last_fire, Some(result))
  renderer.flush_sync(p.mounted)
  result.handled
}

@target(javascript)
/// Find the element with `id == id`, fire `(event_name, payload)`, and synchronously flush.
pub fn fire_by_id(
  p: Play(props, model, msg, event),
  id: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Bool, String) {
  case test_host.query_by_id(p.tree.root, id) {
    Some(node) -> Ok(fire_node(p, node, event_name, payload))
    None -> Error("No element found with id: " <> id)
  }
}

@target(javascript)
/// Find the innermost element matching `text`, fire `(event_name, payload)`, and synchronously flush.
pub fn fire_by_text(
  p: Play(props, model, msg, event),
  text: String,
  event_name: String,
  payload: EventPayload,
) -> Result(Bool, String) {
  case test_host.query_by_text(p.tree.root, text) {
    Some(node) -> Ok(fire_node(p, node, event_name, payload))
    None -> Error("No element found with text: " <> text)
  }
}

@target(javascript)
/// Dispatch an `"input"` event with `value` on the element matching `id`, and synchronously flush.
pub fn input_by_id(
  p: Play(props, model, msg, event),
  id: String,
  value: String,
) -> Result(Bool, String) {
  let payload =
    InputPayload(
      value: value,
      data: None,
      input_type: "insertText",
      is_composing: False,
    )
  fire_by_id(p, id, "input", payload)
}

@target(javascript)
/// Dispatch a `"submit"` event with form `values` on the element matching `id`, and synchronously flush.
pub fn submit_by_id(
  p: Play(props, model, msg, event),
  id: String,
  values: List(#(String, String)),
) -> Result(Bool, String) {
  let payload =
    SubmitPayload(submitter_name: None, submitter_value: None, values: values)
  fire_by_id(p, id, "submit", payload)
}

@target(javascript)
/// Return the detailed `FireResult` from the most recent event fired via `Play`.
pub fn last_fire_result(
  p: Play(props, model, msg, event),
) -> Option(FireResult) {
  ffi.get_ref(p.last_fire)
}

// --- Inspection & DOM Queries ---

@target(javascript)
/// Serialize the rendered `TestHost` DOM tree to an HTML string.
pub fn html(p: Play(props, model, msg, event)) -> String {
  test_host.to_html(p.tree.root)
}

@target(javascript)
/// Return the concatenated plain text content of the rendered DOM tree.
pub fn text(p: Play(props, model, msg, event)) -> String {
  test_host.text_content(p.tree.root)
}

@target(javascript)
/// Return the currently resolved document head.
pub fn head(p: Play(props, model, msg, event)) -> ResolvedHead {
  renderer.head(p.mounted)
}

@target(javascript)
/// Return the latest `ResolvedHead` explicitly committed to `TestHost.apply_head`.
pub fn host_head(p: Play(props, model, msg, event)) -> ResolvedHead {
  test_host.get_head(p.tree)
}

@target(javascript)
/// Query all rendered `TestNode` elements matching `tag` (case-insensitive) in document order.
pub fn query_tag(
  p: Play(props, model, msg, event),
  tag: String,
) -> List(TestNode) {
  test_host.query_all_by_tag(p.tree.root, tag)
}

@target(javascript)
/// Query all rendered `TestNode` elements containing CSS class token(s) in `class_name`.
pub fn query_class(
  p: Play(props, model, msg, event),
  class_name: String,
) -> List(TestNode) {
  test_host.query_all_by_class(p.tree.root, class_name)
}

@target(javascript)
/// Query the first rendered `TestNode` with `id == id`.
pub fn query_by_id(
  p: Play(props, model, msg, event),
  id: String,
) -> Option(TestNode) {
  test_host.query_by_id(p.tree.root, id)
}

@target(javascript)
/// Query the first rendered `TestNode` with attribute `name == value`.
pub fn query_by_attr(
  p: Play(props, model, msg, event),
  name: String,
  value: String,
) -> Option(TestNode) {
  test_host.query_by_attr(p.tree.root, name, value)
}

@target(javascript)
/// Query the innermost rendered `TestNode` matching `text`.
pub fn query_by_text(
  p: Play(props, model, msg, event),
  text: String,
) -> Option(TestNode) {
  test_host.query_by_text(p.tree.root, text)
}

@target(javascript)
/// Query the first rendered `TestNode` with `data-testid == test_id`.
pub fn query_by_test_id(
  p: Play(props, model, msg, event),
  test_id: String,
) -> Option(TestNode) {
  test_host.query_by_test_id(p.tree.root, test_id)
}

@target(javascript)
/// Return the root container `TestNode`.
pub fn root_node(p: Play(props, model, msg, event)) -> TestNode {
  p.tree.root
}

@target(javascript)
/// Return the underlying `TestTree`.
pub fn tree(p: Play(props, model, msg, event)) -> TestTree {
  p.tree
}

@target(javascript)
/// Return the number of host commit cycles performed since mount.
pub fn commits(p: Play(props, model, msg, event)) -> Int {
  test_host.commits(p.tree)
}

@target(javascript)
/// Return `True` once hydration adoption has completed on the mounted root.
pub fn is_adopted(p: Play(props, model, msg, event)) -> Bool {
  renderer.is_adopted(p.mounted)
}

@target(javascript)
/// Inspect the current model of the mounted root component.
/// Returns `Error` if the root component failed before its initial model was established.
pub fn model(p: Play(props, model, msg, event)) -> Result(model, String) {
  result.map(runtime.get_root_model(p.mounted), ffi.unsafe_coerce)
}

@target(javascript)
/// Inspect all events emitted by the mounted root component.
pub fn emitted(p: Play(props, model, msg, event)) -> List(event) {
  runtime.get_emitted(p.mounted)
  |> list.map(ffi.unsafe_coerce)
}

@target(javascript)
/// Inspect the runtime diagnostic lifecycle log.
pub fn log(p: Play(props, model, msg, event)) -> List(LogEntry) {
  runtime.get_log(p.mounted)
}

@target(javascript)
/// Inspect all currently pending/in-flight commands across the mounted tree.
pub fn pending_commands(
  p: Play(props, model, msg, event),
) -> List(PendingCommandInfo) {
  runtime.get_pending_commands(p.mounted)
}

@target(javascript)
/// Capture a serializable `TreeSnapshot` of the live mounted tree.
pub fn snapshot(p: Play(props, model, msg, event)) -> TreeSnapshot {
  runtime.snapshot_tree(p.mounted, fn(c, v) { codec.to_json(c, v) })
}

@target(javascript)
/// Return the underlying `MountedRoot(msg)` handle.
pub fn mounted(p: Play(props, model, msg, event)) -> MountedRoot(msg) {
  p.mounted
}

@internal
pub type JsOnlyTarget
