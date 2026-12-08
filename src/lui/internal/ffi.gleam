@target(erlang)
import gleam/bit_array
import gleam/dynamic.{type Dynamic}
@target(erlang)
import gleam/float
@target(erlang)
import gleam/int
@target(erlang)
import gleam/list
@target(javascript)
import gleam/option.{type Option}
@target(erlang)
import gleam/option.{type Option, Some}
@target(erlang)
import gleam/string
@target(erlang)
import gleam/string_tree.{type StringTree}

/// Opaque type-erased value used strictly inside internal framework boundaries
/// (heterogeneous child component trees, shared state storage, etc.).
/// Never expose this type in user-facing APIs.
pub type Erased

/// Opaque host node handle passed to `Mount` runners so `lui/mount` and `lui/view`
/// remain host-agnostic while concrete hosts (DOM, TestHost) coerce safely.
pub type HostNode

/// Mutable cell for O(1) runtime state updates without rebuilding whole trees.
pub type Ref(a)

/// Mutable indexed JS Array wrapper for O(1) reconciler and scheduler arrays.
pub type Vec(a)

/// Unboxed JS `Int32Array` wrapper for reconciler `sources`, `same`, and LIS arrays.
pub type Int32Vec

/// Mutable JS `Map` wrapper for O(1) keyed lookups in reconciler and runtime tables.
pub type MutMap(k, v)

/// Mutable JS `Set` wrapper for O(1) membership tracking.
pub type MutSet(a)

/// Opaque timer / animation-frame handle.
pub type TimerId

/// Lean mutable JS-backed component instance (single heap object, lazy collections).
pub type Instance(host_node)

/// Host-erased handle to a live component instance for zero-closure contexts.
pub type ContextInstance

// --- Coercion, identity, UID ---

@external(erlang, "lui_ffi", "unsafe_coerce")
@external(javascript, "../../lui_ffi.mjs", "unsafe_coerce")
pub fn unsafe_coerce(value: a) -> b

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "unsafe_coerce")
pub fn instance_context(instance: Instance(host_node)) -> ContextInstance

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ctx_instance_id")
pub fn ctx_instance_id(instance: ContextInstance) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ctx_instance_depth")
pub fn ctx_instance_depth(instance: ContextInstance) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ctx_instance_path")
pub fn ctx_instance_path(instance: ContextInstance) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ctx_instance_escaped_path")
pub fn ctx_instance_escaped_path(instance: ContextInstance) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "identical")
pub fn identical(a: a, b: a) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "shallow_record_equal")
pub fn shallow_record_equal(a: a, b: a) -> Bool

@target(javascript)
pub fn fast_equal(a: a, b: a) -> Bool {
  identical(a, b) || shallow_record_equal(a, b) || a == b
}

@external(erlang, "lui_ffi", "next_uid")
@external(javascript, "../../lui_ffi.mjs", "next_uid")
pub fn next_uid() -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "object_identity_token")
pub fn object_identity_token(value: Erased) -> Int

// Monomorphic package-instance lazy-once singleton slots (NO generic string-to-key cache!)
@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "feature_registry_key_once")
pub fn feature_registry_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "query_client_key_once")
pub fn query_client_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "feature_provider_once")
pub fn feature_provider_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "html_sub_document_key_once")
pub fn html_sub_document_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "html_sub_window_key_once")
pub fn html_sub_window_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "html_sub_raf_key_once")
pub fn html_sub_raf_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "html_sub_every_key_once")
pub fn html_sub_every_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "html_sub_popstate_key_once")
pub fn html_sub_popstate_key_once(make: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_test_node")
pub fn register_test_node(node: a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_test_node")
pub fn is_test_node(node: a) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "mark_browser_host")
pub fn mark_browser_host(host: a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_browser_host")
pub fn is_browser_host(host: a) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_browser_node")
pub fn register_browser_node(node: a) -> HostNode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_browser_node")
pub fn is_browser_node(node: a) -> Bool

// --- Mutable Ref ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "new_ref")
pub fn new_ref(initial: a) -> Ref(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "get_ref")
pub fn get_ref(ref: Ref(a)) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_ref")
pub fn set_ref(ref: Ref(a), value: a) -> Nil

// --- Indexed Vec ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_new")
pub fn vec_new() -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_of1")
pub fn vec_of1(a: a) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "empty_vec")
pub fn empty_vec() -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_with_length")
pub fn vec_with_length(len: Int, fill: a) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_copy_prefix")
pub fn vec_copy_prefix(
  src: Vec(a),
  prefix_len: Int,
  total_len: Int,
  fill: a,
) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_truncate")
pub fn vec_truncate(v: Vec(a), new_len: Int) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_from_list")
pub fn vec_from_list(xs: List(a)) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_to_list")
pub fn vec_to_list(v: Vec(a)) -> List(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_length")
pub fn vec_length(v: Vec(a)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_get")
pub fn vec_get(v: Vec(a), index: Int) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_get_opt")
pub fn vec_get_opt(v: Vec(a), index: Int) -> Option(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_set")
pub fn vec_set(v: Vec(a), index: Int, value: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_push")
pub fn vec_push(v: Vec(a), value: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_pop")
pub fn vec_pop(v: Vec(a)) -> Option(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_clear")
pub fn vec_clear(v: Vec(a)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_slice")
pub fn vec_slice(v: Vec(a), start: Int, end: Int) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_join")
pub fn vec_join(v: Vec(String), sep: String) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_sort_by")
pub fn vec_sort_by(v: Vec(a), cmp: fn(a, a) -> Int) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_copy")
pub fn vec_copy(v: Vec(a)) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "vec_reverse")
pub fn vec_reverse(v: Vec(a)) -> Nil

// --- Unboxed Int32Vec ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "int32_new")
pub fn int32_new(len: Int) -> Int32Vec

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "int32_length")
pub fn int32_length(v: Int32Vec) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "int32_get")
pub fn int32_get(v: Int32Vec, index: Int) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "int32_set")
pub fn int32_set(v: Int32Vec, index: Int, value: Int) -> Nil

// --- MutMap ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_new")
pub fn map_new() -> MutMap(k, v)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_get")
pub fn map_get(m: MutMap(k, v), key: k) -> Option(v)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_set")
pub fn map_set(m: MutMap(k, v), key: k, value: v) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_delete")
pub fn map_delete(m: MutMap(k, v), key: k) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_has")
pub fn map_has(m: MutMap(k, v), key: k) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_clear")
pub fn map_clear(m: MutMap(k, v)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_size")
pub fn map_size(m: MutMap(k, v)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_values")
pub fn map_values(m: MutMap(k, v)) -> List(v)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_keys")
pub fn map_keys(m: MutMap(k, v)) -> List(k)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_entries")
pub fn map_entries(m: MutMap(k, v)) -> List(#(k, v))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "map_values_vec")
pub fn map_values_vec(m: MutMap(k, v)) -> Vec(v)

// --- MutSet ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_new")
pub fn set_new() -> MutSet(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_add")
pub fn set_add(s: MutSet(a), value: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_delete")
pub fn set_delete(s: MutSet(a), value: a) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_has")
pub fn set_has(s: MutSet(a), value: a) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_clear")
pub fn set_clear(s: MutSet(a)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_size")
pub fn set_size(s: MutSet(a)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_to_list")
pub fn set_to_list(s: MutSet(a)) -> List(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_to_vec")
pub fn set_to_vec(s: MutSet(a)) -> Vec(a)

// --- Scheduling & Clocks ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "schedule_microtask")
pub fn schedule_microtask(task: fn() -> Nil) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_timeout")
pub fn set_timeout(delay_ms: Int, cb: fn() -> Nil) -> TimerId

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "clear_timeout")
pub fn clear_timeout(id: TimerId) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "set_interval")
pub fn set_interval(delay_ms: Int, cb: fn() -> Nil) -> TimerId

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "clear_interval")
pub fn clear_interval(id: TimerId) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "request_animation_frame")
pub fn request_animation_frame(cb: fn(Float) -> Nil) -> TimerId

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "cancel_animation_frame")
pub fn cancel_animation_frame(id: TimerId) -> Nil

@external(erlang, "lui_ffi", "now_ms")
@external(javascript, "../../lui_ffi.mjs", "now_ms")
pub fn now_ms() -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "perf_now")
pub fn perf_now() -> Float

// --- Error Boundaries ---

@external(erlang, "lui_ffi", "try_call")
@external(javascript, "../../lui_ffi.mjs", "try_call")
pub fn try_call(f: fn() -> a) -> Result(a, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_call1")
pub fn try_call1(f: fn(a) -> b, x: a) -> Result(b, String)

@target(erlang)
pub fn try_call1(f: fn(a) -> b, x: a) -> Result(b, String) {
  try_call(fn() { f(x) })
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_call2")
pub fn try_call2(f: fn(a, b) -> c, x: a, y: b) -> Result(c, String)

@target(erlang)
pub fn try_call2(f: fn(a, b) -> c, x: a, y: b) -> Result(c, String) {
  try_call(fn() { f(x, y) })
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_call3")
pub fn try_call3(f: fn(a, b, c) -> d, x: a, y: b, z: c) -> Result(d, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_call1_phase")
pub fn try_call1_phase(
  f: fn(a) -> b,
  x: a,
  phase: String,
) -> Result(b, #(String, String))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_call3_phase")
pub fn try_call3_phase(
  f: fn(a, b, c) -> d,
  x: a,
  y: b,
  z: c,
  phase: String,
) -> Result(d, #(String, String))

@target(erlang)
pub fn try_call3(f: fn(a, b, c) -> d, x: a, y: b, z: c) -> Result(d, String) {
  try_call(fn() { f(x, y, z) })
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_finally")
pub fn try_finally(body: fn() -> a, cleanup: fn() -> Nil) -> a

// --- JSON, Escaping, URI & Security ---

@target(javascript)
/// Validates that a parsed/produced JS value is a strict acyclic JSON wire graph.
@external(javascript, "../../lui_ffi.mjs", "is_json_wire")
pub fn is_json_wire(value: Dynamic) -> Bool

@target(erlang)
/// Validates that a decoded Erlang term is a strict JSON wire value.
@external(erlang, "lui_ffi", "is_decoded_json_term")
pub fn is_decoded_json_term(value: Dynamic) -> Bool

@target(erlang)
/// Validates that a decoded Erlang term is a strict JSON wire value whose
/// integer leaves all fall within JavaScript's safe integer range.
@external(erlang, "lui_ffi", "is_portable_json_term")
pub fn is_portable_json_term(value: Dynamic) -> Bool

@target(erlang)
/// Parse a complete UTF-8 JSON document using JS-compatible last-member-wins
/// object semantics and strict trailing-token rejection.
@external(erlang, "lui_ffi", "parse_wire")
pub fn parse_wire(raw: String) -> Result(Dynamic, String)

@target(erlang)
/// Parse, validate portable safe-integer bounds, and re-encode a JSON document
/// using last-member-wins canonical iodata (no duplicate keys or shadowed values).
@external(erlang, "lui_ffi", "canonicalize_portable_json")
pub fn canonicalize_portable_json(raw: String) -> Result(Erased, String)

@target(javascript)
/// Strict safe-integer check (`Number.isSafeInteger`).
@external(javascript, "../../lui_ffi.mjs", "is_safe_int")
pub fn is_safe_int(value: Int) -> Bool

@target(erlang)
pub fn is_safe_int(value: Int) -> Bool {
  value >= -9_007_199_254_740_991 && value <= 9_007_199_254_740_991
}

@target(javascript)
/// Strict finite number check (`Number.isFinite`).
@external(javascript, "../../lui_ffi.mjs", "is_finite_float")
pub fn is_finite_float(value: Float) -> Bool

@target(erlang)
pub fn is_finite_float(_value: Float) -> Bool {
  True
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "json_stringify")
pub fn json_stringify(value: Erased) -> Result(String, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "json_parse")
pub fn json_parse(raw: String) -> Result(Erased, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "encode_query_snapshot")
pub fn encode_query_snapshot(
  rows: List(#(String, String, Erased, Int)),
) -> Result(String, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_query_snapshot")
pub fn decode_query_snapshot(
  raw_json: String,
) -> Result(List(#(String, String, Erased, Int)), String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_json_string")
pub fn decode_json_string(value: Erased) -> Result(String, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_json_int")
pub fn decode_json_int(value: Erased) -> Result(Int, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_json_float")
pub fn decode_json_float(value: Erased) -> Result(Float, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_json_bool")
pub fn decode_json_bool(value: Erased) -> Result(Bool, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "escape_json_for_script")
pub fn escape_json_for_script(json: String) -> String

@target(erlang)
pub fn escape_json_for_script(json: String) -> String {
  let bytes = bit_array.from_string(json)
  case has_script_escape_bytes(bytes) {
    False -> json
    True ->
      escape_script_bytes(bytes, [])
      |> list.reverse
      |> bit_array.concat
      |> unwrap_utf8(json)
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "escape_id_segment")
pub fn escape_id_segment(segment: String) -> String

@target(erlang)
pub fn escape_id_segment(segment: String) -> String {
  case is_ascii_alnum_only(bit_array.from_string(segment)) {
    True -> segment
    False ->
      escape_id_segment_loop(bit_array.from_string(segment), string_tree.new())
      |> string_tree.to_string
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "escape_path_segment")
pub fn escape_path_segment(segment: String) -> String

@target(erlang)
pub fn escape_path_segment(segment: String) -> String {
  let bytes = bit_array.from_string(segment)
  case has_path_escape_bytes(bytes) {
    False -> segment
    True ->
      escape_path_bytes(bytes, [])
      |> list.reverse
      |> bit_array.concat
      |> unwrap_utf8(segment)
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_svg_tag")
pub fn is_svg_tag(tag: String) -> Bool

@target(erlang)
pub fn is_svg_tag(tag: String) -> Bool {
  case tag {
    "svg"
    | "g"
    | "path"
    | "circle"
    | "ellipse"
    | "rect"
    | "line"
    | "polyline"
    | "polygon"
    | "text"
    | "tspan"
    | "defs"
    | "use"
    | "symbol"
    | "clipPath"
    | "mask"
    | "pattern"
    | "linearGradient"
    | "radialGradient"
    | "stop"
    | "filter"
    | "marker"
    | "image"
    | "foreignObject"
    | "desc"
    | "metadata" -> True
    _ -> False
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "merge_token_lists_fast")
pub fn merge_token_lists_fast(existing: String, added: String) -> String

@target(erlang)
pub fn merge_token_lists_fast(existing: String, added: String) -> String {
  case existing, added {
    "", _ -> added
    _, "" -> existing
    _, _ ->
      case has_space_tab_lf(existing) || has_space_tab_lf(added) {
        False ->
          case existing == added {
            True -> existing
            False -> existing <> " " <> added
          }
        True -> {
          let existing_tokens = split_ascii_ws(existing)
          let added_tokens = split_ascii_ws(added)
          let merged =
            list.fold(added_tokens, existing_tokens, fn(acc, token) {
              case list.contains(acc, token) {
                True -> acc
                False -> list.append(acc, [token])
              }
            })
          string.join(merged, " ")
        }
      }
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "single_event_names")
pub fn single_event_names(name: String) -> List(String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "make_static_bound_dispatch")
pub fn make_static_bound_dispatch(erased_msg: Erased) -> fn(a) -> Option(Erased)

@target(erlang)
pub fn make_static_bound_dispatch(
  erased_msg: Erased,
) -> fn(a) -> Option(Erased) {
  fn(_) { Some(erased_msg) }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_static_bound_dispatch")
pub fn is_static_bound_dispatch(f: fn(a) -> Option(Erased)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "get_static_bound_msg")
pub fn get_static_bound_msg(f: fn(a) -> Option(Erased)) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "str_cmp_int")
pub fn str_cmp_int(a: String, b: String) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "sort_list")
pub fn sort_list(items: List(a), cmp: fn(a, a) -> Int) -> List(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_head_engine")
pub fn register_head_engine(fold_fn: fn(a) -> b, sig_fn: fn(b) -> String) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_head_fold")
pub fn call_head_fold(root_node: a, fallback: b) -> b

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_head_sig")
pub fn call_head_sig(resolved: a) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_mount_engine")
pub fn register_mount_engine(
  attach_fn: Erased,
  patch_fn: Erased,
  stop_all_fn: Erased,
  restart_all_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_mount_attach")
pub fn call_mount_attach(
  env: a,
  dom: host_node,
  mounts: List(Erased),
) -> Option(Vec(b))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_mount_patch")
pub fn call_mount_patch(
  env: a,
  dom: host_node,
  old_mounts: Option(Vec(b)),
  new_mounts: List(Erased),
) -> Option(Vec(b))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_mount_stop_all")
pub fn call_mount_stop_all(vec: Vec(a)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_mount_restart_all")
pub fn call_mount_restart_all(env: a, vec: Vec(b)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_cmd_engine")
pub fn register_cmd_engine(
  enqueue_fn: Erased,
  cancel_all_fn: Erased,
  is_running_fn: Erased,
  collect_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_cmd_enqueue")
pub fn call_cmd_enqueue(env: a, inst: b, cmd: c) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_cmd_cancel_all")
pub fn call_cmd_cancel_all(env: a, inst: b) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_cmd_is_running")
pub fn call_cmd_is_running(inst: a, name: String, group: Option(String)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_cmd_collect_pending")
pub fn call_cmd_collect_pending(
  insts: Vec(a),
  out: Vec(b),
  make_info: fn(String, String, Option(String), String) -> b,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_sub_engine")
pub fn register_sub_engine(reconcile_fn: Erased, stop_all_fn: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_sub_reconcile")
pub fn call_sub_reconcile(env: a, inst: b, sub_tree: c) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_sub_stop_all")
pub fn call_sub_stop_all(env: a, inst: b) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_observer_engine")
pub fn register_observer_engine(
  reconcile_fn: Erased,
  stop_all_fn: Erased,
  park_fn: Erased,
  unpark_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_observer_reconcile")
pub fn call_observer_reconcile(env: a, inst: b, observers: c) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_observer_stop_all")
pub fn call_observer_stop_all(inst: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_observer_park")
pub fn call_observer_park(inst: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_observer_unpark")
pub fn call_observer_unpark(env: a, inst: b, observers: c) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_share_engine")
pub fn register_share_engine(
  init_fn: Erased,
  bind_fn: Erased,
  unbind_fn: Erased,
  read_fn: Erased,
  sync_fn: Erased,
  send_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_init")
pub fn call_share_init(
  inst: a,
  shares: List(Erased),
  unpack: fn(Erased) -> b,
  model: Erased,
  props: Erased,
) -> Result(Nil, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_bind")
pub fn call_share_bind(
  inst: a,
  reads: List(Erased),
  unpack: fn(Erased) -> b,
) -> Result(Nil, String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_unbind")
pub fn call_share_unbind(inst: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_read")
pub fn call_share_read(inst: a, key_id: String) -> Option(Erased)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_sync")
pub fn call_share_sync(env: a, inst: b) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_share_send")
pub fn call_share_send(env: a, inst: b, key_id: String, msg: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_ka_engine")
pub fn register_ka_engine(
  restore_fn: Erased,
  park_fn: Erased,
  sweep_fn: Erased,
  evict_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_ka_restore")
pub fn call_ka_restore(
  env: a,
  owner: b,
  key: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  patch_fn: fn(mnode) -> mnode,
  mount_fresh: fn() -> mnode,
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_ka_park")
pub fn call_ka_park(
  env: a,
  owner: b,
  key: String,
  policy: Erased,
  inner: mnode,
  disposing: Bool,
) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_ka_sweep")
pub fn call_ka_sweep(env: a, owner: b) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_ka_evict")
pub fn call_ka_evict(env: a, batch: Vec(b)) -> Nil

// --- Tree-Shakeable Child, Headless, Head Tree & Slot Outlet Engine Registries ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "cached_ops")
pub fn cached_ops(id: Int, init: fn() -> a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_child_normal_engine")
pub fn register_child_normal_engine(mount_fn: Erased, patch_fn: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_child_feature_engine")
pub fn register_child_feature_engine(mount_fn: Erased, patch_fn: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_child_lazy_engine")
pub fn register_child_lazy_engine(
  mount_fn: Erased,
  patch_fn: Erased,
  status_fn: Erased,
  subscribe_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_mount")
pub fn call_child_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_patch")
pub fn call_child_patch(
  ops: ops,
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: inst,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_feature_mount")
pub fn call_child_feature_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_feature_patch")
pub fn call_child_feature_patch(
  ops: ops,
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: inst,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_lazy_mount")
pub fn call_child_lazy_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_child_lazy_patch")
pub fn call_child_lazy_patch(
  ops: ops,
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: inst,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_lazy_status")
pub fn call_lazy_status(lazy_comp: Erased) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_lazy_subscribe")
pub fn call_lazy_subscribe(lazy_comp: Erased, cb: fn() -> Nil) -> fn() -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_headless_engine")
pub fn register_headless_engine(
  mount_fn: Erased,
  patch_fn: Erased,
  rerender_fn: Erased,
  logic_data_fn: Erased,
  def_id_fn: Erased,
  parts_fn: Erased,
  make_part_ctx_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_mount")
pub fn call_headless_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_patch")
pub fn call_headless_patch(
  ops: ops,
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: inst,
  spec: spec,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_rerender")
pub fn call_headless_rerender(ops: ops, tree: tree, inst: inst) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_logic_data")
pub fn call_headless_logic_data(comp: Erased) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_def_id")
pub fn call_headless_def_id(comp: Erased) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_parts_fn")
pub fn call_headless_parts_fn(
  comp: Erased,
) -> fn(Erased, Erased, Erased) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_headless_make_part_ctx")
pub fn call_headless_make_part_ctx(ctx: ContextInstance) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_head_tree_engine")
pub fn register_head_tree_engine(sync_fn: Erased, compute_fn: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_head_tree_sync")
pub fn call_head_tree_sync(env: env) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_head_tree_compute")
pub fn call_head_tree_compute(env: env, fallback: a) -> a

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "register_slot_engine")
pub fn register_slot_engine(
  mount_fn: Erased,
  finish_fn: Erased,
  refresh_fn: Erased,
  refresh_all_fn: Erased,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_slot_mount")
pub fn call_slot_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  name: String,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_slot_finish")
pub fn call_slot_finish(
  ops: ops,
  tree: tree,
  scope: scope,
  name: String,
  owner: inst,
  tree_parent: inst,
  prefix: String,
  slot_vnode: vnode,
  inner: mnode,
  parent_dom: h,
) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_slot_refresh")
pub fn call_slot_refresh(
  ops: ops,
  tree: tree,
  owner: inst,
  outlet: outlet,
  new_vnode: vnode,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "call_slot_refresh_all")
pub fn call_slot_refresh_all(ops: ops, tree: tree, inst: inst) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "try_encode_uri_component")
pub fn try_encode_uri_component(s: String) -> Result(String, String)

@target(erlang)
pub fn try_encode_uri_component(s: String) -> Result(String, String) {
  Ok(encode_uri_component_lossy(s))
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "encode_uri_component_lossy")
pub fn encode_uri_component_lossy(s: String) -> String

@target(erlang)
pub fn encode_uri_component_lossy(s: String) -> String {
  encode_uri_bytes(bit_array.from_string(s), string_tree.new())
  |> string_tree.to_string
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "decode_uri_component")
pub fn decode_uri_component(s: String) -> Result(String, String)

@target(erlang)
pub fn decode_uri_component(s: String) -> Result(String, String) {
  case decode_uri_bytes(bit_array.from_string(s), []) {
    Ok(chunks) ->
      case bit_array.to_string(bit_array.concat(list.reverse(chunks))) {
        Ok(decoded) -> Ok(decoded)
        Error(_) -> Error("URI malformed")
      }
    Error(err) -> Error(err)
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_blocked_url")
pub fn is_blocked_url(value: String) -> Bool

@target(erlang)
pub fn is_blocked_url(value: String) -> Bool {
  let normalized =
    strip_ctrl_space_and_lower(bit_array.from_string(value), string_tree.new())
    |> string_tree.to_string
  string.starts_with(normalized, "javascript:")
  || string.starts_with(normalized, "vbscript:")
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ascii_lower")
pub fn ascii_lower(value: String) -> String

@target(erlang)
pub fn ascii_lower(value: String) -> String {
  let bytes = bit_array.from_string(value)
  case has_ascii_upper(bytes) {
    False -> value
    True ->
      ascii_lower_loop(bytes, []) |> bit_array.concat |> unwrap_utf8(value)
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "is_negative_zero")
pub fn is_negative_zero(x: Float) -> Bool

@target(erlang)
pub fn is_negative_zero(x: Float) -> Bool {
  case <<x:float>> {
    <<1:1, 0:63>> -> True
    _ -> False
  }
}

// --- Dynamic Import & Promise Interop ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "dynamic_import")
pub fn dynamic_import(
  path: String,
  on_ok: fn(Erased) -> Nil,
  on_err: fn(String) -> Nil,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "await_promise")
pub fn await_promise(
  promise: Erased,
  on_ok: fn(a) -> Nil,
  on_err: fn(String) -> Nil,
) -> Nil

// --- Erlang Pure Gleam Helpers ---

@target(erlang)
fn is_ascii_alnum_byte(b: Int) -> Bool {
  { b >= 48 && b <= 57 } || { b >= 65 && b <= 90 } || { b >= 97 && b <= 122 }
}

@target(erlang)
fn is_ascii_alnum_only(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<b:8, rest:bits>> ->
      case is_ascii_alnum_byte(b) {
        True -> is_ascii_alnum_only(rest)
        False -> False
      }
    _ -> False
  }
}

@target(erlang)
fn escape_id_segment_loop(bytes: BitArray, acc: StringTree) -> StringTree {
  case bytes {
    <<>> -> acc
    <<b:8, rest:bits>> if b < 128 ->
      case is_ascii_alnum_byte(b) {
        True ->
          escape_id_segment_loop(
            rest,
            string_tree.append(acc, ascii_byte_to_string(b)),
          )
        False ->
          escape_id_segment_loop(
            rest,
            string_tree.append(acc, "_" <> base36_lower(b) <> "_"),
          )
      }
    <<cp:utf8_codepoint, rest:bits>> -> {
      let code = string.utf_codepoint_to_int(cp)
      escape_id_segment_loop(
        rest,
        string_tree.append(acc, "_" <> base36_lower(code) <> "_"),
      )
    }
    <<b:8, rest:bits>> ->
      escape_id_segment_loop(
        rest,
        string_tree.append(acc, "_" <> base36_lower(b) <> "_"),
      )
    _ -> acc
  }
}

@target(erlang)
fn base36_lower(n: Int) -> String {
  case int.to_base_string(n, 36) {
    Ok(s) -> ascii_lower(s)
    Error(_) -> "0"
  }
}

@target(erlang)
fn ascii_byte_to_string(b: Int) -> String {
  case bit_array.to_string(<<b:8>>) {
    Ok(s) -> s
    Error(_) -> ""
  }
}

@target(erlang)
fn has_space_tab_lf(s: String) -> Bool {
  has_ascii_ws_byte(bit_array.from_string(s))
}

@target(erlang)
fn has_ascii_ws_byte(bytes: BitArray) -> Bool {
  // Match JS `merge_token_lists_fast` fast-path predicate (" ", "\t", "\n" only; CR stays on fast path).
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b == 32 || b == 9 || b == 10 -> True
    <<_b:8, rest:bits>> -> has_ascii_ws_byte(rest)
    _ -> False
  }
}

@target(erlang)
fn split_ascii_ws(s: String) -> List(String) {
  split_ascii_ws_loop(bit_array.from_string(s), [], [])
  |> list.reverse
}

@target(erlang)
fn split_ascii_ws_loop(
  bytes: BitArray,
  current: List(BitArray),
  tokens: List(String),
) -> List(String) {
  case bytes {
    <<>> ->
      case current {
        [] -> tokens
        _ -> [
          bit_array.concat(list.reverse(current)) |> unwrap_utf8(""),
          ..tokens
        ]
      }
    <<b:8, rest:bits>> if b == 32 || b == 9 || b == 10 || b == 13 ->
      case current {
        [] -> split_ascii_ws_loop(rest, [], tokens)
        _ -> {
          let tok = bit_array.concat(list.reverse(current)) |> unwrap_utf8("")
          split_ascii_ws_loop(rest, [], [tok, ..tokens])
        }
      }
    <<b:8, rest:bits>> ->
      split_ascii_ws_loop(rest, [<<b:8>>, ..current], tokens)
    _ -> tokens
  }
}

@target(erlang)
fn is_uri_unreserved(b: Int) -> Bool {
  is_ascii_alnum_byte(b)
  || b == 45
  || b == 95
  || b == 46
  || b == 33
  || b == 126
  || b == 42
  || b == 39
  || b == 40
  || b == 41
}

@target(erlang)
fn hex_upper_nibble(n: Int) -> String {
  case n {
    0 -> "0"
    1 -> "1"
    2 -> "2"
    3 -> "3"
    4 -> "4"
    5 -> "5"
    6 -> "6"
    7 -> "7"
    8 -> "8"
    9 -> "9"
    10 -> "A"
    11 -> "B"
    12 -> "C"
    13 -> "D"
    14 -> "E"
    _ -> "F"
  }
}

@target(erlang)
fn encode_uri_bytes(bytes: BitArray, acc: StringTree) -> StringTree {
  case bytes {
    <<>> -> acc
    <<b:8, rest:bits>> ->
      case is_uri_unreserved(b) {
        True ->
          encode_uri_bytes(
            rest,
            string_tree.append(acc, ascii_byte_to_string(b)),
          )
        False -> {
          let hi = int.bitwise_shift_right(b, 4)
          let lo = int.bitwise_and(b, 15)
          encode_uri_bytes(
            rest,
            string_tree.append(
              acc,
              "%" <> hex_upper_nibble(hi) <> hex_upper_nibble(lo),
            ),
          )
        }
      }
    _ -> acc
  }
}

@target(erlang)
fn hex_digit_val(b: Int) -> Result(Int, Nil) {
  case b {
    _ if b >= 48 && b <= 57 -> Ok(b - 48)
    _ if b >= 65 && b <= 70 -> Ok(b - 55)
    _ if b >= 97 && b <= 102 -> Ok(b - 87)
    _ -> Error(Nil)
  }
}

@target(erlang)
fn decode_uri_bytes(
  bytes: BitArray,
  acc: List(BitArray),
) -> Result(List(BitArray), String) {
  case bytes {
    <<>> -> Ok(acc)
    <<37:8, h:8, l:8, rest:bits>> ->
      case hex_digit_val(h), hex_digit_val(l) {
        Ok(hi), Ok(lo) -> {
          let byte = int.bitwise_or(int.bitwise_shift_left(hi, 4), lo)
          decode_uri_bytes(rest, [<<byte:8>>, ..acc])
        }
        _, _ -> Error("URI malformed")
      }
    <<37:8, _rest:bits>> -> Error("URI malformed")
    <<b:8, rest:bits>> -> decode_uri_bytes(rest, [<<b:8>>, ..acc])
    _ -> Error("URI malformed")
  }
}

@target(erlang)
fn strip_ctrl_space_and_lower(bytes: BitArray, acc: StringTree) -> StringTree {
  case bytes {
    <<>> -> acc
    <<b:8, rest:bits>> if b <= 32 || b == 127 ->
      strip_ctrl_space_and_lower(rest, acc)
    <<b:8, rest:bits>> if b >= 65 && b <= 90 ->
      strip_ctrl_space_and_lower(
        rest,
        string_tree.append(acc, ascii_byte_to_string(b + 32)),
      )
    <<b:8, rest:bits>> if b < 128 ->
      strip_ctrl_space_and_lower(
        rest,
        string_tree.append(acc, ascii_byte_to_string(b)),
      )
    <<cp:utf8_codepoint, rest:bits>> ->
      strip_ctrl_space_and_lower(
        rest,
        string_tree.append(acc, string.from_utf_codepoints([cp])),
      )
    <<_b:8, rest:bits>> -> strip_ctrl_space_and_lower(rest, acc)
    _ -> acc
  }
}

@target(erlang)
fn has_ascii_upper(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b >= 65 && b <= 90 -> True
    <<_b:8, rest:bits>> -> has_ascii_upper(rest)
    _ -> False
  }
}

@target(erlang)
fn ascii_lower_loop(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> list.reverse(acc)
    <<b:8, rest:bits>> if b >= 65 && b <= 90 ->
      ascii_lower_loop(rest, [<<{ b + 32 }:8>>, ..acc])
    <<b:8, rest:bits>> -> ascii_lower_loop(rest, [<<b:8>>, ..acc])
    _ -> list.reverse(acc)
  }
}

@target(erlang)
/// Format a finite BEAM float using exact JS `gleam/float.to_string` semantics
/// (ECMA-262 shortest decimal thresholds + `.0` suffix on integer-valued floats).
pub fn format_js_float(f: Float) -> String {
  // Numeric bounds equate both +0.0 and -0.0 on OTP 27+ (where `==` compiles to `=:=`).
  case f >=. 0.0 && f <=. 0.0 {
    True -> "0.0"
    False ->
      case f <. 0.0 {
        True -> "-" <> format_positive_js_float(float.negate(f))
        False -> format_positive_js_float(f)
      }
  }
}

@target(erlang)
/// Format a finite BEAM float using exact ECMA-262 `Number::toString` / JS `String(f)`
/// semantics (used by browser controlled-input `.value` writers and SSR `FloatProp`).
pub fn format_js_number(f: Float) -> String {
  case f >=. 0.0 && f <=. 0.0 {
    True -> "0"
    False ->
      case f <. 0.0 {
        True -> "-" <> format_positive_js_number(float.negate(f))
        False -> format_positive_js_number(f)
      }
  }
}

@target(erlang)
fn decompose_positive_float(f: Float) -> #(String, Int, Int) {
  let raw = float.to_string(f)
  let #(mantissa, exp_int) = case string.split_once(raw, "e") {
    Ok(#(m, e)) -> {
      let clean_e = case string.starts_with(e, "+") {
        True -> string.drop_start(e, 1)
        False -> e
      }
      #(m, case int.parse(clean_e) {
        Ok(n) -> n
        Error(_) -> 0
      })
    }
    Error(Nil) -> #(raw, 0)
  }
  let #(int_part, frac_part) = case string.split_once(mantissa, ".") {
    Ok(parts) -> parts
    Error(Nil) -> #(mantissa, "")
  }
  let raw_digits = int_part <> frac_part
  let initial_n = bit_array.byte_size(bit_array.from_string(int_part)) + exp_int
  let #(trimmed_lead, n) = strip_leading_zeros(raw_digits, initial_n)
  let digits = strip_trailing_zeros(trimmed_lead)
  let k = bit_array.byte_size(bit_array.from_string(digits))
  #(digits, k, n)
}

@target(erlang)
fn format_positive_js_float(f: Float) -> String {
  let #(digits, k, n) = decompose_positive_float(f)
  case k <= n && n <= 21 {
    True -> digits <> string.repeat("0", n - k) <> ".0"
    False ->
      case n > 0 && n <= 21 {
        True ->
          string.slice(digits, 0, n) <> "." <> string.slice(digits, n, k - n)
        False ->
          case n > -6 && n <= 0 {
            True -> "0." <> string.repeat("0", 0 - n) <> digits
            False -> {
              let exp_str = int.to_string(n - 1)
              case k == 1 {
                True -> digits <> ".0e" <> exp_str
                False ->
                  string.slice(digits, 0, 1)
                  <> "."
                  <> string.slice(digits, 1, k - 1)
                  <> "e"
                  <> exp_str
              }
            }
          }
      }
  }
}

@target(erlang)
fn format_positive_js_number(f: Float) -> String {
  let #(digits, k, n) = decompose_positive_float(f)
  case k <= n && n <= 21 {
    True -> digits <> string.repeat("0", n - k)
    False ->
      case n > 0 && n <= 21 {
        True ->
          string.slice(digits, 0, n) <> "." <> string.slice(digits, n, k - n)
        False ->
          case n > -6 && n <= 0 {
            True -> "0." <> string.repeat("0", 0 - n) <> digits
            False -> {
              let exp = n - 1
              let exp_str = case exp >= 0 {
                True -> "+" <> int.to_string(exp)
                False -> int.to_string(exp)
              }
              case k == 1 {
                True -> digits <> "e" <> exp_str
                False ->
                  string.slice(digits, 0, 1)
                  <> "."
                  <> string.slice(digits, 1, k - 1)
                  <> "e"
                  <> exp_str
              }
            }
          }
      }
  }
}

@target(erlang)
/// Byte-exact ASCII single split (avoids Erlang grapheme-cluster matching on combining marks).
pub fn split_once_ascii_byte(
  s: String,
  needle: Int,
) -> Result(#(String, String), Nil) {
  let bytes = bit_array.from_string(s)
  split_once_ascii_loop(bytes, bytes, needle, 0)
}

@target(erlang)
fn split_once_ascii_loop(
  full: BitArray,
  cursor: BitArray,
  needle: Int,
  idx: Int,
) -> Result(#(String, String), Nil) {
  case cursor {
    <<>> -> Error(Nil)
    <<b:8, rest:bits>> if b == needle ->
      case bit_array.slice(full, 0, idx) {
        Ok(before_bytes) ->
          Ok(#(unwrap_utf8(before_bytes, ""), unwrap_utf8(rest, "")))
        Error(_) -> Error(Nil)
      }
    <<_b:8, rest:bits>> -> split_once_ascii_loop(full, rest, needle, idx + 1)
    _ -> Error(Nil)
  }
}

@target(erlang)
/// Byte-exact ASCII split (avoids Erlang grapheme-cluster matching on combining marks).
pub fn split_ascii_byte(s: String, needle: Int) -> List(String) {
  let bytes = bit_array.from_string(s)
  split_ascii_loop(bytes, bytes, needle, 0, 0, [])
  |> list.reverse
}

@target(erlang)
fn split_ascii_loop(
  full: BitArray,
  cursor: BitArray,
  needle: Int,
  start: Int,
  idx: Int,
  acc: List(String),
) -> List(String) {
  case cursor {
    <<>> -> {
      let part = case bit_array.slice(full, start, idx - start) {
        Ok(slice) -> unwrap_utf8(slice, "")
        Error(_) -> ""
      }
      [part, ..acc]
    }
    <<b:8, rest:bits>> if b == needle -> {
      let part = case bit_array.slice(full, start, idx - start) {
        Ok(slice) -> unwrap_utf8(slice, "")
        Error(_) -> ""
      }
      split_ascii_loop(full, rest, needle, idx + 1, idx + 1, [part, ..acc])
    }
    <<_b:8, rest:bits>> ->
      split_ascii_loop(full, rest, needle, start, idx + 1, acc)
    _ -> acc
  }
}

@target(erlang)
/// Drop `byte_count` raw UTF-8 bytes from the start of `s` (safe when the caller
/// already matched an exact prefix of length `byte_count`).
pub fn drop_prefix_bytes(s: String, byte_count: Int) -> String {
  let bytes = bit_array.from_string(s)
  let total = bit_array.byte_size(bytes)
  case byte_count >= total {
    True -> ""
    False ->
      case bit_array.slice(bytes, byte_count, total - byte_count) {
        Ok(rest) -> unwrap_utf8(rest, "")
        Error(_) -> ""
      }
  }
}

@target(erlang)
/// Trim leading and trailing Unicode `Pattern_White_Space` code points (exact
/// 11-codepoint set used by Gleam `gleam_stdlib`'s JS `string.trim`, without
/// Erlang grapheme-cluster merging on combining marks).
pub fn trim_pattern_whitespace(s: String) -> String {
  let cps =
    string.to_utf_codepoints(s)
    |> drop_leading_pattern_ws
    |> list.reverse
    |> drop_leading_pattern_ws
    |> list.reverse
  string.from_utf_codepoints(cps)
}

@target(erlang)
fn is_pattern_ws_codepoint(cp: Int) -> Bool {
  { cp >= 0x0009 && cp <= 0x000D }
  || cp == 0x0020
  || cp == 0x0085
  || cp == 0x200E
  || cp == 0x200F
  || cp == 0x2028
  || cp == 0x2029
}

@target(erlang)
fn drop_leading_pattern_ws(cps: List(UtfCodepoint)) -> List(UtfCodepoint) {
  case cps {
    [first, ..rest] ->
      case is_pattern_ws_codepoint(string.utf_codepoint_to_int(first)) {
        True -> drop_leading_pattern_ws(rest)
        False -> cps
      }
    [] -> []
  }
}

@target(erlang)
fn strip_leading_zeros(s: String, n: Int) -> #(String, Int) {
  case bit_array.from_string(s) {
    <<48:8, rest:bits>> -> strip_leading_zeros(unwrap_utf8(rest, ""), n - 1)
    _ -> #(s, n)
  }
}

@target(erlang)
fn strip_trailing_zeros(s: String) -> String {
  case
    string.ends_with(s, "0")
    && bit_array.byte_size(bit_array.from_string(s)) > 1
  {
    True -> strip_trailing_zeros(string.drop_end(s, 1))
    False -> s
  }
}

@target(erlang)
fn has_script_escape_bytes(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<60:8, _rest:bits>> -> True
    <<0xe2:8, 0x80:8, 0xa8:8, _rest:bits>> -> True
    <<0xe2:8, 0x80:8, 0xa9:8, _rest:bits>> -> True
    <<_b:8, rest:bits>> -> has_script_escape_bytes(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_script_bytes(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<60:8, rest:bits>> ->
      escape_script_bytes(rest, [<<"\\u003c":utf8>>, ..acc])
    <<0xe2:8, 0x80:8, 0xa8:8, rest:bits>> ->
      escape_script_bytes(rest, [<<"\\u2028":utf8>>, ..acc])
    <<0xe2:8, 0x80:8, 0xa9:8, rest:bits>> ->
      escape_script_bytes(rest, [<<"\\u2029":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_script_bytes(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

@target(erlang)
fn has_path_escape_bytes(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b == 92 || b == 47 || b == 91 || b == 93 -> True
    <<_b:8, rest:bits>> -> has_path_escape_bytes(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_path_bytes(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<92:8, rest:bits>> -> escape_path_bytes(rest, [<<"\\\\":utf8>>, ..acc])
    <<47:8, rest:bits>> -> escape_path_bytes(rest, [<<"\\/":utf8>>, ..acc])
    <<91:8, rest:bits>> -> escape_path_bytes(rest, [<<"\\[":utf8>>, ..acc])
    <<93:8, rest:bits>> -> escape_path_bytes(rest, [<<"\\]":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_path_bytes(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

@target(erlang)
fn unwrap_utf8(bytes: BitArray, fallback: String) -> String {
  case bit_array.to_string(bytes) {
    Ok(s) -> s
    Error(_) -> fallback
  }
}
