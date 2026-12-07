//// Top-level mount-only public facade for **lui**, an idiomatic Gleam UI framework.
////
//// Re-exports the primary types and core/browser-mount entrypoints without pulling
//// SSR (`lui/html/server`), hydration (`lui/html/hydrate`), or JSON codecs (`lui/codec`)
//// into client mount bundles. Import `lui/html/server`, `lui/html/hydrate`, or
//// `lui/codec` directly when using SSR, hydration, or codecs.

import gleam/option.{type Option}
import lui/codec
import lui/command
import lui/component
import lui/feature
import lui/head
@target(javascript)
import lui/html/browser_host
@target(javascript)
import lui/html/hydrate
import lui/html/server
import lui/mount
import lui/part
import lui/query
@target(javascript)
import lui/renderer
import lui/route
import lui/router
import lui/step
import lui/subscription
import lui/view

// --- Core Type Aliases (Type-Only: Zero Runtime Bundle Cost) ---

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

pub type Observer =
  component.Observer

pub type Codec(a) =
  codec.Codec(a)

pub type CodecPhase =
  codec.CodecPhase

pub type CodecDiagnostic =
  codec.CodecDiagnostic

pub type Step(model, msg, event) =
  step.Step(model, msg, event)

pub type ReadKey(value) =
  step.ReadKey(value)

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

pub type PartBuilder(msg) =
  part.PartBuilder(msg)

pub type HeadEntry =
  head.HeadEntry

pub type ResolvedHead =
  head.ResolvedHead

pub type HeadMarkup =
  server.HeadMarkup

@target(javascript)
pub type MountedRoot(msg) =
  renderer.MountedRoot(msg)

@target(javascript)
pub type MountOptions =
  renderer.MountOptions

@target(javascript)
pub type DomNode =
  browser_host.DomNode

pub type ServerOptions =
  server.ServerOptions

pub type SsrResult =
  server.SsrResult

@target(javascript)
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

/// Define reusable host-neutral `Logic` (`init` + context-aware `update`).
pub fn logic(
  name name: String,
  init init: fn(props) -> Step(model, msg, event),
  update update: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
) -> Logic(props, model, msg, event) {
  component.logic(name: name, init: init, update: update)
}

/// Create a headless behavior component producing typed `parts`.
pub fn new_headless(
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

/// Create a fresh read-only `ReadKey` for ancestor-to-descendant shared state.
pub fn read_key(name: String) -> ReadKey(value) {
  step.read_key(name)
}

/// Create a fresh bidirectional `SharedKey` for ancestor-to-descendant shared state and `send`.
pub fn shared_key(name: String) -> SharedKey(value, owner_msg) {
  step.shared_key(name)
}

/// Project a `SharedKey` to its read-only `ReadKey` capability.
pub fn to_read_key(key: SharedKey(value, owner_msg)) -> ReadKey(value) {
  step.to_read_key(key)
}

// --- Step Transitions ---

/// Return a `Step` keeping `model` with no commands or events.
pub fn stay(model: model) -> Step(model, msg, event) {
  step.stay(model)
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

/// Create `ChildOptions` with reconciliation `key`.
pub fn child_options(key: String) -> ChildOptions(parent_msg, child_event) {
  component.child_options(key)
}

/// Create `HeadlessOptions` with reconciliation `key`.
pub fn headless_options(
  key: String,
) -> HeadlessOptions(parent_msg, child_event) {
  component.headless_options(key)
}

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

/// Mount a child `Component` with `ChildOptions`.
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
  component.headless_child(comp, key, props, on_emit, render)
}

/// Mount a `HeadlessComponent` that emits no events (`event = Nil`).
pub fn headless_child_plain(
  comp: HeadlessComponent(props, model, msg, Nil, parts),
  key: String,
  props: props,
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.headless_child_plain(comp, key, props, render)
}

/// Mount a `HeadlessComponent` with `HeadlessOptions`.
pub fn headless_child_with(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
  opts: HeadlessOptions(parent_msg, event),
  render: fn(parts) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.headless_child_with(comp, props, opts, render)
}

/// Mount a child `Component` wrapped in a type-safe `KeepAlive`.
pub fn keep_alive_child(
  comp: Component(props, model, msg, event),
  key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  component.keep_alive_child(comp, key, props, on_emit, keep)
}

/// Mount a plain child `Component` wrapped in a type-safe `KeepAlive`.
pub fn keep_alive_child_plain(
  comp: Component(props, model, msg, Nil),
  key: String,
  props: props,
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  component.keep_alive_child_plain(comp, key, props, keep)
}

/// Mount a child `Component` with `ChildOptions` wrapped in a type-safe `KeepAlive`.
pub fn keep_alive_child_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  keep: fn(model, props) -> Bool,
) -> Node(parent_msg) {
  component.keep_alive_child_with(comp, props, opts, keep)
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

/// Mount an async `LazyComponent` that emits no events (`event = Nil`).
pub fn lazy_child_plain(
  lazy_comp: LazyComponent(props, model, msg, Nil),
  key: String,
  props: props,
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  component.lazy_child_plain(lazy_comp, key, props, loading, fallback)
}

/// Mount an async `LazyComponent` with `ChildOptions` (using `with_loading` for loading view).
pub fn lazy_child_with(
  lazy_comp: LazyComponent(props, model, msg, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  component.lazy_child_with(lazy_comp, props, opts)
}

// --- Browser Mounting ---

@target(javascript)
/// Default `MountOptions` for mounting a root component.
pub fn default_mount_options() -> MountOptions {
  renderer.default_mount_options()
}

@target(javascript)
/// Mount `comp` with `props` into a browser DOM `container`.
pub fn mount(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
) -> MountedRoot(msg) {
  browser_host.mount(comp, props, container)
}

@target(javascript)
/// Mount `comp` with `props` into `container` using explicit `MountOptions`.
pub fn mount_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: MountOptions,
) -> MountedRoot(msg) {
  browser_host.mount_with(comp, props, container, opts)
}

@target(javascript)
/// Look up an element by `element_id` and mount `comp` into it.
pub fn mount_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_by_id(comp, props, element_id)
}

@target(javascript)
/// Look up an element by `element_id` and mount `comp` with explicit `MountOptions`.
pub fn mount_by_id_with(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_by_id_with(comp, props, element_id, opts)
}

@target(javascript)
/// Look up an element by CSS `selector` and mount `comp` into it.
pub fn mount_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_selector(comp, props, selector)
}

@target(javascript)
/// Look up an element by CSS `selector` and mount `comp` with explicit `MountOptions`.
pub fn mount_selector_with(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  opts: MountOptions,
) -> Result(MountedRoot(msg), String) {
  browser_host.mount_selector_with(comp, props, selector, opts)
}

// --- MountedRoot Lifecycle ---

@target(javascript)
/// Dispatch `msg` into a live `MountedRoot`.
pub fn dispatch(root: MountedRoot(msg), msg: msg) -> Nil {
  renderer.send(root, msg)
}

@target(javascript)
/// Synchronously flush all pending dirty renders and host commits.
pub fn flush_sync(root: MountedRoot(msg)) -> Nil {
  renderer.flush_sync(root)
}

@target(javascript)
/// Unmount a live `MountedRoot`, releasing commands, subscriptions, mounts, and host resources.
pub fn dispose(root: MountedRoot(msg)) -> Nil {
  renderer.dispose(root)
}

@target(javascript)
/// Register a callback invoked once initial hydration and all deferred SSR paths settle.
pub fn on_adopted(root: MountedRoot(msg), callback: fn() -> Nil) -> Nil {
  renderer.on_adopted(root, callback)
}

@target(javascript)
/// Return `True` if initial mount/hydration and all deferred SSR paths have settled.
pub fn is_adopted(root: MountedRoot(msg)) -> Bool {
  renderer.is_adopted(root)
}

@target(javascript)
/// Return the currently resolved document head of `root`.
pub fn current_head(root: MountedRoot(msg)) -> ResolvedHead {
  renderer.head(root)
}
