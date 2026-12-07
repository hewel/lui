import gleam/dict.{type Dict}
import gleam/int
import gleam/option.{type Option, None, Some}
import lui/component.{
  type ChildOptions, type Component, type LazyComponent, type Logic,
}
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/renderer.{type MountOptions}
import lui/step.{type ReadKey}
import lui/view.{type Node, type ViewContext}

/// Typed token identifying a swappable feature component contract (`props`, `event`),
/// ported from `@effect/ui`'s `Feature.ts`.
pub opaque type FeatureKey(props, event) {
  FeatureKey(token: Int, id: String, name: String)
}

type FeatureEntry {
  SyncFeature(token: Int, component: Erased)
  AsyncFeature(token: Int, lazy: Erased)
}

/// Registry mapping `FeatureKey` contracts to concrete synchronous or lazy-loaded
/// component implementations. Inject into a component tree via `shared_key()` / `with_features`.
pub opaque type FeatureRegistry {
  FeatureRegistry(entries: Dict(String, FeatureEntry))
}

// --- FeatureKey Construction & Inspection ---

/// Define a typed `FeatureKey(props, event)` with a stable component path `name`.
pub fn define(name: String) -> FeatureKey(props, event) {
  let uid = ffi.next_uid()
  FeatureKey(
    token: uid,
    id: "feature#" <> int.to_string(uid) <> "/" <> name,
    name: name,
  )
}

/// Return the display/path segment name of a `FeatureKey`.
pub fn name(key: FeatureKey(props, event)) -> String {
  key.name
}

/// Return the runtime registry identifier, unique to this feature definition.
pub fn id(key: FeatureKey(props, event)) -> String {
  key.id
}

// --- FeatureRegistry Construction & Injection ---

/// Create an empty `FeatureRegistry`.
pub fn empty() -> FeatureRegistry {
  FeatureRegistry(entries: dict.new())
}

/// Alias of `empty`.
pub fn new() -> FeatureRegistry {
  empty()
}

@target(javascript)
/// Register a synchronous `Component` implementation for `key` in `registry`.
pub fn provide(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  implementation: Component(props, model, msg, event),
) -> FeatureRegistry {
  let erased_component = ffi.unsafe_coerce(implementation)
  let entry =
    SyncFeature(
      token: ffi.object_identity_token(erased_component),
      component: erased_component,
    )
  FeatureRegistry(entries: dict.insert(
    into: registry.entries,
    for: key.id,
    insert: entry,
  ))
}

@target(erlang)
pub fn provide(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  implementation: Component(props, model, msg, event),
) -> FeatureRegistry {
  let erased_component = ffi.unsafe_coerce(implementation)
  let entry = SyncFeature(token: ffi.next_uid(), component: erased_component)
  FeatureRegistry(entries: dict.insert(
    into: registry.entries,
    for: key.id,
    insert: entry,
  ))
}

/// Register an asynchronous code-split component loader for `key` in `registry`.
///
/// The loader is wrapped in a deduplicated `component.LazyComponent` and renders
/// the caller's `fallback` until the loaded component settles.
pub fn provide_async(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  loader: fn(fn(Component(props, model, msg, event)) -> Nil, fn(String) -> Nil) ->
    Nil,
) -> FeatureRegistry {
  provide_lazy(registry, key, component.lazy_load(key.name, loader))
}

@target(javascript)
/// Register an existing `LazyComponent` implementation for `key` in `registry`.
pub fn provide_lazy(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  implementation: LazyComponent(props, model, msg, event),
) -> FeatureRegistry {
  let erased_lazy = ffi.unsafe_coerce(implementation)
  let entry =
    AsyncFeature(
      token: ffi.object_identity_token(erased_lazy),
      lazy: erased_lazy,
    )
  FeatureRegistry(entries: dict.insert(
    into: registry.entries,
    for: key.id,
    insert: entry,
  ))
}

@target(erlang)
pub fn provide_lazy(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  implementation: LazyComponent(props, model, msg, event),
) -> FeatureRegistry {
  let erased_lazy = ffi.unsafe_coerce(implementation)
  let entry = AsyncFeature(token: ffi.next_uid(), lazy: erased_lazy)
  FeatureRegistry(entries: dict.insert(
    into: registry.entries,
    for: key.id,
    insert: entry,
  ))
}

/// Merge two registries (`overlay` entries take precedence over `base`).
pub fn merge(
  base: FeatureRegistry,
  overlay: FeatureRegistry,
) -> FeatureRegistry {
  FeatureRegistry(entries: dict.merge(into: base.entries, from: overlay.entries))
}

/// Return `True` if `key` has an implementation registered in `registry`.
pub fn has(registry: FeatureRegistry, key: FeatureKey(props, event)) -> Bool {
  dict.has_key(registry.entries, key.id)
}

@target(javascript)
/// Trigger eager preloading if `key` is backed by an async `LazyComponent` in `registry`.
pub fn preload(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
) -> Nil {
  case dict.get(registry.entries, key.id) {
    Ok(AsyncFeature(lazy: raw_lazy, ..)) -> {
      let implementation: LazyComponent(props, Nil, Nil, event) =
        ffi.unsafe_coerce(raw_lazy)
      component.preload(implementation)
    }
    Ok(SyncFeature(..)) | Error(Nil) -> Nil
  }
}

// --- Component Tree Integration ---

@target(javascript)
/// Read-only singleton key for sharing a `FeatureRegistry` down the tree.
pub fn shared_key() -> ReadKey(FeatureRegistry) {
  ffi.feature_registry_key_once(fn() { step.read_key("lui/feature:registry") })
}

@target(erlang)
pub fn shared_key() -> ReadKey(FeatureRegistry) {
  step.reserved_read_key("lui/feature:registry", "lui/feature:registry")
}

/// Provide a static `FeatureRegistry` to descendant components.
pub fn with_features(
  logic: Logic(props, model, msg, event),
  registry: FeatureRegistry,
) -> Logic(props, model, msg, event) {
  component.with_shares_readonly(logic, shared_key(), fn(_, _) { registry })
}

/// Derive the `FeatureRegistry` from the owner's model and props.
pub fn with_dynamic_features(
  logic: Logic(props, model, msg, event),
  compute: fn(model, props) -> FeatureRegistry,
) -> Logic(props, model, msg, event) {
  component.with_shares_readonly(logic, shared_key(), compute)
}

/// Re-render automatically whenever an ancestor swaps feature implementations.
pub fn reads_features(
  logic: Logic(props, model, msg, event),
) -> Logic(props, model, msg, event) {
  component.with_read_optional(logic, shared_key())
}

@target(javascript)
/// Reusable scope-provider component that shares its `FeatureRegistry` props and
/// renders its `"default"` slot.
pub fn provider() -> Component(FeatureRegistry, Nil, Nil, Nil) {
  ffi.feature_provider_once(fn() {
    component.logic(
      name: "FeatureProvider",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, _, _) { step.stay(Nil) },
    )
    |> component.with_shares_readonly(shared_key(), fn(_, registry) { registry })
    |> component.with_view(fn(_, _, _) { view.slot("default") })
  })
}

@target(erlang)
pub fn provider() -> Component(FeatureRegistry, Nil, Nil, Nil) {
  component.logic(
    name: "FeatureProvider",
    init: fn(_) { step.stay(Nil) },
    update: fn(_, _, _) { step.stay(Nil) },
  )
  |> component.with_shares_readonly(shared_key(), fn(_, registry) { registry })
  |> component.with_view(fn(_, _, _) { view.slot("default") })
}

// --- Rendering Features ---

/// Look up `key` in the `FeatureRegistry` shared in `ctx` and render its injected
/// implementation as a mounted child component, or invoke `fallback()` if absent/loading.
pub fn render(
  context: ViewContext(parent_msg),
  key: FeatureKey(props, event),
  child_key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  fallback: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  let options =
    feature_options(child_key, fallback)
    |> component.on_child_event_maybe(on_emit)
  render_with(context, key, props, options)
}

/// Convenience variant of `render` for features that emit no events (`event = Nil`).
pub fn render_plain(
  context: ViewContext(parent_msg),
  key: FeatureKey(props, Nil),
  child_key: String,
  props: props,
  fallback: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  render_with(context, key, props, feature_options(child_key, fallback))
}

/// Render a feature with child options, using their loading view when absent.
pub fn render_with(
  context: ViewContext(parent_msg),
  key: FeatureKey(props, event),
  props: props,
  options: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  case view.read(context, shared_key()) {
    None -> component.loading_or_empty(options)
    Some(registry) -> render_from_registry_with(registry, key, props, options)
  }
}

/// Directly render a feature from an explicit `FeatureRegistry` (useful in tests or custom wiring).
pub fn render_from_registry(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  child_key: String,
  props: props,
  on_emit: Option(fn(event) -> Option(parent_msg)),
  fallback: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  let options = feature_options(child_key, fallback)
  let options = case on_emit {
    None -> options
    Some(map_event) -> component.on_child_event_maybe(options, map_event)
  }
  render_from_registry_with(registry, key, props, options)
}

fn feature_options(
  child_key: String,
  fallback: fn() -> Node(parent_msg),
) -> ChildOptions(parent_msg, event) {
  component.child_options(child_key)
  |> component.with_loading(fallback)
  |> component.with_fallback(fn(_) { fallback() })
}

fn render_from_registry_with(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  props: props,
  options: ChildOptions(parent_msg, event),
) -> Node(parent_msg) {
  case dict.get(registry.entries, key.id) {
    Error(Nil) -> component.loading_or_empty(options)
    Ok(SyncFeature(token, raw_component)) -> {
      let implementation: Component(props, Nil, Nil, event) =
        ffi.unsafe_coerce(raw_component)
      component.provided_child(key.name, token, implementation, props, options)
    }
    Ok(AsyncFeature(token, raw_lazy)) -> {
      let implementation: LazyComponent(props, Nil, Nil, event) =
        ffi.unsafe_coerce(raw_lazy)
      component.provided_lazy_child(
        key.name,
        token,
        implementation,
        props,
        options,
      )
    }
  }
}

// --- MountOptions Integration (for `FeatureChild` runtime resolution) ---

@target(javascript)
/// Attach a concrete feature implementation directly into `MountOptions.features`.
pub fn provide_in_mount_options(
  options: MountOptions,
  key: FeatureKey(props, event),
  implementation: Component(props, model, msg, event),
) -> MountOptions {
  renderer.put_feature(options, key.id, ffi.unsafe_coerce(implementation))
}

/// Emit a runtime-resolved `FeatureChild` node backed by `MountOptions.features`.
pub fn render_mounted_feature(
  key: FeatureKey(props, event),
  child_key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  loading: fn() -> Node(parent_msg),
  fallback: fn(String) -> Node(parent_msg),
) -> Node(parent_msg) {
  let options =
    component.child_options(child_key)
    |> component.on_child_event_maybe(on_emit)
    |> component.with_loading(loading)
    |> component.with_fallback(fallback)
  component.feature_child(key.id, key.token, key.name, props, options)
}
