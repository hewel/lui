@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/subscription.{type SubFamily, type Subscription}

@target(javascript)
pub type ActiveSub {
  ActiveSub(
    full_key: String,
    is_direct: Bool,
    family: SubFamily,
    active: Ref(Bool),
    resolve_ref: Ref(fn(Erased) -> Option(Erased)),
    state_ref: Ref(Erased),
    unsubscribe: fn() -> Nil,
  )
}

@target(javascript)
pub type SubEnv(h) {
  SubEnv(
    tree_disposed: Ref(Bool),
    send_erased: fn(Instance(h), Erased) -> Nil,
    fail_instance: fn(Instance(h), String, String) -> Nil,
    log_started: fn(Instance(h), String) -> Nil,
    log_stopped: fn(Instance(h), String) -> Nil,
  )
}

@target(javascript)
/// Internal unpacked observer descriptor (avoids cycle with `lui/component`).
pub type ObserverData {
  ObserverData(
    key: String,
    revision: Int,
    current_revision: fn() -> Int,
    subscribe: fn(fn() -> Nil) -> fn() -> Nil,
  )
}

@target(javascript)
pub type ActiveObserver {
  ActiveObserver(
    key: String,
    active: Ref(Bool),
    attaching: Ref(Bool),
    attached: Ref(Bool),
    rendered_revision: Ref(Int),
    current_revision: Ref(fn() -> Int),
    unsubscribe: Ref(Option(fn() -> Nil)),
  )
}

@target(javascript)
pub type ObserverEnv(h) {
  ObserverEnv(
    tree_disposed: Ref(Bool),
    mark_dirty_and_schedule: fn(Instance(h)) -> Nil,
    schedule_reconcile: fn(Instance(h), List(ObserverData)) -> Nil,
    fail_instance: fn(Instance(h), String, String) -> Nil,
  )
}

@target(javascript)
/// Register the subscription engine (called lazily by `with_subscriptions`).
pub fn register() -> Nil {
  ffi.register_sub_engine(
    ffi.unsafe_coerce(reconcile_sub_tree_impl),
    ffi.unsafe_coerce(stop_all_subscriptions_impl),
  )
}

@target(javascript)
/// Register the render-observer engine (called lazily by `with_observer`).
pub fn register_observers() -> Nil {
  ffi.register_observer_engine(
    ffi.unsafe_coerce(reconcile_observers_impl),
    ffi.unsafe_coerce(stop_all_observers_impl),
    ffi.unsafe_coerce(park_observers_impl),
    ffi.unsafe_coerce(unpark_observers_impl),
  )
}

// =============================================================================
// Subscription Reconciliation Engine
// =============================================================================

@target(javascript)
fn reconcile_sub_tree_impl(
  env: SubEnv(h),
  inst: Instance(h),
  sub_tree: Subscription(Erased),
) -> Nil {
  let flat = subscription.flatten(sub_tree)
  let desired: MutMap(String, Subscription(Erased)) = ffi.map_new()
  let order: Vec(String) = ffi.vec_new()
  collect_desired_subs(flat, desired, order)

  // PHASE 1: Strict teardown FIRST for removed or kind-changed keys
  case instance.has_active_subs(inst) {
    True -> {
      let existing = instance.active_subs_vec(inst)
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

@target(javascript)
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

@target(javascript)
fn sub_full_key(s: Subscription(Erased)) -> Option(String) {
  subscription.entry_full_key(s)
}

@target(javascript)
fn is_direct_sub(s: Subscription(Erased)) -> Bool {
  subscription.is_direct(s)
}

@target(javascript)
fn teardown_removed_subs(
  env: SubEnv(h),
  inst: Instance(h),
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
        Some(next_spec) ->
          is_direct_sub(next_spec) == entry.is_direct
          && subscription.entry_family(next_spec) == entry.family
      }
      case keep {
        True -> Nil
        False -> {
          instance.delete_active_sub(inst, entry.full_key)
          ffi.set_ref(entry.active, False)
          let _ = ffi.try_call(entry.unsubscribe)
          env.log_stopped(inst, entry.full_key)
        }
      }
      teardown_removed_subs(env, inst, existing, idx + 1, len, desired)
    }
  }
}

@target(javascript)
fn start_or_update_subs(
  env: SubEnv(h),
  inst: Instance(h),
  order: Vec(String),
  idx: Int,
  len: Int,
  desired: MutMap(String, Subscription(Erased)),
) -> Nil {
  case idx >= len || instance.is_disposed(inst) {
    True -> Nil
    False -> {
      let fk = ffi.vec_get(order, idx)
      case ffi.map_get(desired, fk) {
        None -> Nil
        Some(spec) -> {
          let existing_opt: Option(ActiveSub) =
            instance.get_active_sub(inst, fk)
          case existing_opt {
            Some(existing) ->
              subscription.dispatch_update(
                spec,
                fn(resolve) { ffi.set_ref(existing.resolve_ref, resolve) },
                fn(next_state, resolve) {
                  ffi.set_ref(existing.resolve_ref, resolve)
                  ffi.set_ref(existing.state_ref, next_state)
                },
              )
            None -> start_new_sub(env, inst, fk, spec)
          }
        }
      }
      start_or_update_subs(env, inst, order, idx + 1, len, desired)
    }
  }
}

@target(javascript)
fn start_new_sub(
  env: SubEnv(h),
  inst: Instance(h),
  fk: String,
  spec: Subscription(Erased),
) -> Nil {
  let active = ffi.new_ref(True)
  let make_emit = fn(resolve_ref: Ref(fn(Erased) -> Option(Erased))) {
    fn(raw: Erased) {
      case
        ffi.get_ref(active)
        && !instance.is_disposed(inst)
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
  let family = subscription.entry_family(spec)
  let finish_start = fn(
    is_direct: Bool,
    resolve_ref: Ref(fn(Erased) -> Option(Erased)),
    state_ref: Ref(Erased),
    res: Result(fn() -> Nil, String),
  ) {
    case res {
      Error(err) -> env.fail_instance(inst, "subscription:" <> fk, err)
      Ok(unsub) ->
        case instance.is_disposed(inst) || ffi.get_ref(env.tree_disposed) {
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
                family: family,
                active: active,
                resolve_ref: resolve_ref,
                state_ref: state_ref,
                unsubscribe: unsub,
              )
            ffi.map_set(instance.active_subs_map(inst), fk, entry)
            env.log_started(inst, fk)
          }
        }
    }
  }

  subscription.dispatch_start(
    spec,
    fn(start, resolve) {
      let resolve_ref = ffi.new_ref(resolve)
      let state_ref = ffi.new_ref(ffi.unsafe_coerce(Nil))
      finish_start(
        False,
        resolve_ref,
        state_ref,
        ffi.try_call1(start, make_emit(resolve_ref)),
      )
    },
    fn(initial_state, attach, resolve) {
      let resolve_ref = ffi.new_ref(resolve)
      let state_ref = ffi.new_ref(initial_state)
      let get_state = fn() { ffi.get_ref(state_ref) }
      finish_start(
        True,
        resolve_ref,
        state_ref,
        ffi.try_call2(attach, get_state, make_emit(resolve_ref)),
      )
    },
  )
}

@target(javascript)
fn stop_all_subscriptions_impl(env: SubEnv(h), inst: Instance(h)) -> Nil {
  case instance.has_active_subs(inst) {
    False -> Nil
    True -> {
      let subs = instance.active_subs_vec(inst)
      instance.clear_active_subs(inst)
      stop_subs_loop(env, inst, subs, 0, ffi.vec_length(subs))
    }
  }
}

@target(javascript)
fn stop_subs_loop(
  env: SubEnv(h),
  inst: Instance(h),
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

// =============================================================================
// Render-Observer Lifecycle Engine (Post-Commit, Zero-Message Invalidation)
// =============================================================================

@target(javascript)
fn detach_observer_entry(entry: ActiveObserver) -> Nil {
  ffi.set_ref(entry.active, False)
  ffi.set_ref(entry.attaching, False)
  ffi.set_ref(entry.attached, False)
  case ffi.get_ref(entry.unsubscribe) {
    None -> Nil
    Some(unsub) -> {
      ffi.set_ref(entry.unsubscribe, None)
      let _ = ffi.try_call(unsub)
      Nil
    }
  }
}

@target(javascript)
fn collect_desired_observers(
  items: List(ObserverData),
  desired: MutMap(String, ObserverData),
  order: Vec(String),
) -> Nil {
  case items {
    [] -> Nil
    [obs, ..rest] -> {
      case ffi.map_has(desired, obs.key) {
        True -> Nil
        False -> ffi.vec_push(order, obs.key)
      }
      ffi.map_set(desired, obs.key, obs)
      collect_desired_observers(rest, desired, order)
    }
  }
}

@target(javascript)
fn make_detached_observer(obs: ObserverData) -> ActiveObserver {
  ActiveObserver(
    key: obs.key,
    active: ffi.new_ref(False),
    attaching: ffi.new_ref(False),
    attached: ffi.new_ref(False),
    rendered_revision: ffi.new_ref(obs.revision),
    current_revision: ffi.new_ref(obs.current_revision),
    unsubscribe: ffi.new_ref(None),
  )
}

@target(javascript)
fn reconcile_observers_impl(
  env: ObserverEnv(h),
  inst: Instance(h),
  desired_list: List(ObserverData),
) -> Nil {
  case instance.is_disposed_or_failed(inst) || ffi.get_ref(env.tree_disposed) {
    True -> Nil
    False -> {
      let desired: MutMap(String, ObserverData) = ffi.map_new()
      let order: Vec(String) = ffi.vec_new()
      collect_desired_observers(desired_list, desired, order)

      case instance.is_parked(inst) {
        True -> {
          // Detached record only: remember exact rendered revisions for unpark resample.
          case instance.has_active_observers(inst) {
            True -> {
              let existing = instance.active_observers_vec(inst)
              instance.clear_active_observers(inst)
              detach_observers_loop(existing, 0, ffi.vec_length(existing))
            }
            False -> Nil
          }
          store_detached_observers(
            inst,
            order,
            0,
            ffi.vec_length(order),
            desired,
          )
        }
        False -> {
          // PHASE 1: Teardown removed observer keys first
          case instance.has_active_observers(inst) {
            True -> {
              let existing = instance.active_observers_vec(inst)
              teardown_removed_observers(
                inst,
                existing,
                0,
                ffi.vec_length(existing),
                desired,
              )
            }
            False -> Nil
          }

          // PHASE 2: Update attached entries in-place or attach new/detached entries
          let needs_rerender = ffi.new_ref(False)
          reconcile_desired_observers(
            env,
            inst,
            order,
            0,
            ffi.vec_length(order),
            desired,
            needs_rerender,
          )

          case
            ffi.get_ref(needs_rerender)
            && !instance.is_disposed_or_failed(inst)
            && !instance.is_parked(inst)
            && !ffi.get_ref(env.tree_disposed)
          {
            True -> env.mark_dirty_and_schedule(inst)
            False -> Nil
          }
        }
      }
    }
  }
}

@target(javascript)
fn store_detached_observers(
  inst: Instance(h),
  order: Vec(String),
  idx: Int,
  len: Int,
  desired: MutMap(String, ObserverData),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let k = ffi.vec_get(order, idx)
      case ffi.map_get(desired, k) {
        Some(obs) ->
          ffi.map_set(
            instance.active_observers_map(inst),
            obs.key,
            make_detached_observer(obs),
          )
        None -> Nil
      }
      store_detached_observers(inst, order, idx + 1, len, desired)
    }
  }
}

@target(javascript)
fn teardown_removed_observers(
  inst: Instance(h),
  existing: Vec(ActiveObserver),
  idx: Int,
  len: Int,
  desired: MutMap(String, ObserverData),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(existing, idx)
      case ffi.map_has(desired, entry.key) {
        True -> Nil
        False -> {
          instance.delete_active_observer(inst, entry.key)
          detach_observer_entry(entry)
        }
      }
      teardown_removed_observers(inst, existing, idx + 1, len, desired)
    }
  }
}

@target(javascript)
fn reconcile_desired_observers(
  env: ObserverEnv(h),
  inst: Instance(h),
  order: Vec(String),
  idx: Int,
  len: Int,
  desired: MutMap(String, ObserverData),
  needs_rerender: Ref(Bool),
) -> Nil {
  case
    idx >= len
    || instance.is_disposed_or_failed(inst)
    || instance.is_parked(inst)
    || ffi.get_ref(env.tree_disposed)
  {
    True -> Nil
    False -> {
      let k = ffi.vec_get(order, idx)
      case ffi.map_get(desired, k) {
        None -> Nil
        Some(obs) -> {
          let existing_opt: Option(ActiveObserver) =
            instance.get_active_observer(inst, k)
          case existing_opt {
            Some(existing) ->
              case ffi.get_ref(existing.attached) {
                True -> {
                  ffi.set_ref(existing.rendered_revision, obs.revision)
                  ffi.set_ref(existing.current_revision, obs.current_revision)
                  check_observer_drift(env, inst, obs, needs_rerender)
                }
                False -> attach_observer(env, inst, obs, needs_rerender)
              }
            None -> attach_observer(env, inst, obs, needs_rerender)
          }
        }
      }
      reconcile_desired_observers(
        env,
        inst,
        order,
        idx + 1,
        len,
        desired,
        needs_rerender,
      )
    }
  }
}

@target(javascript)
fn check_observer_drift(
  env: ObserverEnv(h),
  inst: Instance(h),
  obs: ObserverData,
  needs_rerender: Ref(Bool),
) -> Nil {
  case ffi.try_call(obs.current_revision) {
    Ok(cur) ->
      case cur != obs.revision {
        True -> ffi.set_ref(needs_rerender, True)
        False -> Nil
      }
    Error(err) -> env.fail_instance(inst, "observer:" <> obs.key, err)
  }
}

@target(javascript)
fn attach_observer(
  env: ObserverEnv(h),
  inst: Instance(h),
  obs: ObserverData,
  needs_rerender: Ref(Bool),
) -> Nil {
  let entry =
    ActiveObserver(
      key: obs.key,
      active: ffi.new_ref(True),
      attaching: ffi.new_ref(True),
      attached: ffi.new_ref(False),
      rendered_revision: ffi.new_ref(obs.revision),
      current_revision: ffi.new_ref(obs.current_revision),
      unsubscribe: ffi.new_ref(None),
    )
  let notify = fn() {
    case
      !ffi.get_ref(entry.active)
      || ffi.get_ref(entry.attaching)
      || instance.is_disposed_or_failed(inst)
      || instance.is_parked(inst)
      || ffi.get_ref(env.tree_disposed)
    {
      True -> Nil
      False ->
        case ffi.try_call(ffi.get_ref(entry.current_revision)) {
          Ok(cur) ->
            case cur != ffi.get_ref(entry.rendered_revision) {
              True -> env.mark_dirty_and_schedule(inst)
              False -> Nil
            }
          Error(err) -> env.fail_instance(inst, "observer:" <> obs.key, err)
        }
    }
  }
  case ffi.try_call1(obs.subscribe, notify) {
    Error(err) -> {
      ffi.set_ref(entry.active, False)
      ffi.set_ref(entry.attaching, False)
      env.fail_instance(inst, "observer:" <> obs.key, err)
    }
    Ok(unsub) -> {
      ffi.set_ref(entry.attaching, False)
      case
        instance.is_disposed_or_failed(inst)
        || instance.is_parked(inst)
        || ffi.get_ref(env.tree_disposed)
      {
        True -> {
          ffi.set_ref(entry.active, False)
          let _ = ffi.try_call(unsub)
          case
            instance.is_parked(inst)
            && !instance.is_disposed_or_failed(inst)
            && !ffi.get_ref(env.tree_disposed)
          {
            True ->
              ffi.map_set(instance.active_observers_map(inst), obs.key, entry)
            False -> Nil
          }
        }
        False -> {
          ffi.set_ref(entry.attached, True)
          ffi.set_ref(entry.unsubscribe, Some(unsub))
          ffi.map_set(instance.active_observers_map(inst), obs.key, entry)
          check_observer_drift(env, inst, obs, needs_rerender)
        }
      }
    }
  }
}

@target(javascript)
fn stop_all_observers_impl(inst: Instance(h)) -> Nil {
  instance.set_pending_observers(inst, None)
  case instance.has_active_observers(inst) {
    False -> Nil
    True -> {
      let existing = instance.active_observers_vec(inst)
      instance.clear_active_observers(inst)
      detach_observers_loop(existing, 0, ffi.vec_length(existing))
    }
  }
}

@target(javascript)
fn detach_observers_loop(vec: Vec(ActiveObserver), idx: Int, len: Int) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      detach_observer_entry(ffi.vec_get(vec, idx))
      detach_observers_loop(vec, idx + 1, len)
    }
  }
}

@target(javascript)
fn park_observers_impl(inst: Instance(h)) -> Nil {
  case instance.has_active_observers(inst) {
    True -> {
      let existing = instance.active_observers_vec(inst)
      detach_observers_loop(existing, 0, ffi.vec_length(existing))
    }
    False -> Nil
  }
  let pending_opt: Option(List(ObserverData)) = instance.pending_observers(inst)
  case pending_opt {
    None -> Nil
    Some(pending) -> {
      instance.set_pending_observers(inst, None)
      let desired: MutMap(String, ObserverData) = ffi.map_new()
      let order: Vec(String) = ffi.vec_new()
      collect_desired_observers(pending, desired, order)
      instance.clear_active_observers(inst)
      store_detached_observers(inst, order, 0, ffi.vec_length(order), desired)
    }
  }
}

@target(javascript)
fn unpark_observers_impl(
  env: ObserverEnv(h),
  inst: Instance(h),
  fresh_list: List(ObserverData),
) -> Nil {
  case instance.is_disposed_or_failed(inst) || ffi.get_ref(env.tree_disposed) {
    True -> Nil
    False -> {
      let desired: MutMap(String, ObserverData) = ffi.map_new()
      let order: Vec(String) = ffi.vec_new()
      collect_desired_observers(fresh_list, desired, order)
      let desired_len = ffi.vec_length(order)

      let prev_count = case instance.has_active_observers(inst) {
        True -> ffi.vec_length(instance.active_observers_vec(inst))
        False -> 0
      }

      let drifted = case prev_count != desired_len {
        True -> True
        False ->
          check_unpark_drift_loop(env, inst, order, 0, desired_len, desired)
      }

      case instance.is_disposed_or_failed(inst) {
        True -> Nil
        False ->
          case drifted {
            True -> env.mark_dirty_and_schedule(inst)
            False -> env.schedule_reconcile(inst, fresh_list)
          }
      }
    }
  }
}

@target(javascript)
fn check_unpark_drift_loop(
  env: ObserverEnv(h),
  inst: Instance(h),
  order: Vec(String),
  idx: Int,
  len: Int,
  desired: MutMap(String, ObserverData),
) -> Bool {
  case idx >= len {
    True -> False
    False -> {
      let k = ffi.vec_get(order, idx)
      case ffi.map_get(desired, k) {
        None -> check_unpark_drift_loop(env, inst, order, idx + 1, len, desired)
        Some(obs) -> {
          let prev_opt: Option(ActiveObserver) =
            instance.get_active_observer(inst, k)
          case prev_opt {
            None -> True
            Some(prev) -> {
              let saved_rev = ffi.get_ref(prev.rendered_revision)
              case obs.revision != saved_rev {
                True -> True
                False ->
                  case ffi.try_call(obs.current_revision) {
                    Ok(cur) ->
                      case cur != saved_rev {
                        True -> True
                        False ->
                          check_unpark_drift_loop(
                            env,
                            inst,
                            order,
                            idx + 1,
                            len,
                            desired,
                          )
                      }
                    Error(err) -> {
                      env.fail_instance(inst, "observer:" <> obs.key, err)
                      False
                    }
                  }
              }
            }
          }
        }
      }
    }
  }
}

@internal
pub type JsOnlyTarget
