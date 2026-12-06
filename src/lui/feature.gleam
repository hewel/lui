import gleam/dict.{type Dict}
import gleam/list
import gleam/option.{type Option, None, Some}
import lui/component.{type ChildOptions, type Component, type LazyComponent}
import lui/internal/ffi.{type Erased}
import lui/renderer.{type MountOptions, MountOptions}
import lui/step.{type SharedKey}
import lui/view.{
  type Node, type ViewContext, Child, ChildSpec, FeatureChild,
  ProvidedLazyFeature, ProvidedSyncFeature,
}

/// Typed token identifying a swappable feature component contract (`props`, `event`),
/// ported from `@effect/ui`'s `Feature.ts`.
pub opaque type FeatureKey(props, event) {
  FeatureKey(id: String, name: String)
}

type FeatureEntry {
  SyncFeature(token: Int, component: Erased, name: String)
  AsyncFeature(token: Int, lazy: Erased, name: String)
}

/// Registry mapping `FeatureKey` contracts to concrete synchronous or lazy-loaded
/// component implementations. Inject into a component tree via `shared_key()` / `with_features`.
pub opaque type FeatureRegistry {
  FeatureRegistry(entries: Dict(String, FeatureEntry))
}

// --- FeatureKey Construction & Inspection ---

/// Define a typed `FeatureKey(props, event)` with a stable component path `name`.
pub fn define(name: String) -> FeatureKey(props, event) {
  FeatureKey(id: "feature/" <> name, name: name)
}

/// Alias of `define`.
pub fn key(name: String) -> FeatureKey(props, event) {
  define(name)
}

/// Return the display/path segment name of a `FeatureKey`.
pub fn name(feat: FeatureKey(props, event)) -> String {
  feat.name
}

/// Return the canonical registry identifier (`"feature/<name>"`) of a `FeatureKey`.
pub fn id(feat: FeatureKey(props, event)) -> String {
  feat.id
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

/// Register a synchronous `Component` implementation for `key` in `registry`.
pub fn provide(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  comp: Component(props, model, msg, event),
) -> FeatureRegistry {
  let erased_comp = ffi.unsafe_coerce(comp)
  let entry =
    SyncFeature(
      token: ffi.object_identity_token(erased_comp),
      component: erased_comp,
      name: key.name,
    )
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
  let lazy_comp = component.lazy_load(key.name, loader)
  provide_lazy(registry, key, lazy_comp)
}

/// Register an existing `LazyComponent` implementation for `key` in `registry`.
pub fn provide_lazy(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  lazy_comp: LazyComponent(props, model, msg, event),
) -> FeatureRegistry {
  let erased_lazy = ffi.unsafe_coerce(lazy_comp)
  let entry =
    AsyncFeature(
      token: ffi.object_identity_token(erased_lazy),
      lazy: erased_lazy,
      name: key.name,
    )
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

/// Trigger eager preloading if `key` is backed by an async `LazyComponent` in `registry`.
pub fn preload(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
) -> Nil {
  case dict.get(registry.entries, key.id) {
    Ok(AsyncFeature(lazy: raw_lazy, ..)) -> {
      let lazy_comp: LazyComponent(props, Nil, Nil, event) =
        ffi.unsafe_coerce(raw_lazy)
      component.preload(lazy_comp)
    }
    Ok(SyncFeature(..)) | Error(Nil) -> Nil
  }
}

// --- SharedKey & Component Tree Integration ---

/// Canonical `SharedKey` used to share a `FeatureRegistry` down any component tree.
pub fn shared_key() -> SharedKey(FeatureRegistry, Nil) {
  step.shared_key("lui/feature:registry")
}

/// Provide a static `FeatureRegistry` from `comp` to all descendant components.
pub fn with_features(
  comp: Component(props, model, msg, event),
  registry: FeatureRegistry,
) -> Component(props, model, msg, event) {
  component.with_shares_readonly(comp, shared_key(), fn(_, _) { registry })
}

/// Provide a dynamically derived `FeatureRegistry` from `comp`'s `model` and `props`.
pub fn with_dynamic_features(
  comp: Component(props, model, msg, event),
  compute: fn(model, props) -> FeatureRegistry,
) -> Component(props, model, msg, event) {
  component.with_shares_readonly(comp, shared_key(), compute)
}

/// Subscribe `comp` as an optional reader of the enclosing `FeatureRegistry` so it
/// re-renders automatically whenever an ancestor swaps feature implementations.
pub fn reads_features(
  comp: Component(props, model, msg, event),
) -> Component(props, model, msg, event) {
  component.with_read_optional(comp, shared_key())
}

/// Reusable scope-provider component that shares its `FeatureRegistry` props and
/// renders its `"default"` slot.
pub fn provider() -> Component(FeatureRegistry, Nil, Nil, Nil) {
  component.new(
    name: "FeatureProvider",
    init: fn(_) { step.stay(Nil) },
    update: fn(model, _msg, _props) { step.stay(model) },
    view: fn(ctx, _model, _props) { view.slot(ctx, "default") },
  )
  |> component.with_shares_readonly(shared_key(), fn(_, registry) { registry })
}

// --- Rendering Features ---

/// Look up `key` in the `FeatureRegistry` shared in `ctx` and render its injected
/// implementation as a mounted child component, or invoke `fallback()` if absent/loading.
pub fn render(
  ctx: ViewContext(parent_msg),
  key: FeatureKey(props, event),
  child_key: String,
  props: props,
  on_emit: fn(event) -> Option(parent_msg),
  fallback: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  case view.read(ctx, shared_key()) {
    None -> fallback()
    Some(registry) ->
      render_from_registry(
        registry,
        key,
        child_key,
        props,
        Some(on_emit),
        fallback,
      )
  }
}

/// Convenience variant of `render` for features that emit no events (`event = Nil`).
pub fn render_plain(
  ctx: ViewContext(parent_msg),
  key: FeatureKey(props, Nil),
  child_key: String,
  props: props,
  fallback: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  case view.read(ctx, shared_key()) {
    None -> fallback()
    Some(registry) ->
      render_from_registry(registry, key, child_key, props, None, fallback)
  }
}

/// Render a feature using full `ChildOptions` (`key`, `on_emit`, `slots`, `fallback`, `on_failure`)
/// plus an explicit `loading` fallback when the feature is missing or asynchronously loading.
pub fn render_with(
  ctx: ViewContext(parent_msg),
  key: FeatureKey(props, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  loading: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  case view.read(ctx, shared_key()) {
    None -> loading()
    Some(registry) ->
      render_from_registry_with(registry, key, props, opts, loading)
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
  let opts =
    component.ChildOptions(
      ..component.default_child_options(),
      key: child_key,
      on_emit: on_emit,
      fallback: Some(fn(_) { fallback() }),
    )
  render_from_registry_with(registry, key, props, opts, fallback)
}

fn render_from_registry_with(
  registry: FeatureRegistry,
  key: FeatureKey(props, event),
  props: props,
  opts: ChildOptions(parent_msg, event),
  loading: fn() -> Node(parent_msg),
) -> Node(parent_msg) {
  let erased_emit = case opts.on_emit {
    None -> None
    Some(f) -> Some(fn(raw) { f(ffi.unsafe_coerce(raw)) })
  }
  case dict.get(registry.entries, key.id) {
    Error(Nil) -> loading()
    Ok(SyncFeature(token: impl_token, component: erased_comp, name: comp_name)) ->
      Child(ChildSpec(
        kind: ProvidedSyncFeature(token: impl_token, component: erased_comp),
        component_name: comp_name,
        key: opts.key,
        props: ffi.unsafe_coerce(props),
        on_emit: erased_emit,
        slots: opts.slots,
        loading_fallback: None,
        fallback: opts.fallback,
        on_failure: opts.on_failure,
      ))
    Ok(AsyncFeature(token: impl_token, lazy: erased_lazy, name: comp_name)) ->
      Child(ChildSpec(
        kind: ProvidedLazyFeature(token: impl_token, handle: erased_lazy),
        component_name: comp_name,
        key: opts.key,
        props: ffi.unsafe_coerce(props),
        on_emit: erased_emit,
        slots: opts.slots,
        loading_fallback: Some(loading),
        fallback: opts.fallback,
        on_failure: opts.on_failure,
      ))
  }
}

// --- MountOptions Integration (for `FeatureChild` runtime resolution) ---

/// Attach a concrete feature implementation directly into `MountOptions.features`.
pub fn provide_in_mount_options(
  opts: MountOptions,
  key: FeatureKey(props, event),
  comp: Component(props, model, msg, event),
) -> MountOptions {
  let next =
    list.filter(opts.features, fn(pair) { pair.0 != key.id })
    |> list.append([#(key.id, ffi.unsafe_coerce(comp))])
  MountOptions(..opts, features: next)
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
  Child(ChildSpec(
    kind: FeatureChild(key.id),
    component_name: key.name,
    key: child_key,
    props: ffi.unsafe_coerce(props),
    on_emit: Some(fn(raw) { on_emit(ffi.unsafe_coerce(raw)) }),
    slots: [],
    loading_fallback: Some(loading),
    fallback: Some(fallback),
    on_failure: None,
  ))
}
