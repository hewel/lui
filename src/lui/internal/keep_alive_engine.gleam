@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{type Erased, type Ref, type Vec}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/internal/mount_engine.{type ActiveMount}

@target(javascript)
pub type KaPolicy {
  KaAlways
  KaWhenKey(predicate: fn(String) -> Bool)
  KaWhenChild(
    def_id: Int,
    component_name: String,
    child_key: String,
    predicate: fn(Erased, Erased) -> Bool,
  )
}

@target(javascript)
pub type KeptEntry(host_node, mnode) {
  KeptEntry(
    key: String,
    policy: Erased,
    mounted: mnode,
    park_dom: host_node,
    owner: Instance(host_node),
  )
}

@target(javascript)
pub type KaNodeKind(host_node, mnode) {
  KaLeaf
  KaElement(
    active_mounts: Option(Vec(ActiveMount(host_node))),
    children: Vec(mnode),
    live: Int,
  )
  KaFragment(children: Vec(mnode))
  KaInst(inst: Instance(host_node), mounted: mnode)
  KaInner(inner: mnode)
  KaOutlet(
    inner: mnode,
    set_parent_dom: fn(host_node) -> Nil,
    clear_parent_vec: fn() -> Nil,
  )
}

@target(javascript)
pub type KaEnv(host_node, mnode) {
  KaEnv(
    runs_mounts: Bool,
    log_enabled: Bool,
    has_head_count: Ref(Int),
    head_dirty: Ref(Bool),
    classify: fn(mnode) -> KaNodeKind(host_node, mnode),
    create_container: fn() -> host_node,
    move_mounted: fn(mnode, host_node, Option(host_node)) -> Nil,
    release_node: fn(mnode, Bool) -> Bool,
    restart_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
    on_unpark_instance: fn(Instance(host_node)) -> Nil,
    log_kept: fn(String, String) -> Nil,
  )
}

@target(javascript)
/// Register the KeepAlive engine (called lazily by `view.keep_alive*` and `component.keep_alive_child*`).
pub fn register(policy_decode: fn(Erased) -> KaPolicy) -> Nil {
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
        policy_decode,
        owner,
        key,
        policy,
        inner,
        disposing,
      )
    }),
    ffi.unsafe_coerce(fn(env, owner) {
      sweep_owner_impl(env, policy_decode, owner)
    }),
    ffi.unsafe_coerce(fn(env, batch) {
      evict_parked_impl(env, policy_decode, batch)
    }),
  )
}

@target(javascript)
fn restore_or_mount_impl(
  env: KaEnv(host_node, mnode),
  owner: Instance(host_node),
  key: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  patch_fn: fn(mnode) -> mnode,
  mount_fresh: fn() -> mnode,
) -> mnode {
  let kept_opt: Option(KeptEntry(host_node, mnode)) =
    instance.get_kept_child(owner, key)
  case kept_opt {
    Some(kept) -> {
      instance.delete_kept_child(owner, key)
      set_kept_backlink(env, kept.mounted, None)
      unpark_mounted_roots(env, kept.mounted)
      env.move_mounted(kept.mounted, parent_dom, anchor)
      rebind_parent_dom(env, kept.mounted, parent_dom, False)
      case env.runs_mounts && !instance.is_parked(owner) {
        True -> reattach_mounts(env, kept.mounted)
        False -> Nil
      }
      patch_fn(kept.mounted)
    }
    None -> mount_fresh()
  }
}

@target(javascript)
fn park_or_dispose_impl(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  owner: Instance(host_node),
  key: String,
  policy: Erased,
  inner: mnode,
  disposing: Bool,
) -> Bool {
  let should_park = case disposing || instance.is_disposed(owner) {
    True -> False
    False -> should_keep_mounted(env, policy_decode, policy, key, inner)
  }
  case should_park {
    True -> {
      let park_dom = env.create_container()
      case !instance.is_parked(owner) {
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
      let prev_opt: Option(KeptEntry(host_node, mnode)) =
        instance.get_kept_child(owner, key)
      let _ = case prev_opt {
        Some(prev) -> {
          let _ = env.release_node(prev.mounted, True)
          Nil
        }
        None -> Nil
      }
      ffi.map_set(instance.kept_children_map(owner), key, entry)
      set_kept_backlink(env, inner, Some(entry))
      case env.log_enabled {
        True -> env.log_kept(instance.path(owner), key)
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

@target(javascript)
fn sweep_owner_impl(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  owner: Instance(host_node),
) -> Nil {
  let entries = instance.kept_children_vec(owner)
  sweep_entries_loop(
    env,
    policy_decode,
    owner,
    entries,
    0,
    ffi.vec_length(entries),
  )
}

@target(javascript)
fn sweep_entries_loop(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  owner: Instance(host_node),
  entries: Vec(KeptEntry(host_node, mnode)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(entries, idx)
      case policy_decode(entry.policy) {
        KaAlways -> Nil
        KaWhenKey(_) | KaWhenChild(_, _, _, _) ->
          case
            should_keep_mounted(
              env,
              policy_decode,
              entry.policy,
              entry.key,
              entry.mounted,
            )
          {
            True -> Nil
            False -> {
              instance.delete_kept_child(owner, entry.key)
              set_kept_backlink(env, entry.mounted, None)
              let _ = env.release_node(entry.mounted, True)
              Nil
            }
          }
      }
      sweep_entries_loop(env, policy_decode, owner, entries, idx + 1, len)
    }
  }
}

@target(javascript)
fn evict_parked_impl(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  batch: Vec(Instance(host_node)),
) -> Nil {
  evict_parked_loop(env, policy_decode, batch, 0, ffi.vec_length(batch))
}

@target(javascript)
fn evict_parked_loop(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  batch: Vec(Instance(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(batch, idx)
      case instance.is_parked_self(inst) && !instance.is_disposed(inst) {
        False -> Nil
        True -> {
          let entry_opt: Option(KeptEntry(host_node, mnode)) =
            instance.kept_backlink(inst)
          case entry_opt {
            None -> Nil
            Some(entry) ->
              case
                should_keep_mounted(
                  env,
                  policy_decode,
                  entry.policy,
                  entry.key,
                  entry.mounted,
                )
              {
                True -> Nil
                False -> {
                  instance.delete_kept_child(entry.owner, entry.key)
                  instance.set_kept_backlink(inst, None)
                  let _ = env.release_node(entry.mounted, True)
                  Nil
                }
              }
          }
        }
      }
      evict_parked_loop(env, policy_decode, batch, idx + 1, len)
    }
  }
}

@target(javascript)
fn should_keep_mounted(
  env: KaEnv(host_node, mnode),
  policy_decode: fn(Erased) -> KaPolicy,
  policy: Erased,
  key: String,
  node: mnode,
) -> Bool {
  case policy_decode(policy) {
    KaAlways -> True
    KaWhenKey(pred) ->
      case ffi.try_call1(pred, key) {
        Ok(keep) -> keep
        Error(_) -> False
      }
    KaWhenChild(expected_def_id, expected_name, expected_key, pred) ->
      case env.classify(node) {
        KaInst(inst, _) ->
          case
            instance.is_disposed_or_failed(inst)
            || instance.is_placeholder(inst)
            || instance.is_deferred(inst)
            || instance.def_id(inst) != expected_def_id
            || instance.name(inst) != expected_name
            || instance.key(inst) != expected_key
          {
            True -> False
            False ->
              case instance.model_opt(inst) {
                None -> False
                Some(model) ->
                  case ffi.try_call2(pred, model, instance.props(inst)) {
                    Ok(keep) -> keep
                    Error(_) -> False
                  }
              }
          }
        _ -> False
      }
  }
}

@target(javascript)
fn find_primary_instance(
  env: KaEnv(host_node, mnode),
  node: mnode,
) -> Option(Instance(host_node)) {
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

@target(javascript)
fn find_primary_in_vec(
  env: KaEnv(host_node, mnode),
  vec: Vec(mnode),
  idx: Int,
  len: Int,
) -> Option(Instance(host_node)) {
  case idx >= len {
    True -> None
    False ->
      case find_primary_instance(env, ffi.vec_get(vec, idx)) {
        Some(inst) -> Some(inst)
        None -> find_primary_in_vec(env, vec, idx + 1, len)
      }
  }
}

@target(javascript)
fn set_kept_backlink(
  env: KaEnv(host_node, mnode),
  node: mnode,
  entry: Option(KeptEntry(host_node, mnode)),
) -> Nil {
  case find_primary_instance(env, node) {
    Some(inst) -> instance.set_kept_backlink(inst, entry)
    None -> Nil
  }
}

@target(javascript)
fn parent_is_parked(inst: Instance(host_node)) -> Bool {
  case instance.parent(inst) {
    Some(parent) -> instance.is_parked(parent)
    None -> False
  }
}

@target(javascript)
fn update_effective_parked(
  env: KaEnv(host_node, mnode),
  inst: Instance(host_node),
  ancestor_parked: Bool,
) -> Nil {
  let next_parked = instance.is_parked_self(inst) || ancestor_parked
  let prev_parked = instance.is_parked(inst)
  case prev_parked == next_parked {
    True -> Nil
    False -> {
      instance.set_parked(inst, next_parked)
      case next_parked {
        True -> ffi.call_observer_park(inst)
        False -> env.on_unpark_instance(inst)
      }
      case
        instance.has_head(inst)
        && !instance.is_deferred(inst)
        && !instance.is_disposed(inst)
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
          instance.adjust_head_subtree(inst, delta)
        }
        False -> Nil
      }
      case instance.has_children(inst) {
        True -> {
          let children_vec = instance.children_vec(inst)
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

@target(javascript)
fn update_children_parked(
  env: KaEnv(host_node, mnode),
  vec: Vec(Instance(host_node)),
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

@target(javascript)
fn walk_ka(
  env: KaEnv(host_node, mnode),
  node: mnode,
  on_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
  on_inst: fn(Instance(host_node)) -> Nil,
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
      case descend_inst && !instance.is_parked(inst) {
        True -> walk_ka(env, mounted, on_mounts, on_inst, descend_inst)
        False -> Nil
      }
    }
    KaInner(inner) | KaOutlet(inner, _, _) ->
      walk_ka(env, inner, on_mounts, on_inst, descend_inst)
  }
}

@target(javascript)
fn walk_ka_vec(
  env: KaEnv(host_node, mnode),
  vec: Vec(mnode),
  idx: Int,
  len: Int,
  on_mounts: fn(Vec(ActiveMount(host_node))) -> Nil,
  on_inst: fn(Instance(host_node)) -> Nil,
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

@target(javascript)
fn detach_mounts(env: KaEnv(host_node, mnode), node: mnode) -> Nil {
  walk_ka(env, node, ffi.call_mount_stop_all, fn(_) { Nil }, True)
}

@target(javascript)
fn reattach_mounts(env: KaEnv(host_node, mnode), node: mnode) -> Nil {
  walk_ka(env, node, env.restart_mounts, fn(_) { Nil }, True)
}

@target(javascript)
fn park_mounted_roots(env: KaEnv(host_node, mnode), node: mnode) -> Nil {
  walk_ka(
    env,
    node,
    fn(_) { Nil },
    fn(inst) {
      instance.set_parked_self(inst, True)
      update_effective_parked(env, inst, parent_is_parked(inst))
    },
    False,
  )
}

@target(javascript)
fn unpark_mounted_roots(env: KaEnv(host_node, mnode), node: mnode) -> Nil {
  walk_ka(
    env,
    node,
    fn(_) { Nil },
    fn(inst) {
      instance.set_parked_self(inst, False)
      update_effective_parked(env, inst, parent_is_parked(inst))
    },
    False,
  )
}

@target(javascript)
fn rebind_parent_dom(
  env: KaEnv(host_node, mnode),
  node: mnode,
  new_dom: host_node,
  clear_parent_vec: Bool,
) -> Nil {
  case env.classify(node) {
    KaLeaf | KaElement(_, _, _) -> Nil
    KaInst(inst, mounted) -> {
      instance.set_parent_dom(inst, new_dom)
      case clear_parent_vec {
        True -> instance.bind_vec(inst, None, None)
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

@target(javascript)
fn rebind_frag_dom(
  env: KaEnv(host_node, mnode),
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

@internal
pub type JsOnlyTarget
