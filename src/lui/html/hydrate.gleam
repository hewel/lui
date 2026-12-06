import gleam/list
import gleam/option.{type Option, None, Some}
import lui/component.{type Component}
import lui/feature.{type FeatureKey}
import lui/html/browser_host.{type DomNode}
import lui/internal/ffi.{type Erased, type MutMap, type MutSet}
import lui/internal/runtime
import lui/renderer.{type MountedRoot, MountOptions}

/// Configuration options for hydrating server-rendered HTML into a live client root.
pub type HydrateOptions {
  HydrateOptions(
    root_key: String,
    features: List(#(String, Erased)),
    state_json: Option(String),
    on_error: Option(fn(String, String, String) -> Nil),
  )
}

/// Decoded SSR state payload produced by `lui/html/server.render_to_html`.
pub type ParsedState {
  ParsedState(
    root_key: String,
    is_static: Bool,
    states: MutMap(String, Erased),
    deferred: MutSet(String),
  )
}

@external(javascript, "../../lui_ffi.mjs", "decode_ssr_state")
fn ffi_decode_ssr_state(
  raw_json: String,
) -> Result(#(String, Bool, MutMap(String, Erased), MutSet(String)), String)

/// Default `HydrateOptions` for standard hydration.
pub fn default_options() -> HydrateOptions {
  HydrateOptions(root_key: "", features: [], state_json: None, on_error: None)
}

/// Set an explicit `root_key` on `HydrateOptions`.
pub fn with_root_key(opts: HydrateOptions, root_key: String) -> HydrateOptions {
  HydrateOptions(..opts, root_key: root_key)
}

/// Attach a serialized SSR `state_json` payload on `HydrateOptions`.
pub fn with_state_json(
  opts: HydrateOptions,
  state_json: String,
) -> HydrateOptions {
  let next = case state_json {
    "" -> None
    raw -> Some(raw)
  }
  HydrateOptions(..opts, state_json: next)
}

/// Attach an error observer `(path, phase, error)` on `HydrateOptions`.
pub fn with_on_error(
  opts: HydrateOptions,
  on_error: fn(String, String, String) -> Nil,
) -> HydrateOptions {
  HydrateOptions(..opts, on_error: Some(on_error))
}

/// Provide a typed feature component implementation into `HydrateOptions.features`.
pub fn with_feature(
  opts: HydrateOptions,
  key: FeatureKey(props, event),
  comp: Component(props, model, msg, event),
) -> HydrateOptions {
  let feat_id = feature.id(key)
  let next =
    list.filter(opts.features, fn(pair) { pair.0 != feat_id })
    |> list.append([#(feat_id, ffi.unsafe_coerce(comp))])
  HydrateOptions(..opts, features: next)
}

/// Parse an SSR `state_json` string into a `ParsedState` carrying per-path encoded
/// component states and deferred lazy/feature paths.
pub fn parse_state(state_json: String) -> Result(ParsedState, String) {
  case ffi_decode_ssr_state(state_json) {
    Ok(#(root_key, is_static, states, deferred)) ->
      Ok(ParsedState(
        root_key: root_key,
        is_static: is_static,
        states: states,
        deferred: deferred,
      ))
    Error(err) -> Error(err)
  }
}

/// Hydrate server-rendered DOM inside `container` in-place using `BrowserHost`,
/// adopting matching DOM nodes without recreating them.
pub fn hydrate(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  state_json: String,
) -> MountedRoot(msg) {
  let state_opt = case state_json {
    "" -> None
    raw -> Some(raw)
  }
  hydrate_with(
    comp,
    props,
    container,
    HydrateOptions(..default_options(), state_json: state_opt),
  )
}

/// Hydrate server-rendered DOM inside `container` with explicit `HydrateOptions`.
pub fn hydrate_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: HydrateOptions,
) -> MountedRoot(msg) {
  let #(host, hooks, ops, adoption) =
    browser_host.make_browser_adoption(container)
  let base_opts = renderer.default_mount_options()

  let #(resolved_root_key, hydrated_state, deferred_paths) = case
    opts.state_json
  {
    None -> #(opts.root_key, None, None)
    Some("") -> #(opts.root_key, None, None)
    Some(raw) ->
      case parse_state(raw) {
        Ok(parsed) -> {
          let rk = case opts.root_key {
            "" -> parsed.root_key
            explicit -> explicit
          }
          #(rk, Some(parsed.states), Some(parsed.deferred))
        }
        Error(err) -> {
          case opts.on_error {
            Some(cb) -> cb(opts.root_key, "hydrate", err)
            None -> Nil
          }
          #(opts.root_key, None, None)
        }
      }
  }

  let mount_opts =
    MountOptions(
      ..base_opts,
      root_key: resolved_root_key,
      features: opts.features,
      on_error: opts.on_error,
      hydrated_state: hydrated_state,
      deferred_paths: deferred_paths,
    )

  runtime.hydrate_root_with_browser_ops(
    host,
    container,
    comp,
    props,
    mount_opts,
    hooks,
    ops,
    adoption,
  )
}

/// Look up a container by `element_id` and hydrate server-rendered DOM in-place.
pub fn hydrate_by_id(
  comp: Component(props, model, msg, event),
  props: props,
  element_id: String,
  state_json: String,
) -> Result(MountedRoot(msg), String) {
  case browser_host.get_element_by_id(element_id) {
    Some(container) -> Ok(hydrate(comp, props, container, state_json))
    None -> Error("Element not found with id: " <> element_id)
  }
}

/// Look up a container by CSS `selector` and hydrate server-rendered DOM in-place.
pub fn hydrate_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  state_json: String,
) -> Result(MountedRoot(msg), String) {
  case browser_host.query_selector(selector) {
    Some(container) -> Ok(hydrate(comp, props, container, state_json))
    None -> Error("Element not found for selector: " <> selector)
  }
}
