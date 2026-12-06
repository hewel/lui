import gleam/option.{type Option, None, Some}
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
import lui/subscription.{type Subscription, DirectSub, Sub}

const f_disposed = 32

@external(javascript, "../../lui_ffi.mjs", "inst_flag")
fn inst_flag(inst: inst, mask: Int) -> Bool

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

@external(javascript, "../../lui_ffi.mjs", "inst_clear_coll")
fn inst_clear_coll(inst: inst, field: String) -> Nil

pub type ActiveSub {
  ActiveSub(
    full_key: String,
    is_direct: Bool,
    active: Ref(Bool),
    resolve_ref: Ref(fn(Erased) -> Option(Erased)),
    state_ref: Ref(Erased),
    unsubscribe: fn() -> Nil,
  )
}

pub type SubEnv(inst) {
  SubEnv(
    tree_disposed: Ref(Bool),
    send_erased: fn(inst, Erased) -> Nil,
    fail_instance: fn(inst, String, String) -> Nil,
    log_started: fn(inst, String) -> Nil,
    log_stopped: fn(inst, String) -> Nil,
  )
}

/// Register the subscription engine (called lazily by `*_with_subscriptions`).
pub fn register() -> Nil {
  ffi.register_sub_engine(
    ffi.unsafe_coerce(reconcile_sub_tree_impl),
    ffi.unsafe_coerce(stop_all_subscriptions_impl),
  )
}

fn reconcile_sub_tree_impl(
  env: SubEnv(inst),
  inst: inst,
  sub_tree: Subscription(Erased),
) -> Nil {
  let flat = subscription.flatten(sub_tree)
  let desired: MutMap(String, Subscription(Erased)) = ffi.map_new()
  let order: Vec(String) = ffi.vec_new()
  collect_desired_subs(flat, desired, order)

  // PHASE 1: Strict teardown FIRST for removed or kind-changed keys
  case inst_has_coll(inst, "activeSubs") {
    True -> {
      let existing = inst_coll_values_vec(inst, "activeSubs")
      teardown_removed_subs(
        env,
        inst,
        existing,
        0,
        ffi.vec_length(existing),
        desired,
      )
    }
    False -> Nil
  }

  // PHASE 2: Update surviving subscriptions in-place & start new ones
  start_or_update_subs(env, inst, order, 0, ffi.vec_length(order), desired)
}

fn collect_desired_subs(
  subs: List(Subscription(Erased)),
  desired: MutMap(String, Subscription(Erased)),
  order: Vec(String),
) -> Nil {
  case subs {
    [] -> Nil
    [s, ..rest] -> {
      case sub_full_key(s) {
        None -> Nil
        Some(fk) -> {
          case ffi.map_has(desired, fk) {
            True -> Nil
            False -> ffi.vec_push(order, fk)
          }
          ffi.map_set(desired, fk, s)
        }
      }
      collect_desired_subs(rest, desired, order)
    }
  }
}

fn sub_full_key(s: Subscription(Erased)) -> Option(String) {
  case s {
    Sub(key, deps_key, _, _) -> Some(subscription.full_key(key, deps_key))
    DirectSub(key, deps_key, _, _, _) ->
      Some(subscription.full_key(key, deps_key))
    _ -> None
  }
}

fn is_direct_sub(s: Subscription(Erased)) -> Bool {
  case s {
    DirectSub(_, _, _, _, _) -> True
    _ -> False
  }
}

fn teardown_removed_subs(
  env: SubEnv(inst),
  inst: inst,
  existing: Vec(ActiveSub),
  idx: Int,
  len: Int,
  desired: MutMap(String, Subscription(Erased)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(existing, idx)
      let keep = case ffi.map_get(desired, entry.full_key) {
        None -> False
        Some(next_spec) -> is_direct_sub(next_spec) == entry.is_direct
      }
      case keep {
        True -> Nil
        False -> {
          inst_map_delete(inst, "activeSubs", entry.full_key)
          ffi.set_ref(entry.active, False)
          let _ = ffi.try_call(entry.unsubscribe)
          env.log_stopped(inst, entry.full_key)
        }
      }
      teardown_removed_subs(env, inst, existing, idx + 1, len, desired)
    }
  }
}

fn start_or_update_subs(
  env: SubEnv(inst),
  inst: inst,
  order: Vec(String),
  idx: Int,
  len: Int,
  desired: MutMap(String, Subscription(Erased)),
) -> Nil {
  case idx >= len || inst_flag(inst, f_disposed) {
    True -> Nil
    False -> {
      let fk = ffi.vec_get(order, idx)
      case ffi.map_get(desired, fk) {
        None -> Nil
        Some(spec) -> {
          let existing_opt: Option(ActiveSub) =
            inst_map_get(inst, "activeSubs", fk)
          case existing_opt {
            Some(existing) ->
              case spec {
                Sub(_, _, _, resolve) ->
                  ffi.set_ref(existing.resolve_ref, resolve)
                DirectSub(_, _, next_state, _, resolve) -> {
                  ffi.set_ref(existing.resolve_ref, resolve)
                  ffi.set_ref(existing.state_ref, next_state)
                }
                _ -> Nil
              }
            None -> start_new_sub(env, inst, fk, spec)
          }
        }
      }
      start_or_update_subs(env, inst, order, idx + 1, len, desired)
    }
  }
}

fn start_new_sub(
  env: SubEnv(inst),
  inst: inst,
  fk: String,
  spec: Subscription(Erased),
) -> Nil {
  let active = ffi.new_ref(True)
  let make_emit = fn(resolve_ref: Ref(fn(Erased) -> Option(Erased))) {
    fn(raw: Erased) {
      case
        ffi.get_ref(active)
        && !inst_flag(inst, f_disposed)
        && !ffi.get_ref(env.tree_disposed)
      {
        False -> Nil
        True ->
          case ffi.get_ref(resolve_ref)(raw) {
            None -> Nil
            Some(msg) -> env.send_erased(inst, msg)
          }
      }
    }
  }
  let finish_start = fn(
    is_direct: Bool,
    resolve_ref: Ref(fn(Erased) -> Option(Erased)),
    state_ref: Ref(Erased),
    res: Result(fn() -> Nil, String),
  ) {
    case res {
      Error(err) -> env.fail_instance(inst, "subscription:" <> fk, err)
      Ok(unsub) ->
        case inst_flag(inst, f_disposed) || ffi.get_ref(env.tree_disposed) {
          True -> {
            ffi.set_ref(active, False)
            let _ = ffi.try_call(unsub)
            Nil
          }
          False -> {
            let entry =
              ActiveSub(
                full_key: fk,
                is_direct: is_direct,
                active: active,
                resolve_ref: resolve_ref,
                state_ref: state_ref,
                unsubscribe: unsub,
              )
            ffi.map_set(inst_map_or_new(inst, "activeSubs"), fk, entry)
            env.log_started(inst, fk)
          }
        }
    }
  }

  case spec {
    Sub(_, _, start, resolve) -> {
      let resolve_ref = ffi.new_ref(resolve)
      let state_ref = ffi.new_ref(ffi.unsafe_coerce(Nil))
      finish_start(
        False,
        resolve_ref,
        state_ref,
        ffi.try_call1(start, make_emit(resolve_ref)),
      )
    }
    DirectSub(_, _, initial_state, attach, resolve) -> {
      let resolve_ref = ffi.new_ref(resolve)
      let state_ref = ffi.new_ref(initial_state)
      let get_state = fn() { ffi.get_ref(state_ref) }
      finish_start(
        True,
        resolve_ref,
        state_ref,
        ffi.try_call2(attach, get_state, make_emit(resolve_ref)),
      )
    }
    _ -> Nil
  }
}

fn stop_all_subscriptions_impl(env: SubEnv(inst), inst: inst) -> Nil {
  case inst_has_coll(inst, "activeSubs") {
    False -> Nil
    True -> {
      let subs = inst_coll_values_vec(inst, "activeSubs")
      inst_clear_coll(inst, "activeSubs")
      stop_subs_loop(env, inst, subs, 0, ffi.vec_length(subs))
    }
  }
}

fn stop_subs_loop(
  env: SubEnv(inst),
  inst: inst,
  subs: Vec(ActiveSub),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(subs, idx)
      ffi.set_ref(entry.active, False)
      let _ = ffi.try_call(entry.unsubscribe)
      env.log_stopped(inst, entry.full_key)
      stop_subs_loop(env, inst, subs, idx + 1, len)
    }
  }
}
