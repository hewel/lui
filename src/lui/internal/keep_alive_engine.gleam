import gleam/option.{type Option, None, Some}
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
import lui/internal/mount_engine.{type ActiveMount}

const f_has_head = 2

const f_disposed = 32

const f_parked = 64

const f_deferred = 128

const f_parked_self = 1024

@external(javascript, "../../lui_ffi.mjs", "inst_parent")
fn inst_parent(inst: inst) -> Option(inst)

@external(javascript, "../../lui_ffi.mjs", "inst_path")
fn inst_path(inst: inst) -> String

@external(javascript, "../../lui_ffi.mjs", "inst_model")
fn inst_model(inst: inst) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_props")
fn inst_props(inst: inst) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_flag")
fn inst_flag(inst: inst, mask: Int) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_flag")
fn inst_set_flag(inst: inst, mask: Int, v: Bool) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_adjust_head_subtree")
fn inst_adjust_head_subtree(inst: inst, delta: Int) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_set_parent_dom")
fn inst_set_parent_dom(inst: inst, v: host_node) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_bind_vec")
fn inst_bind_vec(inst: inst, vec_opt: Option(a), up_opt: Option(b)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_extra_opt")
fn inst_extra_opt(inst: inst, field: String) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_extra_has")
fn inst_extra_has(inst: inst, field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_extra_opt")
fn inst_set_extra_opt(inst: inst, field: String, v: Option(a)) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_has_coll")
fn inst_has_coll(inst: inst, field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_map_or_new")
fn inst_map_or_new(inst: inst, field: String) -> MutMap(String, a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_get")
fn inst_map_get(inst: inst, field: String, key: String) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_delete")
fn inst_map_delete(inst: inst, field: String, key: String) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_coll_values_vec")
fn inst_coll_values_vec(inst: inst, field: String) -> Vec(a)

pub type KeptEntry(inst, host_node, mnode) {
  KeptEntry(
    key: String,
    policy: Erased,
    mounted: mnode,
    park_dom: host_node,
    owner: inst,
  )
}

pub type KaNodeKind(inst, host_node, mnode) {
  KaLeaf
  KaElement(
    active_mounts: Option(Vec(ActiveMount(host_node))),
    children: Vec(mnode),
    live: Int,
  )
  KaFragment(children: Vec(mnode))
  KaInst(inst: inst, mounted: mnode)
  KaInner(inner: mnode)
  KaOutlet(
    inner: mnode,
    set_parent_dom: fn(host_node) -> Nil,
    clear_parent_vec: fn() -> Nil,
  )
}

pub type KaEnv(inst, host_node, mnode) {
  KaEnv(
    runs_mounts: Bool,
    log_enabled: Bool,
    has_head_count: Ref(Int),
    head_dirty: Ref(Bool),
    classify: fn(mnode) -> KaNodeKind(inst, host_node, mnode),
    create_container: fn() -> host_node,
    move_mounted: fn(mnode, host_node, Option(host_node)) -> Nil,
    release_node: fn(mnode, Bool) -> Bool,
    restart_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
    log_kept: fn(String, String) -> Nil,
  )
}

/// Register the KeepAlive engine (called lazily by `view.keep_alive` and `component.keep_alive_when`).
pub fn register(
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
) -> Nil {
  ffi.register_ka_engine(
    ffi.unsafe_coerce(
      fn(env, owner, key, parent_dom, anchor, patch_fn, mount_fresh) {
        restore_or_mount_impl(
          env,
          owner,
          key,
          parent_dom,
          anchor,
          patch_fn,
          mount_fresh,
        )
      },
    ),
    ffi.unsafe_coerce(fn(env, owner, key, policy, inner, disposing) {
      park_or_dispose_impl(
        env,
        policy_pred,
        owner,
        key,
        policy,
        inner,
        disposing,
      )
    }),
    ffi.unsafe_coerce(fn(env, owner) {
      sweep_owner_impl(env, policy_pred, owner)
    }),
    ffi.unsafe_coerce(fn(env, batch) {
      evict_parked_impl(env, policy_pred, batch)
    }),
  )
}

fn restore_or_mount_impl(
  env: KaEnv(inst, host_node, mnode),
  owner: inst,
  key: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  patch_fn: fn(mnode) -> mnode,
  mount_fresh: fn() -> mnode,
) -> mnode {
  let kept_opt: Option(KeptEntry(inst, host_node, mnode)) =
    inst_map_get(owner, "keptChildren", key)
  case kept_opt {
    Some(kept) -> {
      inst_map_delete(owner, "keptChildren", key)
      set_kept_backlink(env, kept.mounted, None)
      unpark_mounted_roots(env, kept.mounted)
      env.move_mounted(kept.mounted, parent_dom, anchor)
      rebind_parent_dom(env, kept.mounted, parent_dom, False)
      case env.runs_mounts && !inst_flag(owner, f_parked) {
        True -> reattach_mounts(env, kept.mounted)
        False -> Nil
      }
      patch_fn(kept.mounted)
    }
    None -> mount_fresh()
  }
}

fn park_or_dispose_impl(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  owner: inst,
  key: String,
  policy: Erased,
  inner: mnode,
  disposing: Bool,
) -> Bool {
  let should_park = case disposing || inst_flag(owner, f_disposed) {
    True -> False
    False -> should_keep_mounted(env, policy_pred, policy, key, inner)
  }
  case should_park {
    True -> {
      let park_dom = env.create_container()
      case !inst_flag(owner, f_parked) {
        True -> detach_mounts(env, inner)
        False -> Nil
      }
      env.move_mounted(inner, park_dom, None)
      rebind_parent_dom(env, inner, park_dom, True)
      park_mounted_roots(env, inner)
      let entry =
        KeptEntry(
          key: key,
          policy: policy,
          mounted: inner,
          park_dom: park_dom,
          owner: owner,
        )
      let prev_opt: Option(KeptEntry(inst, host_node, mnode)) =
        inst_map_get(owner, "keptChildren", key)
      let _ = case prev_opt {
        Some(prev) -> {
          let _ = env.release_node(prev.mounted, True)
          Nil
        }
        None -> Nil
      }
      ffi.map_set(inst_map_or_new(owner, "keptChildren"), key, entry)
      set_kept_backlink(env, inner, Some(entry))
      case env.log_enabled {
        True -> env.log_kept(inst_path(owner), key)
        False -> Nil
      }
      True
    }
    False -> {
      let _ = env.release_node(inner, True)
      False
    }
  }
}

fn sweep_owner_impl(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  owner: inst,
) -> Nil {
  let entries = inst_coll_values_vec(owner, "keptChildren")
  sweep_entries_loop(
    env,
    policy_pred,
    owner,
    entries,
    0,
    ffi.vec_length(entries),
  )
}

fn sweep_entries_loop(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  owner: inst,
  entries: Vec(KeptEntry(inst, host_node, mnode)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(entries, idx)
      case policy_pred(entry.policy) {
        None -> Nil
        Some(_) ->
          case
            should_keep_mounted(
              env,
              policy_pred,
              entry.policy,
              entry.key,
              entry.mounted,
            )
          {
            True -> Nil
            False -> {
              inst_map_delete(owner, "keptChildren", entry.key)
              set_kept_backlink(env, entry.mounted, None)
              let _ = env.release_node(entry.mounted, True)
              Nil
            }
          }
      }
      sweep_entries_loop(env, policy_pred, owner, entries, idx + 1, len)
    }
  }
}

fn evict_parked_impl(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  batch: Vec(inst),
) -> Nil {
  evict_parked_loop(env, policy_pred, batch, 0, ffi.vec_length(batch))
}

fn evict_parked_loop(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  batch: Vec(inst),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(batch, idx)
      case inst_flag(inst, f_parked_self) && !inst_flag(inst, f_disposed) {
        False -> Nil
        True -> {
          let entry_opt: Option(KeptEntry(inst, host_node, mnode)) =
            inst_extra_opt(inst, "keptBacklink")
          case entry_opt {
            None -> Nil
            Some(entry) ->
              case
                should_keep_mounted(
                  env,
                  policy_pred,
                  entry.policy,
                  entry.key,
                  entry.mounted,
                )
              {
                True -> Nil
                False -> {
                  inst_map_delete(entry.owner, "keptChildren", entry.key)
                  inst_set_extra_opt(inst, "keptBacklink", None)
                  let _ = env.release_node(entry.mounted, True)
                  Nil
                }
              }
          }
        }
      }
      evict_parked_loop(env, policy_pred, batch, idx + 1, len)
    }
  }
}

fn should_keep_mounted(
  env: KaEnv(inst, host_node, mnode),
  policy_pred: fn(Erased) -> Option(fn(String, Erased, Erased) -> Bool),
  policy: Erased,
  key: String,
  node: mnode,
) -> Bool {
  case policy_pred(policy) {
    None -> True
    Some(pred) ->
      case find_primary_instance(env, node) {
        None ->
          case
            ffi.try_call3(
              pred,
              key,
              ffi.unsafe_coerce(Nil),
              ffi.unsafe_coerce(Nil),
            )
          {
            Ok(keep) -> keep
            Error(_) -> False
          }
        Some(inst) ->
          case inst_flag(inst, f_disposed) || inst_extra_has(inst, "failed") {
            True -> False
            False ->
              case
                ffi.try_call3(pred, key, inst_model(inst), inst_props(inst))
              {
                Ok(keep) -> keep
                Error(_) -> False
              }
          }
      }
  }
}

fn find_primary_instance(
  env: KaEnv(inst, host_node, mnode),
  node: mnode,
) -> Option(inst) {
  case env.classify(node) {
    KaInst(inst, _) -> Some(inst)
    KaElement(_, children, _) ->
      find_primary_in_vec(env, children, 0, ffi.vec_length(children))
    KaFragment(children) ->
      find_primary_in_vec(env, children, 0, ffi.vec_length(children))
    KaInner(inner) -> find_primary_instance(env, inner)
    KaOutlet(inner, _, _) -> find_primary_instance(env, inner)
    KaLeaf -> None
  }
}

fn find_primary_in_vec(
  env: KaEnv(inst, host_node, mnode),
  vec: Vec(mnode),
  idx: Int,
  len: Int,
) -> Option(inst) {
  case idx >= len {
    True -> None
    False ->
      case find_primary_instance(env, ffi.vec_get(vec, idx)) {
        Some(inst) -> Some(inst)
        None -> find_primary_in_vec(env, vec, idx + 1, len)
      }
  }
}

fn set_kept_backlink(
  env: KaEnv(inst, host_node, mnode),
  node: mnode,
  entry: Option(KeptEntry(inst, host_node, mnode)),
) -> Nil {
  case find_primary_instance(env, node) {
    Some(inst) -> inst_set_extra_opt(inst, "keptBacklink", entry)
    None -> Nil
  }
}

fn parent_is_parked(inst: inst) -> Bool {
  case inst_parent(inst) {
    Some(parent) -> inst_flag(parent, f_parked)
    None -> False
  }
}

fn update_effective_parked(
  env: KaEnv(inst, host_node, mnode),
  inst: inst,
  ancestor_parked: Bool,
) -> Nil {
  let next_parked = inst_flag(inst, f_parked_self) || ancestor_parked
  let prev_parked = inst_flag(inst, f_parked)
  case prev_parked == next_parked {
    True -> Nil
    False -> {
      inst_set_flag(inst, f_parked, next_parked)
      case
        inst_flag(inst, f_has_head)
        && !inst_flag(inst, f_deferred)
        && !inst_flag(inst, f_disposed)
      {
        True -> {
          let delta = case next_parked {
            True -> -1
            False -> 1
          }
          ffi.set_ref(
            env.has_head_count,
            ffi.get_ref(env.has_head_count) + delta,
          )
          ffi.set_ref(env.head_dirty, True)
          inst_adjust_head_subtree(inst, delta)
        }
        False -> Nil
      }
      case inst_has_coll(inst, "children") {
        True -> {
          let children_vec = inst_coll_values_vec(inst, "children")
          update_children_parked(
            env,
            children_vec,
            0,
            ffi.vec_length(children_vec),
            next_parked,
          )
        }
        False -> Nil
      }
    }
  }
}

fn update_children_parked(
  env: KaEnv(inst, host_node, mnode),
  vec: Vec(inst),
  idx: Int,
  len: Int,
  ancestor_parked: Bool,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      update_effective_parked(env, ffi.vec_get(vec, idx), ancestor_parked)
      update_children_parked(env, vec, idx + 1, len, ancestor_parked)
    }
  }
}

fn walk_ka(
  env: KaEnv(inst, host_node, mnode),
  node: mnode,
  on_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
  on_inst: fn(inst) -> Nil,
  descend_inst: Bool,
) -> Nil {
  case env.classify(node) {
    KaLeaf -> Nil
    KaElement(active_mounts, children, live) ->
      case live == 0 {
        True -> Nil
        False -> {
          case active_mounts {
            Some(vec) -> on_mounts(vec)
            None -> Nil
          }
          walk_ka_vec(
            env,
            children,
            0,
            ffi.vec_length(children),
            on_mounts,
            on_inst,
            descend_inst,
          )
        }
      }
    KaFragment(children) ->
      walk_ka_vec(
        env,
        children,
        0,
        ffi.vec_length(children),
        on_mounts,
        on_inst,
        descend_inst,
      )
    KaInst(inst, mounted) -> {
      on_inst(inst)
      case descend_inst && !inst_flag(inst, f_parked) {
        True -> walk_ka(env, mounted, on_mounts, on_inst, descend_inst)
        False -> Nil
      }
    }
    KaInner(inner) | KaOutlet(inner, _, _) ->
      walk_ka(env, inner, on_mounts, on_inst, descend_inst)
  }
}

fn walk_ka_vec(
  env: KaEnv(inst, host_node, mnode),
  vec: Vec(mnode),
  idx: Int,
  len: Int,
  on_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
  on_inst: fn(inst) -> Nil,
  descend_inst: Bool,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      walk_ka(env, ffi.vec_get(vec, idx), on_mounts, on_inst, descend_inst)
      walk_ka_vec(env, vec, idx + 1, len, on_mounts, on_inst, descend_inst)
    }
  }
}

fn detach_mounts(env: KaEnv(inst, host_node, mnode), node: mnode) -> Nil {
  walk_ka(env, node, ffi.call_mount_stop_all, fn(_) { Nil }, True)
}

fn reattach_mounts(env: KaEnv(inst, host_node, mnode), node: mnode) -> Nil {
  walk_ka(env, node, env.restart_mounts, fn(_) { Nil }, True)
}

fn park_mounted_roots(env: KaEnv(inst, host_node, mnode), node: mnode) -> Nil {
  walk_ka(
    env,
    node,
    fn(_) { Nil },
    fn(inst) {
      inst_set_flag(inst, f_parked_self, True)
      update_effective_parked(env, inst, parent_is_parked(inst))
    },
    False,
  )
}

fn unpark_mounted_roots(
  env: KaEnv(inst, host_node, mnode),
  node: mnode,
) -> Nil {
  walk_ka(
    env,
    node,
    fn(_) { Nil },
    fn(inst) {
      inst_set_flag(inst, f_parked_self, False)
      update_effective_parked(env, inst, parent_is_parked(inst))
    },
    False,
  )
}

fn rebind_parent_dom(
  env: KaEnv(inst, host_node, mnode),
  node: mnode,
  new_dom: host_node,
  clear_parent_vec: Bool,
) -> Nil {
  case env.classify(node) {
    KaLeaf | KaElement(_, _, _) -> Nil
    KaInst(inst, mounted) -> {
      inst_set_parent_dom(inst, new_dom)
      case clear_parent_vec {
        True -> inst_bind_vec(inst, None, None)
        False -> Nil
      }
      rebind_parent_dom(env, mounted, new_dom, False)
    }
    KaOutlet(inner, set_pdom, clear_pvec) -> {
      set_pdom(new_dom)
      case clear_parent_vec {
        True -> clear_pvec()
        False -> Nil
      }
      rebind_parent_dom(env, inner, new_dom, False)
    }
    KaInner(inner) -> rebind_parent_dom(env, inner, new_dom, clear_parent_vec)
    KaFragment(children) ->
      rebind_frag_dom(
        env,
        children,
        0,
        ffi.vec_length(children),
        new_dom,
        clear_parent_vec,
      )
  }
}

fn rebind_frag_dom(
  env: KaEnv(inst, host_node, mnode),
  vec: Vec(mnode),
  idx: Int,
  len: Int,
  new_dom: host_node,
  clear_parent_vec: Bool,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      rebind_parent_dom(env, ffi.vec_get(vec, idx), new_dom, clear_parent_vec)
      rebind_frag_dom(env, vec, idx + 1, len, new_dom, clear_parent_vec)
    }
  }
}
