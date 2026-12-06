//// Top-level public facade for **lui**, an idiomatic Gleam UI framework.
////
//// Re-exports the primary types and entrypoints across components, state transitions,
//// browser mounting, server-side rendering (SSR), client hydration, features,
//// routing, and queries without exposing internal FFI details.

import gleam/option.{type Option}
import lui/command
import lui/component
import lui/feature
import lui/head
import lui/html/browser_host
import lui/html/hydrate
import lui/html/server
import lui/mount
import lui/query
import lui/renderer
import lui/route
import lui/router
import lui/step
import lui/subscription
import lui/view

// --- Core Type Aliases ---

pub type Component(props, model, msg, event) =
  component.Component(props, model, msg, event)

pub type Logic(props, model, msg, event) =
  component.Logic(props, model, msg, event)

pub type HeadlessComponent(props, model, msg, event, parts) =
  component.HeadlessComponent(props, model, msg, event, parts)

pub type LazyComponent(props, model, msg, event) =
  component.LazyComponent(props, model, msg, event)

pub type ChildOptions(parent_msg, child_event) =
  component.ChildOptions(parent_msg, child_event)

pub type HeadlessOptions(parent_msg, child_event) =
  component.HeadlessOptions(parent_msg, child_event)

pub type UpdateContext(props) =
  component.UpdateContext(props)

pub type PartContext(msg) =
  component.PartContext(msg)

pub type StateCodec(model) =
  component.StateCodec(model)

pub type Step(model, msg, event) =
  step.Step(model, msg, event)

pub type SharedKey(value, owner_msg) =
  step.SharedKey(value, owner_msg)

pub type Command(msg) =
  command.Command(msg)

pub type Subscription(msg) =
  subscription.Subscription(msg)

pub type Mount(msg) =
  mount.Mount(msg)

pub type Node(msg) =
  view.Node(msg)

pub type ViewContext(msg) =
  view.ViewContext(msg)

pub type Part =
  view.Part

pub type HeadEntry =
  head.HeadEntry

pub type ResolvedHead =
  head.ResolvedHead

pub type MountedRoot(msg) =
  renderer.MountedRoot(msg)

pub type MountOptions =
  renderer.MountOptions

pub type DomNode =
  browser_host.DomNode

pub type ServerOptions =
  server.ServerOptions

pub type SsrResult =
  server.SsrResult

pub type HydrateOptions =
  hydrate.HydrateOptions

pub type FeatureKey(props, event) =
  feature.FeatureKey(props, event)

pub type FeatureRegistry =
  feature.FeatureRegistry

pub type Route(a) =
  route.Route(a)

pub type Router(a) =
  router.Router(a)

pub type Location(a) =
  router.Location(a)

pub type AsyncResult(a, e) =
  query.AsyncResult(a, e)

pub type QueryClient =
  query.QueryClient

// --- Component & Logic Builders ---

/// Create a mountable `Component` with `init`, `update`, and `view`.
pub fn component(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  view view: fn(ViewContext(msg), model, props) -> Node(msg),
) -> Component(props, model, msg, event) {
  component.new(name: name, init: init, update: update, view: view)
}

/// Create a prop-less, event-less standalone `Component`.
pub fn simple(
  name name: String,
  init init: fn() -> Step(model, msg, Nil),
  update update: fn(model, msg) -> Step(model, msg, Nil),
  view view: fn(ViewContext(msg), model) -> Node(msg),
) -> Component(Nil, model, msg, Nil) {
  component.simple(name: name, init: init, update: update, view: view)
}

/// Define reusable host-neutral `Logic` (`init` + `update`).
pub fn logic(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
) -> Logic(props, model, msg, event) {
  component.logic(name: name, init: init, update: update)
}

/// Create a headless behavior component producing typed `parts`.
pub fn headless(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(model, msg, props) -> Step(model, msg, event),
  parts parts: fn(PartContext(msg), model, props) -> parts,
) -> HeadlessComponent(props, model, msg, event, parts) {
  component.new_headless(name: name, init: init, update: update, parts: parts)
}

/// Create a deduplicated async code-split `LazyComponent` handle.
pub fn lazy_load(
  name: String,
  loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) ->
    Nil,
) -> LazyComponent(props, model, msg, event) {
  component.lazy_load(name, loader)
}

/// Create a typed `SharedKey` for ancestor-to-descendant shared state and `send`.
pub fn shared_key(id: String) -> SharedKey(value, owner_msg) {
  step.shared_key(id)
}

// --- Step Transitions ---

/// Return a `Step` keeping `model` with no commands or events.
pub fn stay(model: model) -> Step(model, msg, event) {
  step.stay(model)
}

/// Return a `Step` transitioning to `model` with no commands or events.
pub fn set(model: model) -> Step(model, msg, event) {
  step.set(model)
}

/// Transform `model` with `f` and wrap the result in a `Step`.
pub fn evolve(model: model, f: fn(model) -> model) -> Step(model, msg, event) {
  step.evolve(model, f)
}

/// Attach a `Command(msg)` to a `Step`.
pub fn run(
  s: Step(model, msg, event),
  cmd: Command(msg),
) -> Step(model, msg, event) {
  step.run(s, cmd)
}

/// Emit an `event` to the parent component from a `Step`.
pub fn emit(
  s: Step(model, msg, event),
  event: event,
) -> Step(model, msg, event) {
  step.emit(s, event)
}

/// Send `owner_msg` up to the nearest enclosing owner sharing `key`.
pub fn send(
  s: Step(model, msg, event),
  key: SharedKey(value, owner_msg),
  owner_msg: owner_msg,
) -> Step(model, msg, event) {
  step.send(s, key, owner_msg)
}

// --- Component Composition ---

/// Mount a child `Component` with `key`, `props`, and `on_emit` callback.
pub fn child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
) -> Node(parent_msg) {
  component.child(comp, key, props, on_emit)
}

/// Mount a child `Component` that emits no events (`event = Nil`).
pub fn child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
) -> Node(parent_msg) {
  component.child_plain(comp, key, props)
}

/// Mount a child `Component` with full `ChildOptions` (`slots`, `fallback`, `on_failure`).
pub fn child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  component.child_with(comp, props, opts)
}

/// Mount a `HeadlessComponent`, passing its typed `parts` to `render`.
pub fn headless_child(
  comp: HeadlessComponent(props, model, msg, event, parts),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.headless(comp, key, props, on_emit, render)
}

/// Mount a `HeadlessComponent` that emits no events (`event = Nil`).
pub fn headless_plain(
  comp: HeadlessComponent(props, model, msg, Nil, parts),
  key: String,
  props: props,
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.headless_plain(comp, key, props, render)
}

/// Mount a `HeadlessComponent` with full `HeadlessOptions`.
pub fn headless_with(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
  opts: HeadlessOptions(parent_msg, event),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.headless_with(comp, props, opts, render)
}

/// Mount an async `LazyComponent` with explicit loading and error fallbacks.
pub fn lazy_child(
  lazy_comp: LazyComponent(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.lazy_child(lazy_comp, key, props, on_emit, loading, fallback)
}

/// Mount an async `LazyComponent` with full `ChildOptions` and loading fallback.
pub fn lazy_child_with(
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  loading: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  component.lazy_child_with(lazy_comp, props, opts, loading)
}

// --- Browser Mounting ---

/// Default `MountOptions` for mounting a root component.
pub fn default_mount_options() -> MountOptions {
  renderer.default_mount_options()
}

/// Mount `comp` with `props` into a browser DOM `container`.
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
) -> MountedRoot(msg) {
  browser_host.mount(comp, props, container)
}

/// Mount `comp` with `props` into `container` using explicit `MountOptions`.
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: MountOptions,
) -> MountedRoot(msg) {
  browser_host.mount_with(comp, props, container, opts)
}

/// Look up an element by `element_id` and mount `comp` into it.
pub fn mount_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_by_id(comp, props, element_id)
}

/// Look up an element by `element_id` and mount `comp` with explicit `MountOptions`.
pub fn mount_by_id_with(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_by_id_with(comp, props, element_id, opts)
}

/// Look up an element by CSS `selector` and mount `comp` into it.
pub fn mount_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_selector(comp, props, selector)
}

/// Look up an element by CSS `selector` and mount `comp` with explicit `MountOptions`.
pub fn mount_selector_with(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_selector_with(comp, props, selector, opts)
}

// --- Server-Side Rendering (SSR) & Client Hydration ---

/// Default `ServerOptions` for SSR rendering.
pub fn default_server_options() -> ServerOptions {
  server.default_options()
}

/// Render `comp` with `props` to HTML, serialized state JSON, and folded `ResolvedHead`.
pub fn render_to_html(
  comp: Component(props, model, msg, event),
  props: props,
) -> SsrResult {
  server.render_to_html(comp, props)
}

/// Render `comp` with `props` and explicit `ServerOptions`.
pub fn render_to_html_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ServerOptions,
) -> SsrResult {
  server.render_to_html_with(comp, props, opts)
}

/// Serialize a `ResolvedHead` into `#(head_html, html_attrs, body_attrs)`.
pub fn render_head_tags(resolved: ResolvedHead) -> #(String, String, String) {
  server.render_head_tags(resolved)
}

/// Default `HydrateOptions` for client hydration.
pub fn default_hydrate_options() -> HydrateOptions {
  hydrate.default_options()
}

/// Hydrate server-rendered DOM inside `container` in-place using `state_json`.
pub fn hydrate(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  state_json: String,
) -> MountedRoot(msg) {
  hydrate.hydrate(comp, props, container, state_json)
}

/// Hydrate server-rendered DOM inside `container` with explicit `HydrateOptions`.
pub fn hydrate_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: HydrateOptions,
) -> MountedRoot(msg) {
  hydrate.hydrate_with(comp, props, container, opts)
}

/// Look up an element by `element_id` and hydrate server-rendered DOM in-place.
pub fn hydrate_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
  state_json: String,
) -> Result(MountedRoot(msg), String) {
  hydrate.hydrate_by_id(comp, props, element_id, state_json)
}

/// Look up an element by CSS `selector` and hydrate server-rendered DOM in-place.
pub fn hydrate_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  state_json: String,
) -> Result(MountedRoot(msg), String) {
  hydrate.hydrate_selector(comp, props, selector, state_json)
}

// --- MountedRoot Lifecycle ---

/// Dispatch `msg` into a live `MountedRoot`.
pub fn dispatch(root: MountedRoot(msg), msg: msg) -> Nil {
  renderer.send(root, msg)
}

/// Synchronously flush all pending dirty renders and host commits.
pub fn flush_sync(root: MountedRoot(msg)) -> Nil {
  renderer.flush_sync(root)
}

/// Unmount a live `MountedRoot`, releasing commands, subscriptions, mounts, and host resources.
pub fn dispose(root: MountedRoot(msg)) -> Nil {
  renderer.dispose(root)
}

/// Register a callback invoked once initial hydration and all deferred SSR paths settle.
pub fn on_adopted(root: MountedRoot(msg), callback: fn() -> Nil) -> Nil {
  renderer.on_adopted(root, callback)
}

/// Return `True` if initial mount/hydration and all deferred SSR paths have settled.
pub fn is_adopted(root: MountedRoot(msg)) -> Bool {
  renderer.is_adopted(root)
}

/// Return the currently resolved document head of `root`.
pub fn current_head(root: MountedRoot(msg)) -> ResolvedHead {
  renderer.head(root)
}
