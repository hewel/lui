@target(javascript)
import gleam/dynamic.{type Dynamic}
@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/codec.{type Codec, type CodecDiagnostic, CodecDiagnostic, Decode}
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/feature.{type FeatureKey}
@target(javascript)
import lui/html/browser_host.{type DomNode}
@target(javascript)
import lui/internal/dom_adoption
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type MutSet}
@target(javascript)
import lui/internal/kernel.{type AdoptionAdapter, type RestoreSaved}
@target(javascript)
import lui/internal/kernel_hydrate
@target(javascript)
import lui/internal/runtime
@target(javascript)
import lui/renderer.{type HydrationHost, type MountedRoot}

@target(javascript)
/// Opaque configuration options for hydrating server-rendered HTML into a live client root.
pub opaque type HydrateOptions {
  HydrateOptions(
    root_key: String,
    features: List(#(String, Erased)),
    state_json: Option(String),
    on_error: Option(fn(String, String, String) -> Nil),
    on_codec_diagnostic: Option(fn(CodecDiagnostic) -> Nil),
  )
}

@target(javascript)
/// Opaque decoded SSR state payload produced by `lui/html/server.render_to_html`.
pub opaque type ParsedState {
  ParsedState(
    root_key: String,
    is_static: Bool,
    states: MutMap(String, Dynamic),
    deferred: MutSet(String),
  )
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_ssr_state")
fn ffi_decode_ssr_state(
  raw_json: String,
) -> Result(#(String, Bool, MutMap(String, Dynamic), MutSet(String)), String)

@target(javascript)
/// Default `HydrateOptions` for standard hydration.
pub fn default_options() -> HydrateOptions {
  HydrateOptions(
    root_key: "",
    features: [],
    state_json: None,
    on_error: None,
    on_codec_diagnostic: None,
  )
}

@target(javascript)
/// Set an explicit `root_key` on `HydrateOptions`.
pub fn with_root_key(opts: HydrateOptions, root_key: String) -> HydrateOptions {
  HydrateOptions(..opts, root_key: root_key)
}

@target(javascript)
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

@target(javascript)
/// Attach an error observer `(path, phase, error)` on `HydrateOptions`.
pub fn with_on_error(
  opts: HydrateOptions,
  on_error: fn(String, String, String) -> Nil,
) -> HydrateOptions {
  HydrateOptions(..opts, on_error: Some(on_error))
}

@target(javascript)
/// Attach a privacy-safe codec diagnostic observer invoked when SSR state decoding
/// fails or encounters a component without a registered `Codec`.
pub fn with_codec_diagnostic(
  opts: HydrateOptions,
  on_diagnostic: fn(CodecDiagnostic) -> Nil,
) -> HydrateOptions {
  HydrateOptions(..opts, on_codec_diagnostic: Some(on_diagnostic))
}

@target(javascript)
/// Provide a typed feature component implementation into `HydrateOptions`.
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

@target(javascript)
/// Parse an SSR `state_json` string into an opaque `ParsedState` carrying per-path
/// encoded component states and deferred lazy/feature paths.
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

@target(javascript)
/// Return the serialized `root_key` recorded in `ParsedState`.
pub fn root_key(state: ParsedState) -> String {
  state.root_key
}

@target(javascript)
/// Return `True` if `ParsedState` came from static SSR output.
pub fn is_static(state: ParsedState) -> Bool {
  state.is_static
}

@target(javascript)
/// Look up the raw JSON `Dynamic` saved state for canonical component `path`.
pub fn state_at(state: ParsedState, path: String) -> Option(Dynamic) {
  ffi.map_get(state.states, path)
}

@target(javascript)
/// Return `True` if `path` was deferred during SSR (e.g., pending lazy/feature boundary).
pub fn is_deferred(state: ParsedState, path: String) -> Bool {
  ffi.set_has(state.deferred, path)
}

@target(javascript)
/// Return the number of serialized component state entries in `ParsedState`.
pub fn state_count(state: ParsedState) -> Int {
  ffi.map_size(state.states)
}

@target(javascript)
/// Return the number of deferred component paths in `ParsedState`.
pub fn deferred_count(state: ParsedState) -> Int {
  ffi.set_size(state.deferred)
}

@target(javascript)
/// Hydrate server-rendered DOM inside `container` in-place using `BrowserHost`,
/// adopting matching DOM nodes without recreating them.
pub fn hydrate(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  state_json: String,
) -> MountedRoot(msg) {
  hydrate_with(
    comp,
    props,
    container,
    default_options() |> with_state_json(state_json),
  )
}

@target(javascript)
/// Hydrate server-rendered DOM inside `container` with explicit `HydrateOptions`.
pub fn hydrate_with(
  comp: Component(props, model, msg, event),
  props: props,
  container: DomNode,
  opts: HydrateOptions,
) -> MountedRoot(msg) {
  hydrate_with_adapter(
    dom_adoption.browser(container),
    container,
    comp,
    props,
    opts,
    False,
  )
}

@target(javascript)
/// Hydrate a pre-populated custom or test `HydrationHost(h)` container in-place.
pub fn hydrate_on_host(
  host: HydrationHost(h),
  container: h,
  comp: Component(props, model, msg, event),
  props: props,
  opts: HydrateOptions,
) -> MountedRoot(msg) {
  hydrate_with_adapter(
    dom_adoption.on_host(host),
    container,
    comp,
    props,
    opts,
    False,
  )
}

@target(javascript)
/// Package-internal logged hydration entrypoint used exclusively by `lui/testing/play.hydrate`.
@internal
pub fn hydrate_on_host_logged(
  host: HydrationHost(h),
  container: h,
  comp: Component(props, model, msg, event),
  props: props,
  opts: HydrateOptions,
) -> MountedRoot(msg) {
  hydrate_with_adapter(
    dom_adoption.on_host(host),
    container,
    comp,
    props,
    opts,
    True,
  )
}

@target(javascript)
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

@target(javascript)
/// Look up a container by CSS `selector` and hydrate server-rendered DOM in-place.
pub fn hydrate_selector(
  comp: Component(props, model, msg, event),
  props: props,
  selector: String,
  state_json: String,
) -> Result(MountedRoot(msg), String) {
  case browser_host.try_query_selector(selector) {
    Ok(Some(container)) -> Ok(hydrate(comp, props, container, state_json))
    Ok(None) -> Error("Element not found for selector: " <> selector)
    Error(err) -> Error(err)
  }
}

// --- Internal Helpers ---

@target(javascript)
fn hydrate_with_adapter(
  adapter: AdoptionAdapter(h),
  container: h,
  comp: Component(props, model, msg, event),
  props: props,
  opts: HydrateOptions,
  log_enabled: Bool,
) -> MountedRoot(msg) {
  let #(resolved_root_key, restore_saved, deferred_paths) = case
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
          let restore =
            make_restore_saved(parsed.states, opts.on_codec_diagnostic)
          #(rk, Some(restore), Some(parsed.deferred))
        }
        Error(err) -> {
          emit_decode_diagnostic(opts.on_codec_diagnostic, 0, "invalid JSON")
          case opts.on_error {
            Some(cb) -> cb(opts.root_key, "hydrate", err)
            None -> Nil
          }
          #(opts.root_key, None, None)
        }
      }
  }

  let mount_opts =
    renderer.default_mount_options()
    |> renderer.with_root_key(resolved_root_key)
    |> apply_on_error(opts.on_error)
    |> apply_features(opts.features)
    |> renderer.with_deferred_paths(deferred_paths)

  case log_enabled {
    True ->
      runtime.hydrate_root_logged(
        adapter,
        container,
        comp,
        props,
        mount_opts,
        restore_saved,
        kernel_hydrate.hydrate_node,
      )
    False ->
      runtime.hydrate_root(
        adapter,
        container,
        comp,
        props,
        mount_opts,
        restore_saved,
        kernel_hydrate.hydrate_node,
      )
  }
}

@target(javascript)
fn apply_on_error(
  opts: renderer.MountOptions,
  on_error: Option(fn(String, String, String) -> Nil),
) -> renderer.MountOptions {
  case on_error {
    Some(cb) -> renderer.with_on_error(opts, cb)
    None -> opts
  }
}

@target(javascript)
fn apply_features(
  opts: renderer.MountOptions,
  features: List(#(String, Erased)),
) -> renderer.MountOptions {
  list.fold(features, opts, fn(acc, entry) {
    renderer.put_feature(acc, entry.0, entry.1)
  })
}

@target(javascript)
fn make_restore_saved(
  states: MutMap(String, Dynamic),
  on_diag: Option(fn(CodecDiagnostic) -> Nil),
) -> RestoreSaved {
  let ordinal_ref = ffi.new_ref(0)
  fn(path: String, codec_opt: Option(Codec(Erased))) -> Result(
    Option(Erased),
    String,
  ) {
    case ffi.map_get(states, path) {
      None -> Ok(None)
      Some(raw) -> {
        let _ = ffi.map_delete(states, path)
        let ord = ffi.get_ref(ordinal_ref)
        ffi.set_ref(ordinal_ref, ord + 1)
        case codec_opt {
          None -> {
            emit_decode_diagnostic(on_diag, ord, "missing codec")
            Error("missing codec")
          }
          Some(state_codec) ->
            case ffi.try_call2(codec.from_dynamic, state_codec, raw) {
              Ok(Ok(decoded)) -> Ok(Some(decoded))
              Ok(Error(raw_err)) -> {
                let safe = sanitize_decode_message(raw_err)
                emit_decode_diagnostic(on_diag, ord, safe)
                Error(safe)
              }
              Error(_) -> {
                emit_decode_diagnostic(on_diag, ord, "decoder failed")
                Error("decoder failed")
              }
            }
        }
      }
    }
  }
}

@target(javascript)
fn sanitize_decode_message(raw: String) -> String {
  case raw {
    "missing codec"
    | "expected safe integer"
    | "expected finite number"
    | "invalid JSON"
    | "wire shape mismatch"
    | "decoder failed" -> raw
    _ -> "decoder failed"
  }
}

@target(javascript)
fn emit_decode_diagnostic(
  on_diag: Option(fn(CodecDiagnostic) -> Nil),
  ordinal: Int,
  message: String,
) -> Nil {
  case on_diag {
    None -> Nil
    Some(cb) -> {
      let diag =
        CodecDiagnostic(
          target: "state[" <> int.to_string(ordinal) <> "]",
          phase: Decode,
          message: message,
        )
      let _ = ffi.try_call1(cb, diag)
      Nil
    }
  }
}

@internal
pub type JsOnlyTarget
