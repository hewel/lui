//// Single authoritative storage module for mutable component `Instance(h)`.
////
//// Owns all lifecycle bitmask constants, atomic presence invariants (`fail`,
//// `last_parts`), lazy `LuiExtra` optional slots, and lazy collection accessors
//// while preserving zero-allocation reads/clears on absent slots and acyclic imports.

@target(javascript)
import gleam/option.{type Option}
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type MutSet, type Vec}

@target(javascript)
/// Lean mutable JS-backed component instance (single heap object, lazy `LuiExtra`).
pub type Instance(h) =
  ffi.Instance(h)

// --- Raw FFI Bindings (Sole @external inst_* Layer in the Codebase) ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_new")
pub fn new(
  id: Int,
  name: String,
  key: String,
  explicit_path: Option(String),
  path_prefix: Option(String),
  depth: Int,
  is_headless: Bool,
  has_head: Bool,
  restore: Bool,
  parent: Option(Instance(h)),
  declarer: Option(Instance(h)),
  comp_def: Erased,
  props: Erased,
  on_emit: Option(fn(Erased) -> Option(Erased)),
  slots: List(#(String, vnode)),
  fallback: Option(fn(String) -> vnode),
  on_failure: Option(fn(String) -> Option(Erased)),
  headless_render: Option(fn(Erased) -> vnode),
  parent_dom: h,
  initial_anchor: Option(h),
  state_codec: Option(codec),
  mounted_empty: mnode,
) -> Instance(h)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_id")
pub fn id(inst: Instance(h)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_name")
pub fn name(inst: Instance(h)) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_key")
pub fn key(inst: Instance(h)) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_depth")
pub fn depth(inst: Instance(h)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_parent")
pub fn parent(inst: Instance(h)) -> Option(Instance(h))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_declarer")
pub fn declarer(inst: Instance(h)) -> Option(Instance(h))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_path")
pub fn path(inst: Instance(h)) -> String

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_svg")
pub fn is_svg(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_svg")
pub fn set_svg(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_failed")
pub fn is_failed(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_failed")
pub fn fail(inst: Instance(h), reason: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_failure_reason")
pub fn failure_reason(inst: Instance(h)) -> Option(String)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_headless_render")
pub fn headless_render(inst: Instance(h)) -> Option(fn(Erased) -> vnode)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_update_headless_render")
pub fn update_headless_render(
  inst: Instance(h),
  render_fn: fn(Erased) -> vnode,
) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_has_last_parts")
pub fn has_last_parts(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_last_parts")
pub fn last_parts(inst: Instance(h)) -> Option(Erased)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_last_parts_unchecked")
pub fn last_parts_unchecked(inst: Instance(h)) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_last_parts")
pub fn set_last_parts(inst: Instance(h), parts: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_clear_last_parts")
pub fn clear_last_parts(inst: Instance(h)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_head_subtree_count")
pub fn head_subtree_count(inst: Instance(h)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_adjust_head_subtree")
pub fn adjust_head_subtree(inst: Instance(h), delta: Int) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_comp_def")
pub fn comp_def(inst: Instance(h)) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_comp_def")
pub fn set_comp_def(inst: Instance(h), value: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_def_id")
pub fn def_id(inst: Instance(h)) -> Int

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_def_id")
pub fn set_def_id(inst: Instance(h), value: Int) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_props")
pub fn props(inst: Instance(h)) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_props")
pub fn set_props(inst: Instance(h), value: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_model")
pub fn model(inst: Instance(h)) -> Erased

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_model_opt")
pub fn model_opt(inst: Instance(h)) -> Option(Erased)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_model")
pub fn set_model(inst: Instance(h), value: Erased) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_on_emit")
pub fn on_emit(inst: Instance(h)) -> Option(fn(Erased) -> Option(Erased))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_on_emit")
pub fn set_on_emit(
  inst: Instance(h),
  value: fn(Erased) -> Option(Erased),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_mounted")
pub fn mounted(inst: Instance(h)) -> mnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_mounted")
pub fn set_mounted(inst: Instance(h), value: mnode) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_parent_dom")
pub fn parent_dom(inst: Instance(h)) -> h

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_parent_dom")
pub fn set_parent_dom(inst: Instance(h), value: h) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_parent_children")
pub fn parent_children(inst: Instance(h)) -> Option(Vec(mnode))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_parent_vec")
pub fn set_parent_vec(inst: Instance(h), vec: Vec(mnode)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_bind_vec")
pub fn bind_vec(
  inst: Instance(h),
  vec_opt: Option(Vec(mnode)),
  up_opt: Option(fn() -> Option(h)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_update_callbacks")
pub fn update_callbacks(
  inst: Instance(h),
  on_emit: Option(fn(Erased) -> Option(Erased)),
  fallback: Option(fn(String) -> vnode),
  on_failure: Option(fn(String) -> Option(Erased)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_update_callbacks_with_emit")
pub fn update_callbacks_with_emit(
  inst: Instance(h),
  on_emit: fn(Erased) -> Option(Erased),
  fallback: Option(fn(String) -> vnode),
  on_failure: Option(fn(String) -> Option(Erased)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_update_callbacks_no_emit")
pub fn update_callbacks_no_emit(
  inst: Instance(h),
  fallback: Option(fn(String) -> vnode),
  on_failure: Option(fn(String) -> Option(Erased)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_slots_list")
pub fn set_slots_list(inst: Instance(h), slots: List(#(String, vnode))) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_get_slot")
pub fn get_slot(inst: Instance(h), name: String, empty_node: vnode) -> vnode

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_extra_opt")
fn raw_extra_opt(inst: Instance(h), field: String) -> Option(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_extra_opt")
fn raw_set_extra_opt(inst: Instance(h), field: String, value: Option(a)) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_has_coll")
fn raw_has_coll(inst: Instance(h), field: String) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_map_or_new")
fn raw_map_or_new(inst: Instance(h), field: String) -> MutMap(String, a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_map_get")
fn raw_map_get(inst: Instance(h), field: String, key: String) -> Option(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_map_delete")
fn raw_map_delete(inst: Instance(h), field: String, key: String) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_or_new")
fn raw_set_or_new(inst: Instance(h), field: String) -> MutSet(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_delete")
fn raw_set_delete(inst: Instance(h), field: String, value: a) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_vec_or_new")
fn raw_vec_or_new(inst: Instance(h), field: String) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_coll_values_vec")
fn raw_coll_values_vec(inst: Instance(h), field: String) -> Vec(a)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_clear_coll")
fn raw_clear_coll(inst: Instance(h), field: String) -> Nil

// --- Typed Lifecycle Predicates & Setters (Direct Single-Hop Bitflag Bindings) ---

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_headless")
pub fn is_headless(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_has_head")
pub fn has_head(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_restores_state")
pub fn restores_state(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_dirty")
pub fn is_dirty(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_rendering")
pub fn is_rendering(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_disposed")
pub fn is_disposed(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_parked")
pub fn is_parked(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_deferred")
pub fn is_deferred(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_lazy_subscribed")
pub fn is_lazy_subscribed(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_in_id_map")
pub fn is_in_id_map(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_parked_self")
pub fn is_parked_self(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_placeholder")
pub fn is_placeholder(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_disposed_or_parked")
pub fn is_disposed_or_parked(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_is_disposed_or_failed")
pub fn is_disposed_or_failed(inst: Instance(h)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_dirty")
pub fn set_dirty(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_rendering")
pub fn set_rendering(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_disposed")
pub fn set_disposed(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_parked")
pub fn set_parked(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_deferred")
pub fn set_deferred(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_lazy_subscribed")
pub fn set_lazy_subscribed(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_in_id_map")
pub fn set_in_id_map(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_parked_self")
pub fn set_parked_self(inst: Instance(h), value: Bool) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "inst_set_placeholder")
pub fn set_placeholder(inst: Instance(h), value: Bool) -> Nil

// --- Named Lazy LuiExtra Optional Slot Accessors ---

@target(javascript)
pub fn fallback(inst: Instance(h)) -> Option(fn(String) -> vnode) {
  raw_extra_opt(inst, "fallback")
}

@target(javascript)
pub fn on_failure(inst: Instance(h)) -> Option(fn(String) -> Option(Erased)) {
  raw_extra_opt(inst, "onFailure")
}

@target(javascript)
pub fn lazy_unsub(inst: Instance(h)) -> Option(fn() -> Nil) {
  raw_extra_opt(inst, "lazyUnsub")
}

@target(javascript)
pub fn set_lazy_unsub(inst: Instance(h), value: Option(fn() -> Nil)) -> Nil {
  raw_set_extra_opt(inst, "lazyUnsub", value)
}

@target(javascript)
pub fn mount_cursor(inst: Instance(h)) -> Option(cursor) {
  raw_extra_opt(inst, "mountCursor")
}

@target(javascript)
pub fn set_mount_cursor(inst: Instance(h), value: Option(cursor)) -> Nil {
  raw_set_extra_opt(inst, "mountCursor", value)
}

@target(javascript)
pub fn parent_anchor(inst: Instance(h)) -> Option(h) {
  raw_extra_opt(inst, "parentAnchor")
}

@target(javascript)
pub fn parent_anchor_up(inst: Instance(h)) -> Option(fn() -> Option(h)) {
  raw_extra_opt(inst, "parentAnchorUp")
}

@target(javascript)
pub fn state_codec(inst: Instance(h)) -> Option(codec) {
  raw_extra_opt(inst, "stateCodec")
}

@target(javascript)
pub fn kept_backlink(inst: Instance(h)) -> Option(entry) {
  raw_extra_opt(inst, "keptBacklink")
}

@target(javascript)
pub fn set_kept_backlink(inst: Instance(h), value: Option(entry)) -> Nil {
  raw_set_extra_opt(inst, "keptBacklink", value)
}

@target(javascript)
pub fn pending_observers(inst: Instance(h)) -> Option(obs) {
  raw_extra_opt(inst, "pendingObservers")
}

@target(javascript)
pub fn set_pending_observers(inst: Instance(h), value: Option(obs)) -> Nil {
  raw_set_extra_opt(inst, "pendingObservers", value)
}

// --- Named Lazy Collection Accessors (Zero Alloc on Absent Reads/Clears) ---

@target(javascript)
pub fn has_slot_outlets(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "slotOutlets")
}

@target(javascript)
pub fn slot_outlets_set(inst: Instance(h)) -> MutSet(outlet) {
  raw_set_or_new(inst, "slotOutlets")
}

@target(javascript)
pub fn delete_slot_outlet(inst: Instance(h), outlet: outlet) -> Nil {
  raw_set_delete(inst, "slotOutlets", outlet)
}

@target(javascript)
pub fn slot_outlets_vec(inst: Instance(h)) -> Vec(outlet) {
  raw_coll_values_vec(inst, "slotOutlets")
}

@target(javascript)
pub fn clear_slot_outlets(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "slotOutlets")
}

@target(javascript)
pub fn refs_map(inst: Instance(h)) -> MutMap(String, h) {
  raw_map_or_new(inst, "refs")
}

@target(javascript)
pub fn get_ref_dom(inst: Instance(h), name: String) -> Option(h) {
  raw_map_get(inst, "refs", name)
}

@target(javascript)
pub fn delete_ref_dom(inst: Instance(h), name: String) -> Nil {
  raw_map_delete(inst, "refs", name)
}

@target(javascript)
pub fn clear_refs(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "refs")
}

@target(javascript)
pub fn has_children(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "children")
}

@target(javascript)
pub fn children_set(inst: Instance(h)) -> MutSet(Instance(h)) {
  raw_set_or_new(inst, "children")
}

@target(javascript)
pub fn delete_child(inst: Instance(h), child: Instance(h)) -> Nil {
  raw_set_delete(inst, "children", child)
}

@target(javascript)
pub fn children_vec(inst: Instance(h)) -> Vec(Instance(h)) {
  raw_coll_values_vec(inst, "children")
}

@target(javascript)
pub fn clear_children(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "children")
}

@target(javascript)
pub fn has_kept_children(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "keptChildren")
}

@target(javascript)
pub fn kept_children_map(inst: Instance(h)) -> MutMap(String, entry) {
  raw_map_or_new(inst, "keptChildren")
}

@target(javascript)
pub fn get_kept_child(inst: Instance(h), key: String) -> Option(entry) {
  raw_map_get(inst, "keptChildren", key)
}

@target(javascript)
pub fn delete_kept_child(inst: Instance(h), key: String) -> Nil {
  raw_map_delete(inst, "keptChildren", key)
}

@target(javascript)
pub fn kept_children_vec(inst: Instance(h)) -> Vec(entry) {
  raw_coll_values_vec(inst, "keptChildren")
}

@target(javascript)
pub fn clear_kept_children(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "keptChildren")
}

@target(javascript)
pub fn has_active_subs(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "activeSubs")
}

@target(javascript)
pub fn active_subs_map(inst: Instance(h)) -> MutMap(String, entry) {
  raw_map_or_new(inst, "activeSubs")
}

@target(javascript)
pub fn get_active_sub(inst: Instance(h), key: String) -> Option(entry) {
  raw_map_get(inst, "activeSubs", key)
}

@target(javascript)
pub fn delete_active_sub(inst: Instance(h), key: String) -> Nil {
  raw_map_delete(inst, "activeSubs", key)
}

@target(javascript)
pub fn active_subs_vec(inst: Instance(h)) -> Vec(entry) {
  raw_coll_values_vec(inst, "activeSubs")
}

@target(javascript)
pub fn clear_active_subs(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "activeSubs")
}

@target(javascript)
pub fn has_active_observers(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "activeObservers")
}

@target(javascript)
pub fn active_observers_map(inst: Instance(h)) -> MutMap(String, entry) {
  raw_map_or_new(inst, "activeObservers")
}

@target(javascript)
pub fn get_active_observer(inst: Instance(h), key: String) -> Option(entry) {
  raw_map_get(inst, "activeObservers", key)
}

@target(javascript)
pub fn delete_active_observer(inst: Instance(h), key: String) -> Nil {
  raw_map_delete(inst, "activeObservers", key)
}

@target(javascript)
pub fn active_observers_vec(inst: Instance(h)) -> Vec(entry) {
  raw_coll_values_vec(inst, "activeObservers")
}

@target(javascript)
pub fn clear_active_observers(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "activeObservers")
}

@target(javascript)
pub fn has_running_cmds(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "runningCmds")
}

@target(javascript)
pub fn running_cmds_map(inst: Instance(h)) -> MutMap(String, slot) {
  raw_map_or_new(inst, "runningCmds")
}

@target(javascript)
pub fn get_running_cmd(inst: Instance(h), key: String) -> Option(slot) {
  raw_map_get(inst, "runningCmds", key)
}

@target(javascript)
pub fn running_cmds_vec(inst: Instance(h)) -> Vec(slot) {
  raw_coll_values_vec(inst, "runningCmds")
}

@target(javascript)
pub fn clear_running_cmds(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "runningCmds")
}

@target(javascript)
pub fn has_read_bindings(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "readBindings")
}

@target(javascript)
pub fn read_bindings_vec_or_new(inst: Instance(h)) -> Vec(binding) {
  raw_vec_or_new(inst, "readBindings")
}

@target(javascript)
pub fn read_bindings_vec(inst: Instance(h)) -> Vec(binding) {
  raw_coll_values_vec(inst, "readBindings")
}

@target(javascript)
pub fn clear_read_bindings(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "readBindings")
}

@target(javascript)
pub fn has_shared_channels(inst: Instance(h)) -> Bool {
  raw_has_coll(inst, "sharedChannels")
}

@target(javascript)
pub fn shared_channels_map(inst: Instance(h)) -> MutMap(String, channel) {
  raw_map_or_new(inst, "sharedChannels")
}

@target(javascript)
pub fn get_shared_channel(inst: Instance(h), key: String) -> Option(channel) {
  raw_map_get(inst, "sharedChannels", key)
}

@target(javascript)
pub fn shared_channels_vec(inst: Instance(h)) -> Vec(channel) {
  raw_coll_values_vec(inst, "sharedChannels")
}

@target(javascript)
pub fn clear_shared_channels(inst: Instance(h)) -> Nil {
  raw_clear_coll(inst, "sharedChannels")
}

@internal
pub type JsOnlyTarget
