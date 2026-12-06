import gleam/dynamic.{type Dynamic}
import gleam/option.{type Option}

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

@external(javascript, "../../lui_ffi.mjs", "unsafe_coerce")
pub fn unsafe_coerce(value: a) -> b

@external(javascript, "../../lui_ffi.mjs", "unsafe_coerce")
pub fn instance_context(instance: Instance(host_node)) -> ContextInstance

@external(javascript, "../../lui_ffi.mjs", "ctx_instance_id")
pub fn ctx_instance_id(instance: ContextInstance) -> Int

@external(javascript, "../../lui_ffi.mjs", "ctx_instance_depth")
pub fn ctx_instance_depth(instance: ContextInstance) -> Int

@external(javascript, "../../lui_ffi.mjs", "ctx_instance_path")
pub fn ctx_instance_path(instance: ContextInstance) -> String

@external(javascript, "../../lui_ffi.mjs", "identical")
pub fn identical(a: a, b: a) -> Bool

pub fn fast_equal(a: a, b: a) -> Bool {
  identical(a, b) || a == b
}

@external(javascript, "../../lui_ffi.mjs", "next_uid")
pub fn next_uid() -> Int

@external(javascript, "../../lui_ffi.mjs", "object_identity_token")
pub fn object_identity_token(value: Erased) -> Int

// Monomorphic package-instance lazy-once singleton slots (NO generic string-to-key cache!)
@external(javascript, "../../lui_ffi.mjs", "feature_registry_key_once")
pub fn feature_registry_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "query_client_key_once")
pub fn query_client_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "feature_provider_once")
pub fn feature_provider_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "html_sub_document_key_once")
pub fn html_sub_document_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "html_sub_window_key_once")
pub fn html_sub_window_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "html_sub_raf_key_once")
pub fn html_sub_raf_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "html_sub_every_key_once")
pub fn html_sub_every_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "html_sub_popstate_key_once")
pub fn html_sub_popstate_key_once(make: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "register_test_node")
pub fn register_test_node(node: a) -> a

@external(javascript, "../../lui_ffi.mjs", "is_test_node")
pub fn is_test_node(node: a) -> Bool

@external(javascript, "../../lui_ffi.mjs", "mark_browser_host")
pub fn mark_browser_host(host: a) -> a

@external(javascript, "../../lui_ffi.mjs", "is_browser_host")
pub fn is_browser_host(host: a) -> Bool

@external(javascript, "../../lui_ffi.mjs", "register_browser_node")
pub fn register_browser_node(node: a) -> HostNode

@external(javascript, "../../lui_ffi.mjs", "is_browser_node")
pub fn is_browser_node(node: a) -> Bool

// --- Mutable Ref ---

@external(javascript, "../../lui_ffi.mjs", "new_ref")
pub fn new_ref(initial: a) -> Ref(a)

@external(javascript, "../../lui_ffi.mjs", "get_ref")
pub fn get_ref(ref: Ref(a)) -> a

@external(javascript, "../../lui_ffi.mjs", "set_ref")
pub fn set_ref(ref: Ref(a), value: a) -> Nil

// --- Indexed Vec ---

@external(javascript, "../../lui_ffi.mjs", "vec_new")
pub fn vec_new() -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_of1")
pub fn vec_of1(a: a) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "empty_vec")
pub fn empty_vec() -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_with_length")
pub fn vec_with_length(len: Int, fill: a) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_copy_prefix")
pub fn vec_copy_prefix(
  src: Vec(a),
  prefix_len: Int,
  total_len: Int,
  fill: a,
) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_truncate")
pub fn vec_truncate(v: Vec(a), new_len: Int) -> Nil

@external(javascript, "../../lui_ffi.mjs", "vec_from_list")
pub fn vec_from_list(xs: List(a)) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_to_list")
pub fn vec_to_list(v: Vec(a)) -> List(a)

@external(javascript, "../../lui_ffi.mjs", "vec_length")
pub fn vec_length(v: Vec(a)) -> Int

@external(javascript, "../../lui_ffi.mjs", "vec_get")
pub fn vec_get(v: Vec(a), index: Int) -> a

@external(javascript, "../../lui_ffi.mjs", "vec_get_opt")
pub fn vec_get_opt(v: Vec(a), index: Int) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "vec_set")
pub fn vec_set(v: Vec(a), index: Int, value: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "vec_push")
pub fn vec_push(v: Vec(a), value: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "vec_pop")
pub fn vec_pop(v: Vec(a)) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "vec_clear")
pub fn vec_clear(v: Vec(a)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "vec_slice")
pub fn vec_slice(v: Vec(a), start: Int, end: Int) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_join")
pub fn vec_join(v: Vec(String), sep: String) -> String

@external(javascript, "../../lui_ffi.mjs", "vec_sort_by")
pub fn vec_sort_by(v: Vec(a), cmp: fn(a, a) -> Int) -> Nil

@external(javascript, "../../lui_ffi.mjs", "vec_copy")
pub fn vec_copy(v: Vec(a)) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "vec_reverse")
pub fn vec_reverse(v: Vec(a)) -> Nil

// --- Unboxed Int32Vec ---

@external(javascript, "../../lui_ffi.mjs", "int32_new")
pub fn int32_new(len: Int) -> Int32Vec

@external(javascript, "../../lui_ffi.mjs", "int32_length")
pub fn int32_length(v: Int32Vec) -> Int

@external(javascript, "../../lui_ffi.mjs", "int32_get")
pub fn int32_get(v: Int32Vec, index: Int) -> Int

@external(javascript, "../../lui_ffi.mjs", "int32_set")
pub fn int32_set(v: Int32Vec, index: Int, value: Int) -> Nil

// --- MutMap ---

@external(javascript, "../../lui_ffi.mjs", "map_new")
pub fn map_new() -> MutMap(k, v)

@external(javascript, "../../lui_ffi.mjs", "map_get")
pub fn map_get(m: MutMap(k, v), key: k) -> Option(v)

@external(javascript, "../../lui_ffi.mjs", "map_set")
pub fn map_set(m: MutMap(k, v), key: k, value: v) -> Nil

@external(javascript, "../../lui_ffi.mjs", "map_delete")
pub fn map_delete(m: MutMap(k, v), key: k) -> Bool

@external(javascript, "../../lui_ffi.mjs", "map_has")
pub fn map_has(m: MutMap(k, v), key: k) -> Bool

@external(javascript, "../../lui_ffi.mjs", "map_clear")
pub fn map_clear(m: MutMap(k, v)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "map_size")
pub fn map_size(m: MutMap(k, v)) -> Int

@external(javascript, "../../lui_ffi.mjs", "map_values")
pub fn map_values(m: MutMap(k, v)) -> List(v)

@external(javascript, "../../lui_ffi.mjs", "map_keys")
pub fn map_keys(m: MutMap(k, v)) -> List(k)

@external(javascript, "../../lui_ffi.mjs", "map_entries")
pub fn map_entries(m: MutMap(k, v)) -> List(#(k, v))

@external(javascript, "../../lui_ffi.mjs", "map_values_vec")
pub fn map_values_vec(m: MutMap(k, v)) -> Vec(v)

// --- MutSet ---

@external(javascript, "../../lui_ffi.mjs", "set_new")
pub fn set_new() -> MutSet(a)

@external(javascript, "../../lui_ffi.mjs", "set_add")
pub fn set_add(s: MutSet(a), value: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "set_delete")
pub fn set_delete(s: MutSet(a), value: a) -> Bool

@external(javascript, "../../lui_ffi.mjs", "set_has")
pub fn set_has(s: MutSet(a), value: a) -> Bool

@external(javascript, "../../lui_ffi.mjs", "set_clear")
pub fn set_clear(s: MutSet(a)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "set_size")
pub fn set_size(s: MutSet(a)) -> Int

@external(javascript, "../../lui_ffi.mjs", "set_to_list")
pub fn set_to_list(s: MutSet(a)) -> List(a)

@external(javascript, "../../lui_ffi.mjs", "set_to_vec")
pub fn set_to_vec(s: MutSet(a)) -> Vec(a)

// --- Scheduling & Clocks ---

@external(javascript, "../../lui_ffi.mjs", "schedule_microtask")
pub fn schedule_microtask(task: fn() -> Nil) -> Nil

@external(javascript, "../../lui_ffi.mjs", "set_timeout")
pub fn set_timeout(delay_ms: Int, cb: fn() -> Nil) -> TimerId

@external(javascript, "../../lui_ffi.mjs", "clear_timeout")
pub fn clear_timeout(id: TimerId) -> Nil

@external(javascript, "../../lui_ffi.mjs", "set_interval")
pub fn set_interval(delay_ms: Int, cb: fn() -> Nil) -> TimerId

@external(javascript, "../../lui_ffi.mjs", "clear_interval")
pub fn clear_interval(id: TimerId) -> Nil

@external(javascript, "../../lui_ffi.mjs", "request_animation_frame")
pub fn request_animation_frame(cb: fn(Float) -> Nil) -> TimerId

@external(javascript, "../../lui_ffi.mjs", "cancel_animation_frame")
pub fn cancel_animation_frame(id: TimerId) -> Nil

@external(javascript, "../../lui_ffi.mjs", "now_ms")
pub fn now_ms() -> Int

@external(javascript, "../../lui_ffi.mjs", "perf_now")
pub fn perf_now() -> Float

// --- Error Boundaries ---

@external(javascript, "../../lui_ffi.mjs", "try_call")
pub fn try_call(f: fn() -> a) -> Result(a, String)

@external(javascript, "../../lui_ffi.mjs", "try_call1")
pub fn try_call1(f: fn(a) -> b, x: a) -> Result(b, String)

@external(javascript, "../../lui_ffi.mjs", "try_call2")
pub fn try_call2(f: fn(a, b) -> c, x: a, y: b) -> Result(c, String)

@external(javascript, "../../lui_ffi.mjs", "try_call3")
pub fn try_call3(f: fn(a, b, c) -> d, x: a, y: b, z: c) -> Result(d, String)

@external(javascript, "../../lui_ffi.mjs", "try_finally")
pub fn try_finally(body: fn() -> a, cleanup: fn() -> Nil) -> a

// --- JSON, Escaping, URI & Security ---

/// Validates that a parsed/produced JS value is a strict acyclic JSON wire graph.
@external(javascript, "../../lui_ffi.mjs", "is_json_wire")
pub fn is_json_wire(value: Dynamic) -> Bool

/// Strict safe-integer check (`Number.isSafeInteger`).
@external(javascript, "../../lui_ffi.mjs", "is_safe_int")
pub fn is_safe_int(value: Int) -> Bool

/// Strict finite number check (`Number.isFinite`).
@external(javascript, "../../lui_ffi.mjs", "is_finite_float")
pub fn is_finite_float(value: Float) -> Bool

@external(javascript, "../../lui_ffi.mjs", "json_stringify")
pub fn json_stringify(value: Erased) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "json_parse")
pub fn json_parse(raw: String) -> Result(Erased, String)

@external(javascript, "../../lui_ffi.mjs", "encode_query_snapshot")
pub fn encode_query_snapshot(
  rows: List(#(String, String, Erased, Int)),
) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "decode_query_snapshot")
pub fn decode_query_snapshot(
  raw_json: String,
) -> Result(List(#(String, String, Erased, Int)), String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_string")
pub fn decode_json_string(value: Erased) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_int")
pub fn decode_json_int(value: Erased) -> Result(Int, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_float")
pub fn decode_json_float(value: Erased) -> Result(Float, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_bool")
pub fn decode_json_bool(value: Erased) -> Result(Bool, String)

@external(javascript, "../../lui_ffi.mjs", "escape_json_for_script")
pub fn escape_json_for_script(json: String) -> String

@external(javascript, "../../lui_ffi.mjs", "escape_id_segment")
pub fn escape_id_segment(segment: String) -> String

@external(javascript, "../../lui_ffi.mjs", "escape_path_segment")
pub fn escape_path_segment(segment: String) -> String

@external(javascript, "../../lui_ffi.mjs", "is_svg_tag")
pub fn is_svg_tag(tag: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "merge_token_lists_fast")
pub fn merge_token_lists_fast(existing: String, added: String) -> String

@external(javascript, "../../lui_ffi.mjs", "single_event_names")
pub fn single_event_names(name: String) -> List(String)

@external(javascript, "../../lui_ffi.mjs", "make_static_bound_dispatch")
pub fn make_static_bound_dispatch(erased_msg: Erased) -> fn(a) -> Option(Erased)

@external(javascript, "../../lui_ffi.mjs", "is_static_bound_dispatch")
pub fn is_static_bound_dispatch(f: fn(a) -> Option(Erased)) -> Bool

@external(javascript, "../../lui_ffi.mjs", "get_static_bound_msg")
pub fn get_static_bound_msg(f: fn(a) -> Option(Erased)) -> Erased

@external(javascript, "../../lui_ffi.mjs", "str_cmp_int")
pub fn str_cmp_int(a: String, b: String) -> Int

@external(javascript, "../../lui_ffi.mjs", "sort_list")
pub fn sort_list(items: List(a), cmp: fn(a, a) -> Int) -> List(a)

@external(javascript, "../../lui_ffi.mjs", "register_head_engine")
pub fn register_head_engine(fold_fn: fn(a) -> b, sig_fn: fn(b) -> String) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_head_fold")
pub fn call_head_fold(root_node: a, fallback: b) -> b

@external(javascript, "../../lui_ffi.mjs", "call_head_sig")
pub fn call_head_sig(resolved: a) -> String

@external(javascript, "../../lui_ffi.mjs", "register_mount_engine")
pub fn register_mount_engine(
  attach_fn: Erased,
  patch_fn: Erased,
  stop_all_fn: Erased,
  restart_all_fn: Erased,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_mount_attach")
pub fn call_mount_attach(
  env: a,
  dom: host_node,
  mounts: List(Erased),
) -> Option(Vec(b))

@external(javascript, "../../lui_ffi.mjs", "call_mount_patch")
pub fn call_mount_patch(
  env: a,
  dom: host_node,
  old_mounts: Option(Vec(b)),
  new_mounts: List(Erased),
) -> Option(Vec(b))

@external(javascript, "../../lui_ffi.mjs", "call_mount_stop_all")
pub fn call_mount_stop_all(vec: Vec(a)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_mount_restart_all")
pub fn call_mount_restart_all(env: a, vec: Vec(b)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_cmd_engine")
pub fn register_cmd_engine(
  enqueue_fn: Erased,
  cancel_all_fn: Erased,
  is_running_fn: Erased,
  collect_fn: Erased,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_cmd_enqueue")
pub fn call_cmd_enqueue(env: a, inst: b, cmd: c) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_cmd_cancel_all")
pub fn call_cmd_cancel_all(env: a, inst: b) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_cmd_is_running")
pub fn call_cmd_is_running(inst: a, name: String, group: Option(String)) -> Bool

@external(javascript, "../../lui_ffi.mjs", "call_cmd_collect_pending")
pub fn call_cmd_collect_pending(
  insts: Vec(a),
  out: Vec(b),
  make_info: fn(String, String, Option(String), String) -> b,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_sub_engine")
pub fn register_sub_engine(reconcile_fn: Erased, stop_all_fn: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_sub_reconcile")
pub fn call_sub_reconcile(env: a, inst: b, sub_tree: c) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_sub_stop_all")
pub fn call_sub_stop_all(env: a, inst: b) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_observer_engine")
pub fn register_observer_engine(
  reconcile_fn: Erased,
  stop_all_fn: Erased,
  park_fn: Erased,
  unpark_fn: Erased,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_observer_reconcile")
pub fn call_observer_reconcile(env: a, inst: b, observers: c) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_observer_stop_all")
pub fn call_observer_stop_all(inst: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_observer_park")
pub fn call_observer_park(inst: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_observer_unpark")
pub fn call_observer_unpark(env: a, inst: b, observers: c) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_share_engine")
pub fn register_share_engine(
  init_fn: Erased,
  bind_fn: Erased,
  unbind_fn: Erased,
  read_fn: Erased,
  sync_fn: Erased,
  send_fn: Erased,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_share_init")
pub fn call_share_init(
  inst: a,
  shares: List(Erased),
  unpack: fn(Erased) -> b,
  model: Erased,
  props: Erased,
) -> Result(Nil, String)

@external(javascript, "../../lui_ffi.mjs", "call_share_bind")
pub fn call_share_bind(
  inst: a,
  reads: List(Erased),
  unpack: fn(Erased) -> b,
) -> Result(Nil, String)

@external(javascript, "../../lui_ffi.mjs", "call_share_unbind")
pub fn call_share_unbind(inst: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_share_read")
pub fn call_share_read(inst: a, key_id: String) -> Option(Erased)

@external(javascript, "../../lui_ffi.mjs", "call_share_sync")
pub fn call_share_sync(env: a, inst: b) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_share_send")
pub fn call_share_send(env: a, inst: b, key_id: String, msg: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_ka_engine")
pub fn register_ka_engine(
  restore_fn: Erased,
  park_fn: Erased,
  sweep_fn: Erased,
  evict_fn: Erased,
) -> Nil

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

@external(javascript, "../../lui_ffi.mjs", "call_ka_park")
pub fn call_ka_park(
  env: a,
  owner: b,
  key: String,
  policy: Erased,
  inner: mnode,
  disposing: Bool,
) -> Bool

@external(javascript, "../../lui_ffi.mjs", "call_ka_sweep")
pub fn call_ka_sweep(env: a, owner: b) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_ka_evict")
pub fn call_ka_evict(env: a, batch: Vec(b)) -> Nil

// --- Tree-Shakeable Child, Headless, Head Tree & Slot Outlet Engine Registries ---

@external(javascript, "../../lui_ffi.mjs", "cached_ops")
pub fn cached_ops(id: Int, init: fn() -> a) -> a

@external(javascript, "../../lui_ffi.mjs", "register_child_normal_engine")
pub fn register_child_normal_engine(mount_fn: Erased, patch_fn: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_child_feature_engine")
pub fn register_child_feature_engine(mount_fn: Erased, patch_fn: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "register_child_lazy_engine")
pub fn register_child_lazy_engine(
  mount_fn: Erased,
  patch_fn: Erased,
  status_fn: Erased,
  subscribe_fn: Erased,
) -> Nil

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

@external(javascript, "../../lui_ffi.mjs", "call_lazy_status")
pub fn call_lazy_status(lazy_comp: Erased) -> a

@external(javascript, "../../lui_ffi.mjs", "call_lazy_subscribe")
pub fn call_lazy_subscribe(lazy_comp: Erased, cb: fn() -> Nil) -> fn() -> Nil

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

@external(javascript, "../../lui_ffi.mjs", "call_headless_rerender")
pub fn call_headless_rerender(ops: ops, tree: tree, inst: inst) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_headless_logic_data")
pub fn call_headless_logic_data(comp: Erased) -> a

@external(javascript, "../../lui_ffi.mjs", "call_headless_def_id")
pub fn call_headless_def_id(comp: Erased) -> Int

@external(javascript, "../../lui_ffi.mjs", "call_headless_parts_fn")
pub fn call_headless_parts_fn(
  comp: Erased,
) -> fn(Erased, Erased, Erased) -> Erased

@external(javascript, "../../lui_ffi.mjs", "call_headless_make_part_ctx")
pub fn call_headless_make_part_ctx(ctx: ContextInstance) -> Erased

@external(javascript, "../../lui_ffi.mjs", "register_head_tree_engine")
pub fn register_head_tree_engine(sync_fn: Erased, compute_fn: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_head_tree_sync")
pub fn call_head_tree_sync(env: env) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_head_tree_compute")
pub fn call_head_tree_compute(env: env, fallback: a) -> a

@external(javascript, "../../lui_ffi.mjs", "register_slot_engine")
pub fn register_slot_engine(
  mount_fn: Erased,
  finish_fn: Erased,
  refresh_fn: Erased,
  refresh_all_fn: Erased,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_slot_mount")
pub fn call_slot_mount(
  ops: ops,
  tree: tree,
  scope: scope,
  name: String,
  parent_dom: h,
  anchor: Option(h),
) -> mnode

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

@external(javascript, "../../lui_ffi.mjs", "call_slot_refresh")
pub fn call_slot_refresh(
  ops: ops,
  tree: tree,
  owner: inst,
  outlet: outlet,
  new_vnode: vnode,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "call_slot_refresh_all")
pub fn call_slot_refresh_all(ops: ops, tree: tree, inst: inst) -> Nil

@external(javascript, "../../lui_ffi.mjs", "try_encode_uri_component")
pub fn try_encode_uri_component(s: String) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "encode_uri_component_lossy")
pub fn encode_uri_component_lossy(s: String) -> String

@external(javascript, "../../lui_ffi.mjs", "decode_uri_component")
pub fn decode_uri_component(s: String) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "is_blocked_url")
pub fn is_blocked_url(value: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "ascii_lower")
pub fn ascii_lower(value: String) -> String

@external(javascript, "../../lui_ffi.mjs", "is_negative_zero")
pub fn is_negative_zero(x: Float) -> Bool

// --- Dynamic Import & Promise Interop ---

@external(javascript, "../../lui_ffi.mjs", "dynamic_import")
pub fn dynamic_import(
  path: String,
  on_ok: fn(Erased) -> Nil,
  on_err: fn(String) -> Nil,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "await_promise")
pub fn await_promise(
  promise: Erased,
  on_ok: fn(a) -> Nil,
  on_err: fn(String) -> Nil,
) -> Nil
