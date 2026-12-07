@target(javascript)
import gleam/int
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{
  type Erased, type MutMap, type MutSet, type Ref, type Vec,
}
@target(javascript)
import lui/mount.{
  type Mount, type MountFamily, EphemeralMount, KeyedMount, UnmappedMount,
}

@target(javascript)
/// Opaque runtime mount engine state for an active element mount hook.
pub type ActiveMount(host_node) {
  ActiveMount(
    key: String,
    name: String,
    family: MountFamily,
    owner_id: Int,
    owner_depth: Int,
    args_key: Ref(String),
    before_commit: Bool,
    is_live: Bool,
    mount_spec: Ref(Mount(Erased)),
    resolve_ref: Ref(fn(Erased) -> Option(Erased)),
    on_update: Ref(Option(fn(String) -> Nil)),
    cleanup: Ref(Option(fn() -> Nil)),
    active: Ref(Bool),
    dom: host_node,
  )
}

@target(javascript)
/// Callbacks bridging `kernel.Tree` to the tree-shakeable mount engine.
pub type MountEnv(host_node) {
  MountEnv(
    runs_mounts: Bool,
    disposed: Ref(Bool),
    before_commit: Vec(fn() -> Nil),
    after_commit: Vec(fn() -> Nil),
    is_owner_alive: fn(Int) -> Bool,
    dispatch_to_id: fn(Int, Erased) -> Nil,
    fail_owner: fn(Int, String, String) -> Nil,
    to_host_node: fn(host_node) -> ffi.HostNode,
    unpack_hook: fn(Erased) -> #(Bool, Int, Int, Mount(Erased)),
  )
}

@target(javascript)
type RankedMount {
  RankedMount(
    is_consumer: Int,
    neg_depth: Int,
    order: Int,
    owner_id: Int,
    owner_depth: Int,
    mount: Mount(Erased),
  )
}

@target(javascript)
/// Register the element-mount reconciliation engine (called lazily by `view.with_mount` / `make_part*`).
pub fn register() -> Nil {
  ffi.register_mount_engine(
    ffi.unsafe_coerce(attach_mounts_impl),
    ffi.unsafe_coerce(patch_mounts_impl),
    ffi.unsafe_coerce(stop_all_active_mounts_impl),
    ffi.unsafe_coerce(restart_active_mounts_impl),
  )
}

@target(javascript)
fn sort_mounts_by_layer(
  env: MountEnv(host_node),
  mounts: List(Erased),
) -> Vec(RankedMount) {
  let vec = ffi.vec_new()
  push_ranked_mounts(env, mounts, 0, vec)
  case ffi.vec_length(vec) > 1 {
    True ->
      ffi.vec_sort_by(vec, fn(a, b) {
        case a.is_consumer != b.is_consumer {
          True -> a.is_consumer - b.is_consumer
          False ->
            case a.neg_depth != b.neg_depth {
              True -> a.neg_depth - b.neg_depth
              False -> a.order - b.order
            }
        }
      })
    False -> Nil
  }
  vec
}

@target(javascript)
fn push_ranked_mounts(
  env: MountEnv(host_node),
  mounts: List(Erased),
  idx: Int,
  vec: Vec(RankedMount),
) -> Nil {
  case mounts {
    [] -> Nil
    [hook, ..rest] -> {
      let #(is_own, owner_id, owner_depth, m) = env.unpack_hook(hook)
      let rm = case is_own {
        True ->
          RankedMount(
            is_consumer: 1,
            neg_depth: 0,
            order: idx,
            owner_id: owner_id,
            owner_depth: owner_depth,
            mount: m,
          )
        False ->
          RankedMount(
            is_consumer: 0,
            neg_depth: 0 - owner_depth,
            order: idx,
            owner_id: owner_id,
            owner_depth: owner_depth,
            mount: m,
          )
      }
      ffi.vec_push(vec, rm)
      push_ranked_mounts(env, rest, idx + 1, vec)
    }
  }
}

@target(javascript)
fn mount_family_tag(family: MountFamily) -> String {
  case family {
    UnmappedMount -> "u"
    KeyedMount(id) -> "k:" <> int.to_string(id)
    EphemeralMount(id) -> "e:" <> int.to_string(id)
  }
}

@target(javascript)
fn mount_entry_key(
  owner_id: Int,
  name: String,
  is_live: Bool,
  family: MountFamily,
) -> String {
  let live_tag = case is_live {
    True -> "1"
    False -> "0"
  }
  int.to_string(owner_id)
  <> "\u{0000}"
  <> name
  <> "\u{0000}"
  <> live_tag
  <> "\u{0000}"
  <> mount_family_tag(family)
}

@target(javascript)
fn is_live_mount_spec(m: Mount(Erased)) -> Bool {
  mount.mount_is_live(m)
}

@target(javascript)
fn schedule_mount_start(
  env: MountEnv(host_node),
  entry: ActiveMount(host_node),
) -> Nil {
  let start_thunk = fn() {
    case
      ffi.get_ref(entry.active)
      && !ffi.get_ref(env.disposed)
      && env.is_owner_alive(entry.owner_id)
    {
      False -> Nil
      True -> {
        let emit_erased = fn(raw: Erased) {
          case ffi.get_ref(entry.active) && !ffi.get_ref(env.disposed) {
            False -> Nil
            True ->
              case ffi.get_ref(entry.resolve_ref)(raw) {
                None -> Nil
                Some(msg) -> env.dispatch_to_id(entry.owner_id, msg)
              }
          }
        }
        let host_node_opaque = env.to_host_node(entry.dom)
        let spec = ffi.get_ref(entry.mount_spec)
        mount.dispatch_runner(
          spec,
          fn(run) {
            case ffi.try_call(fn() { run(host_node_opaque, emit_erased) }) {
              Ok(cleanup) ->
                case ffi.get_ref(entry.active) {
                  True -> ffi.set_ref(entry.cleanup, Some(cleanup))
                  False -> {
                    let _ = ffi.try_call(cleanup)
                    Nil
                  }
                }
              Error(err) ->
                env.fail_owner(entry.owner_id, "mount:" <> entry.name, err)
            }
          },
          fn(start) {
            case ffi.try_call(fn() { start(host_node_opaque, emit_erased) }) {
              Ok(#(on_upd, cleanup)) ->
                case ffi.get_ref(entry.active) {
                  True -> {
                    ffi.set_ref(entry.on_update, Some(on_upd))
                    ffi.set_ref(entry.cleanup, Some(cleanup))
                  }
                  False -> {
                    let _ = ffi.try_call(cleanup)
                    Nil
                  }
                }
              Error(err) ->
                env.fail_owner(entry.owner_id, "mount:" <> entry.name, err)
            }
          },
        )
      }
    }
  }
  case entry.before_commit {
    True -> ffi.vec_push(env.before_commit, start_thunk)
    False -> ffi.vec_push(env.after_commit, start_thunk)
  }
}

@target(javascript)
fn stop_active_mount(entry: ActiveMount(host_node)) -> Nil {
  ffi.set_ref(entry.active, False)
  ffi.set_ref(entry.on_update, None)
  case ffi.get_ref(entry.cleanup) {
    None -> Nil
    Some(cleanup) -> {
      ffi.set_ref(entry.cleanup, None)
      let _ = ffi.try_call(cleanup)
      Nil
    }
  }
}

@target(javascript)
fn attach_mounts_impl(
  env: MountEnv(host_node),
  dom: host_node,
  mounts: List(Erased),
) -> Option(Vec(ActiveMount(host_node))) {
  let ranked = sort_mounts_by_layer(env, mounts)
  let len = ffi.vec_length(ranked)
  case env.runs_mounts {
    False -> {
      run_inert_paints(env, ranked, 0, len, dom)
      None
    }
    True -> {
      let active_vec = ffi.vec_new()
      start_ranked_mounts(env, ranked, 0, len, dom, active_vec)
      Some(active_vec)
    }
  }
}

@target(javascript)
fn run_inert_paints(
  env: MountEnv(host_node),
  ranked: Vec(RankedMount),
  idx: Int,
  len: Int,
  dom: host_node,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let rm = ffi.vec_get(ranked, idx)
      case mount.mount_paint(rm.mount) {
        Some(paint_fn) -> {
          let host_node_opaque = env.to_host_node(dom)
          let _ = ffi.try_call(fn() { paint_fn(host_node_opaque) })
          Nil
        }
        None -> Nil
      }
      run_inert_paints(env, ranked, idx + 1, len, dom)
    }
  }
}

@target(javascript)
fn start_ranked_mounts(
  env: MountEnv(host_node),
  ranked: Vec(RankedMount),
  idx: Int,
  len: Int,
  dom: host_node,
  out: Vec(ActiveMount(host_node)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let rm = ffi.vec_get(ranked, idx)
      let entry = make_active_mount(rm, dom)
      ffi.vec_push(out, entry)
      schedule_mount_start(env, entry)
      start_ranked_mounts(env, ranked, idx + 1, len, dom, out)
    }
  }
}

@target(javascript)
fn make_active_mount(
  rm: RankedMount,
  dom: host_node,
) -> ActiveMount(host_node) {
  let name = mount.mount_name(rm.mount)
  let family = mount.mount_family(rm.mount)
  let is_live = is_live_mount_spec(rm.mount)
  ActiveMount(
    key: mount_entry_key(rm.owner_id, name, is_live, family),
    name: name,
    family: family,
    owner_id: rm.owner_id,
    owner_depth: rm.owner_depth,
    args_key: ffi.new_ref(mount.mount_args_key(rm.mount)),
    before_commit: mount.mount_before_commit(rm.mount),
    is_live: is_live,
    mount_spec: ffi.new_ref(rm.mount),
    resolve_ref: ffi.new_ref(mount.mount_resolve(rm.mount)),
    on_update: ffi.new_ref(None),
    cleanup: ffi.new_ref(None),
    active: ffi.new_ref(True),
    dom: dom,
  )
}

@target(javascript)
type MountPlan(host_node) {
  KeepMount(existing: ActiveMount(host_node), ranked: RankedMount)
  StartFreshMount(ranked: RankedMount)
}

@target(javascript)
fn patch_mounts_impl(
  env: MountEnv(host_node),
  dom: host_node,
  old_mounts: Option(Vec(ActiveMount(host_node))),
  new_mounts: List(Erased),
) -> Option(Vec(ActiveMount(host_node))) {
  case old_mounts, new_mounts {
    None, [] -> None
    Some(old_vec), [] -> {
      stop_all_active_mounts_impl(old_vec)
      None
    }
    None, _ -> attach_mounts_impl(env, dom, new_mounts)
    Some(old_vec), _ -> {
      let ranked = sort_mounts_by_layer(env, new_mounts)
      let new_len = ffi.vec_length(ranked)
      case env.runs_mounts {
        False -> {
          stop_all_active_mounts_impl(old_vec)
          run_inert_paints(env, ranked, 0, new_len, dom)
          None
        }
        True -> {
          let old_len = ffi.vec_length(old_vec)
          let old_buckets = ffi.map_new()
          index_active_mounts(old_vec, 0, old_len, old_buckets)
          let matched = ffi.set_new()
          let plan = ffi.vec_new()
          plan_ranked_mounts(ranked, 0, new_len, old_buckets, matched, plan)
          // Teardown EVERY unmatched old mount strictly before starting replacements.
          stop_unmatched_mounts(old_vec, 0, old_len, matched)
          let next_vec = ffi.vec_new()
          execute_mount_plan(env, plan, 0, new_len, dom, next_vec)
          Some(next_vec)
        }
      }
    }
  }
}

@target(javascript)
fn stop_all_active_mounts_impl(vec: Vec(ActiveMount(host_node))) -> Nil {
  stop_all_loop(vec, 0, ffi.vec_length(vec))
}

@target(javascript)
fn stop_all_loop(vec: Vec(ActiveMount(host_node)), idx: Int, len: Int) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      stop_active_mount(ffi.vec_get(vec, idx))
      stop_all_loop(vec, idx + 1, len)
    }
  }
}

@target(javascript)
fn restart_active_mounts_impl(
  env: MountEnv(host_node),
  vec: Vec(ActiveMount(host_node)),
) -> Nil {
  restart_loop(env, vec, 0, ffi.vec_length(vec))
}

@target(javascript)
fn restart_loop(
  env: MountEnv(host_node),
  vec: Vec(ActiveMount(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(vec, idx)
      ffi.set_ref(entry.active, True)
      ffi.set_ref(entry.on_update, None)
      ffi.set_ref(entry.cleanup, None)
      schedule_mount_start(env, entry)
      restart_loop(env, vec, idx + 1, len)
    }
  }
}

@target(javascript)
fn index_active_mounts(
  vec: Vec(ActiveMount(host_node)),
  idx: Int,
  len: Int,
  buckets: MutMap(String, Vec(ActiveMount(host_node))),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(vec, idx)
      let bucket = case ffi.map_get(buckets, entry.key) {
        Some(existing) -> existing
        None -> {
          let created = ffi.vec_new()
          ffi.map_set(buckets, entry.key, created)
          created
        }
      }
      ffi.vec_push(bucket, entry)
      index_active_mounts(vec, idx + 1, len, buckets)
    }
  }
}

@target(javascript)
fn claim_compatible_mount(
  bucket: Vec(ActiveMount(host_node)),
  idx: Int,
  len: Int,
  is_live: Bool,
  next_args: String,
  matched: MutSet(ActiveMount(host_node)),
) -> Option(ActiveMount(host_node)) {
  case idx >= len {
    True -> None
    False -> {
      let candidate = ffi.vec_get(bucket, idx)
      let already_used = ffi.set_has(matched, candidate)
      let args_compatible =
        is_live || ffi.get_ref(candidate.args_key) == next_args
      case !already_used && args_compatible {
        True -> {
          ffi.set_add(matched, candidate)
          Some(candidate)
        }
        False ->
          claim_compatible_mount(
            bucket,
            idx + 1,
            len,
            is_live,
            next_args,
            matched,
          )
      }
    }
  }
}

@target(javascript)
fn plan_ranked_mounts(
  ranked: Vec(RankedMount),
  idx: Int,
  len: Int,
  old_buckets: MutMap(String, Vec(ActiveMount(host_node))),
  matched: MutSet(ActiveMount(host_node)),
  plan: Vec(MountPlan(host_node)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let rm = ffi.vec_get(ranked, idx)
      let next_is_live = is_live_mount_spec(rm.mount)
      let next_family = mount.mount_family(rm.mount)
      let k =
        mount_entry_key(
          rm.owner_id,
          mount.mount_name(rm.mount),
          next_is_live,
          next_family,
        )
      let planned = case ffi.map_get(old_buckets, k) {
        None -> StartFreshMount(rm)
        Some(bucket) ->
          case
            claim_compatible_mount(
              bucket,
              0,
              ffi.vec_length(bucket),
              next_is_live,
              mount.mount_args_key(rm.mount),
              matched,
            )
          {
            Some(existing) -> KeepMount(existing, rm)
            None -> StartFreshMount(rm)
          }
      }
      ffi.vec_push(plan, planned)
      plan_ranked_mounts(ranked, idx + 1, len, old_buckets, matched, plan)
    }
  }
}

@target(javascript)
fn stop_unmatched_mounts(
  old_vec: Vec(ActiveMount(host_node)),
  idx: Int,
  len: Int,
  matched: MutSet(ActiveMount(host_node)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(old_vec, idx)
      case ffi.set_has(matched, entry) {
        True -> Nil
        False -> stop_active_mount(entry)
      }
      stop_unmatched_mounts(old_vec, idx + 1, len, matched)
    }
  }
}

@target(javascript)
fn execute_mount_plan(
  env: MountEnv(host_node),
  plan: Vec(MountPlan(host_node)),
  idx: Int,
  len: Int,
  dom: host_node,
  out: Vec(ActiveMount(host_node)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      case ffi.vec_get(plan, idx) {
        StartFreshMount(rm) -> {
          let fresh = make_active_mount(rm, dom)
          ffi.vec_push(out, fresh)
          schedule_mount_start(env, fresh)
        }
        KeepMount(existing, rm) -> {
          let prev_args = ffi.get_ref(existing.args_key)
          let next_args = mount.mount_args_key(rm.mount)
          ffi.set_ref(existing.resolve_ref, mount.mount_resolve(rm.mount))
          ffi.set_ref(existing.mount_spec, rm.mount)
          ffi.vec_push(out, existing)
          case existing.is_live && prev_args != next_args {
            False -> Nil
            True -> {
              ffi.set_ref(existing.args_key, next_args)
              let new_args = next_args
              let upd_thunk = fn() {
                case
                  ffi.get_ref(existing.active) && !ffi.get_ref(env.disposed)
                {
                  False -> Nil
                  True ->
                    case ffi.get_ref(existing.on_update) {
                      Some(on_upd) -> {
                        let _ = ffi.try_call(fn() { on_upd(new_args) })
                        Nil
                      }
                      None -> Nil
                    }
                }
              }
              case mount.mount_before_commit(rm.mount) {
                True -> ffi.vec_push(env.before_commit, upd_thunk)
                False -> ffi.vec_push(env.after_commit, upd_thunk)
              }
            }
          }
        }
      }
      execute_mount_plan(env, plan, idx + 1, len, dom, out)
    }
  }
}

@internal
pub type JsOnlyTarget
