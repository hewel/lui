import gleam/list
import gleam/option.{type Option, None, Some}
import lui/command.{
  type Command, Batch, Concurrent, Interrupt, Invalidate, Normal, OnCommit,
  OnWork, Queue, StreamTask, Switch, Task,
}
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}

const f_disposed = 32

@external(javascript, "../../lui_ffi.mjs", "inst_path")
fn inst_path(inst: inst) -> String

@external(javascript, "../../lui_ffi.mjs", "inst_flag")
fn inst_flag(inst: inst, mask: Int) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_extra_has")
fn inst_extra_has(inst: inst, field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_has_coll")
fn inst_has_coll(inst: inst, field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_map_or_new")
fn inst_map_or_new(inst: inst, field: String) -> MutMap(String, a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_get")
fn inst_map_get(inst: inst, field: String, key: String) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_coll_values_vec")
fn inst_coll_values_vec(inst: inst, field: String) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "inst_clear_coll")
fn inst_clear_coll(inst: inst, field: String) -> Nil

pub type ActiveCmd {
  ActiveCmd(
    id: Int,
    settled: Ref(Bool),
    cancelled: Ref(Bool),
    cancel: Ref(fn() -> Nil),
  )
}

pub type QueuedCmd {
  QueuedCmd(cmd: Command(Erased))
}

pub type CmdSlot {
  CmdSlot(
    name: String,
    group: Option(String),
    active: Vec(ActiveCmd),
    queued: Vec(QueuedCmd),
  )
}

pub type CmdEnv(inst) {
  CmdEnv(
    is_server: Bool,
    tree_disposed: Ref(Bool),
    log_enabled: Bool,
    on_invalidate: Option(fn(List(String)) -> Nil),
    starts: Vec(fn() -> Nil),
    work: Vec(fn() -> Nil),
    committed: Vec(fn() -> Nil),
    add_cmd_inst: fn(inst) -> Nil,
    mark_dirty_and_schedule: fn(inst) -> Nil,
    send_erased: fn(inst, Erased) -> Nil,
    fail_instance: fn(inst, String, String) -> Nil,
    log_started: fn(inst, String) -> Nil,
    log_completed: fn(inst, String) -> Nil,
    log_interrupted: fn(inst, String) -> Nil,
  )
}

/// Register the command execution engine (called lazily by `step.run` / `step.run_all`).
pub fn register() -> Nil {
  ffi.register_cmd_engine(
    ffi.unsafe_coerce(enqueue_command_impl),
    ffi.unsafe_coerce(cancel_all_commands_impl),
    ffi.unsafe_coerce(is_running_cmd_impl),
    ffi.unsafe_coerce(collect_pending_from_insts_impl),
  )
}

fn cmd_slot_key(name: String, group: Option(String)) -> String {
  case group {
    None -> name
    Some(g) -> name <> "\u{0000}" <> g
  }
}

fn mode_group(mode: command.RunMode) -> Option(String) {
  case mode {
    Concurrent -> None
    Queue(g) -> Some(g)
    Switch(g) -> Some(g)
  }
}

fn get_or_create_cmd_slot(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  group: Option(String),
) -> CmdSlot {
  let k = cmd_slot_key(name, group)
  let slot_opt: Option(CmdSlot) = inst_map_get(inst, "runningCmds", k)
  case slot_opt {
    Some(slot) -> slot
    None -> {
      let slot =
        CmdSlot(
          name: name,
          group: group,
          active: ffi.vec_new(),
          queued: ffi.vec_new(),
        )
      ffi.map_set(inst_map_or_new(inst, "runningCmds"), k, slot)
      env.add_cmd_inst(inst)
      slot
    }
  }
}

fn enqueue_command_impl(
  env: CmdEnv(inst),
  inst: inst,
  cmd: Command(Erased),
) -> Nil {
  case env.is_server {
    True -> Nil
    False ->
      case cmd {
        command.None -> Nil
        Batch(items) ->
          list.each(items, fn(c) { enqueue_command_impl(env, inst, c) })
        Interrupt(name, group) -> interrupt_commands(env, inst, name, group)
        Invalidate(keys) ->
          case env.on_invalidate {
            Some(cb) -> cb(keys)
            None -> Nil
          }
        Task(_, _, timing, _, _, _, _) -> {
          let thunk = fn() { start_or_queue_cmd(env, inst, cmd) }
          case timing {
            Normal -> ffi.vec_push(env.starts, thunk)
            OnWork -> ffi.vec_push(env.work, thunk)
            OnCommit -> ffi.vec_push(env.committed, thunk)
          }
        }
        StreamTask(_, _, _, _) -> {
          let thunk = fn() { start_or_queue_cmd(env, inst, cmd) }
          ffi.vec_push(env.starts, thunk)
        }
      }
  }
}

fn start_or_queue_cmd(
  env: CmdEnv(inst),
  inst: inst,
  cmd: Command(Erased),
) -> Nil {
  case
    ffi.get_ref(env.tree_disposed)
    || inst_flag(inst, f_disposed)
    || inst_extra_has(inst, "failed")
  {
    True -> Nil
    False ->
      case cmd {
        Task(name, mode, _, _, _, _, _) ->
          dispatch_cmd_by_mode(env, inst, name, mode, cmd)
        StreamTask(name, mode, _, _) ->
          dispatch_cmd_by_mode(env, inst, name, mode, cmd)
        _ -> Nil
      }
  }
}

fn dispatch_cmd_by_mode(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  mode: command.RunMode,
  cmd: Command(Erased),
) -> Nil {
  let group = mode_group(mode)
  let slot = get_or_create_cmd_slot(env, inst, name, group)
  case mode {
    Concurrent -> execute_cmd_in_slot(env, inst, slot, cmd)
    Queue(_) ->
      case ffi.vec_length(slot.active) == 0 {
        True -> execute_cmd_in_slot(env, inst, slot, cmd)
        False -> {
          ffi.vec_push(slot.queued, QueuedCmd(cmd: cmd))
          env.mark_dirty_and_schedule(inst)
        }
      }
    Switch(_) -> {
      let _ = cancel_slot_runs(env, inst, slot)
      execute_cmd_in_slot(env, inst, slot, cmd)
    }
  }
}

fn execute_cmd_in_slot(
  env: CmdEnv(inst),
  inst: inst,
  slot: CmdSlot,
  cmd: Command(Erased),
) -> Nil {
  let run_id = ffi.next_uid()
  let settled = ffi.new_ref(False)
  let cancelled = ffi.new_ref(False)
  let cancel_ref = ffi.new_ref(fn() { Nil })
  let active =
    ActiveCmd(
      id: run_id,
      settled: settled,
      cancelled: cancelled,
      cancel: cancel_ref,
    )
  ffi.vec_push(slot.active, active)
  env.log_started(inst, slot.name)
  env.mark_dirty_and_schedule(inst)

  let is_inactive = fn() {
    ffi.get_ref(settled)
    || ffi.get_ref(cancelled)
    || inst_flag(inst, f_disposed)
    || ffi.get_ref(env.tree_disposed)
  }

  let make_fail = fn(name: String) {
    fn(reason: String) {
      case is_inactive() {
        True -> Nil
        False -> {
          ffi.set_ref(settled, True)
          remove_active_cmd(slot, run_id)
          start_next_queued(env, inst, slot)
          env.fail_instance(inst, "command:" <> name, reason)
        }
      }
    }
  }

  let attach_cancel = fn(
    res: Result(fn() -> Nil, String),
    on_fail: fn(String) -> Nil,
  ) {
    case res {
      Ok(cancel_fn) ->
        case ffi.get_ref(cancelled) {
          True -> {
            let _ = ffi.try_call(cancel_fn)
            Nil
          }
          False ->
            case ffi.get_ref(settled) {
              True -> Nil
              False -> ffi.set_ref(cancel_ref, cancel_fn)
            }
        }
      Error(err) -> on_fail(err)
    }
  }

  case cmd {
    Task(name, _, _, silent, _, invalidate_keys, run) -> {
      let on_resolve = fn(opt_msg: Option(Erased)) {
        case is_inactive() {
          True -> Nil
          False -> {
            ffi.set_ref(settled, True)
            remove_active_cmd(slot, run_id)
            env.log_completed(inst, name)
            case invalidate_keys, env.on_invalidate {
              [_, ..], Some(cb) -> cb(invalidate_keys)
              _, _ -> Nil
            }
            start_next_queued(env, inst, slot)
            case !silent, opt_msg {
              True, Some(msg) -> env.send_erased(inst, msg)
              _, _ -> env.mark_dirty_and_schedule(inst)
            }
          }
        }
      }
      let on_fail = make_fail(name)
      attach_cancel(ffi.try_call2(run, on_resolve, on_fail), on_fail)
    }

    StreamTask(name, _, silent, run) -> {
      let on_emit_msg = fn(opt_msg: Option(Erased)) {
        case is_inactive() {
          True -> Nil
          False ->
            case !silent, opt_msg {
              True, Some(msg) -> env.send_erased(inst, msg)
              _, _ -> Nil
            }
        }
      }
      let on_done = fn() {
        case is_inactive() {
          True -> Nil
          False -> {
            ffi.set_ref(settled, True)
            remove_active_cmd(slot, run_id)
            env.log_completed(inst, name)
            start_next_queued(env, inst, slot)
            env.mark_dirty_and_schedule(inst)
          }
        }
      }
      let on_fail = make_fail(name)
      attach_cancel(ffi.try_call3(run, on_emit_msg, on_done, on_fail), on_fail)
    }

    _ -> Nil
  }
}

fn remove_active_cmd(slot: CmdSlot, run_id: Int) -> Nil {
  let len = ffi.vec_length(slot.active)
  let kept = ffi.vec_new()
  copy_except_id(slot.active, 0, len, run_id, kept)
  ffi.vec_clear(slot.active)
  push_all_vec(kept, 0, ffi.vec_length(kept), slot.active)
}

fn copy_except_id(
  src: Vec(ActiveCmd),
  idx: Int,
  len: Int,
  skip_id: Int,
  dst: Vec(ActiveCmd),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let item = ffi.vec_get(src, idx)
      case item.id == skip_id {
        True -> Nil
        False -> ffi.vec_push(dst, item)
      }
      copy_except_id(src, idx + 1, len, skip_id, dst)
    }
  }
}

fn push_all_vec(src: Vec(a), idx: Int, len: Int, dst: Vec(a)) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      ffi.vec_push(dst, ffi.vec_get(src, idx))
      push_all_vec(src, idx + 1, len, dst)
    }
  }
}

fn start_next_queued(env: CmdEnv(inst), inst: inst, slot: CmdSlot) -> Nil {
  let qlen = ffi.vec_length(slot.queued)
  case
    qlen == 0 || inst_flag(inst, f_disposed) || ffi.get_ref(env.tree_disposed)
  {
    True -> Nil
    False -> {
      let first = ffi.vec_get(slot.queued, 0)
      let rest = ffi.vec_slice(slot.queued, 1, qlen)
      ffi.vec_clear(slot.queued)
      push_all_vec(rest, 0, ffi.vec_length(rest), slot.queued)
      execute_cmd_in_slot(env, inst, slot, first.cmd)
    }
  }
}

fn cancel_slot_runs(env: CmdEnv(inst), inst: inst, slot: CmdSlot) -> Bool {
  let active_copy = ffi.vec_copy(slot.active)
  let active_len = ffi.vec_length(active_copy)
  let queued_len = ffi.vec_length(slot.queued)
  ffi.vec_clear(slot.active)
  ffi.vec_clear(slot.queued)
  cancel_active_vec(env, inst, slot.name, active_copy, 0, active_len)
  log_queued_interrupts(env, inst, slot.name, 0, queued_len)
  active_len > 0 || queued_len > 0
}

fn cancel_active_vec(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  vec: Vec(ActiveCmd),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let item = ffi.vec_get(vec, idx)
      ffi.set_ref(item.cancelled, True)
      ffi.set_ref(item.settled, True)
      let _ = ffi.try_call(ffi.get_ref(item.cancel))
      env.log_interrupted(inst, name)
      cancel_active_vec(env, inst, name, vec, idx + 1, len)
    }
  }
}

fn log_queued_interrupts(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  idx: Int,
  count: Int,
) -> Nil {
  case !env.log_enabled || idx >= count {
    True -> Nil
    False -> {
      env.log_interrupted(inst, name)
      log_queued_interrupts(env, inst, name, idx + 1, count)
    }
  }
}

fn interrupt_commands(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  group: Option(String),
) -> Nil {
  case inst_has_coll(inst, "runningCmds") {
    False -> Nil
    True -> {
      let did_interrupt = case group {
        Some(_) -> {
          let slot_opt: Option(CmdSlot) =
            inst_map_get(inst, "runningCmds", cmd_slot_key(name, group))
          case slot_opt {
            None -> False
            Some(slot) -> cancel_slot_runs(env, inst, slot)
          }
        }
        None -> {
          let slots = inst_coll_values_vec(inst, "runningCmds")
          interrupt_matching_slots(
            env,
            inst,
            name,
            slots,
            0,
            ffi.vec_length(slots),
            False,
          )
        }
      }
      case did_interrupt {
        True -> env.mark_dirty_and_schedule(inst)
        False -> Nil
      }
    }
  }
}

fn interrupt_matching_slots(
  env: CmdEnv(inst),
  inst: inst,
  name: String,
  slots: Vec(CmdSlot),
  idx: Int,
  len: Int,
  any_cancelled: Bool,
) -> Bool {
  case idx >= len {
    True -> any_cancelled
    False -> {
      let slot = ffi.vec_get(slots, idx)
      let did = case slot.name == name {
        True -> cancel_slot_runs(env, inst, slot)
        False -> False
      }
      interrupt_matching_slots(
        env,
        inst,
        name,
        slots,
        idx + 1,
        len,
        any_cancelled || did,
      )
    }
  }
}

fn cancel_all_commands_impl(env: CmdEnv(inst), inst: inst) -> Nil {
  case inst_has_coll(inst, "runningCmds") {
    False -> Nil
    True -> {
      let slots = inst_coll_values_vec(inst, "runningCmds")
      inst_clear_coll(inst, "runningCmds")
      cancel_all_slots_loop(env, inst, slots, 0, ffi.vec_length(slots))
    }
  }
}

fn cancel_all_slots_loop(
  env: CmdEnv(inst),
  inst: inst,
  slots: Vec(CmdSlot),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let _ = cancel_slot_runs(env, inst, ffi.vec_get(slots, idx))
      cancel_all_slots_loop(env, inst, slots, idx + 1, len)
    }
  }
}

fn is_running_cmd_impl(
  inst: inst,
  cmd_name: String,
  group_opt: Option(String),
) -> Bool {
  case inst_has_coll(inst, "runningCmds") {
    False -> False
    True ->
      case group_opt {
        Some(_) -> {
          let slot_opt: Option(CmdSlot) =
            inst_map_get(inst, "runningCmds", cmd_slot_key(cmd_name, group_opt))
          case slot_opt {
            None -> False
            Some(slot) ->
              ffi.vec_length(slot.active) > 0 || ffi.vec_length(slot.queued) > 0
          }
        }
        None -> {
          let slots = inst_coll_values_vec(inst, "runningCmds")
          any_slot_running(slots, 0, ffi.vec_length(slots), cmd_name)
        }
      }
  }
}

fn any_slot_running(
  slots: Vec(CmdSlot),
  idx: Int,
  len: Int,
  cmd_name: String,
) -> Bool {
  case idx >= len {
    True -> False
    False -> {
      let slot = ffi.vec_get(slots, idx)
      case
        slot.name == cmd_name
        && {
          ffi.vec_length(slot.active) > 0 || ffi.vec_length(slot.queued) > 0
        }
      {
        True -> True
        False -> any_slot_running(slots, idx + 1, len, cmd_name)
      }
    }
  }
}

fn collect_pending_from_insts_impl(
  insts: Vec(inst),
  out: Vec(info),
  make_info: fn(String, String, Option(String), String) -> info,
) -> Nil {
  collect_pending_loop(insts, 0, ffi.vec_length(insts), out, make_info)
}

fn collect_pending_loop(
  insts: Vec(inst),
  idx: Int,
  len: Int,
  out: Vec(info),
  make_info: fn(String, String, Option(String), String) -> info,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(insts, idx)
      case inst_flag(inst, f_disposed) || !inst_has_coll(inst, "runningCmds") {
        True -> Nil
        False -> {
          let slots = inst_coll_values_vec(inst, "runningCmds")
          collect_pending_slots(
            inst_path(inst),
            slots,
            0,
            ffi.vec_length(slots),
            out,
            make_info,
          )
        }
      }
      collect_pending_loop(insts, idx + 1, len, out, make_info)
    }
  }
}

fn collect_pending_slots(
  path: String,
  slots: Vec(CmdSlot),
  idx: Int,
  len: Int,
  out: Vec(info),
  make_info: fn(String, String, Option(String), String) -> info,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let slot = ffi.vec_get(slots, idx)
      push_pending_n(
        out,
        path,
        slot.name,
        slot.group,
        "running",
        0,
        ffi.vec_length(slot.active),
        make_info,
      )
      push_pending_n(
        out,
        path,
        slot.name,
        slot.group,
        "queued",
        0,
        ffi.vec_length(slot.queued),
        make_info,
      )
      collect_pending_slots(path, slots, idx + 1, len, out, make_info)
    }
  }
}

fn push_pending_n(
  out: Vec(info),
  path: String,
  name: String,
  group: Option(String),
  status: String,
  idx: Int,
  count: Int,
  make_info: fn(String, String, Option(String), String) -> info,
) -> Nil {
  case idx >= count {
    True -> Nil
    False -> {
      ffi.vec_push(out, make_info(path, name, group, status))
      push_pending_n(out, path, name, group, status, idx + 1, count, make_info)
    }
  }
}
