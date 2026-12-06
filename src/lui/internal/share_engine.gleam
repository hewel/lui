import gleam/option.{type Option, None, Some}
import lui/internal/ffi.{
  type Erased, type MutMap, type MutSet, type Ref, type Vec,
}

const f_disposed = 32

const f_failed = 8192

const eq_true = Ok(True)

const eq_false = Ok(False)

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

@external(javascript, "../../lui_ffi.mjs", "inst_map_or_new")
fn inst_map_or_new(inst: inst, field: String) -> MutMap(String, a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_get")
fn inst_map_get(inst: inst, field: String, key: String) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_vec_or_new")
fn inst_vec_or_new(inst: inst, field: String) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "inst_coll_values_vec")
fn inst_coll_values_vec(inst: inst, field: String) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "inst_clear_coll")
fn inst_clear_coll(inst: inst, field: String) -> Nil

/// Internal unpacked share channel descriptor (avoids cycle with `lui/component`).
pub type ShareSpecData {
  ShareSpecData(
    key_id: String,
    compute: fn(Erased, Erased) -> Erased,
    receive: Option(fn(Erased) -> Option(Erased)),
    value_equal: Option(fn(Erased, Erased) -> Bool),
  )
}

/// Internal unpacked read descriptor.
pub type ReadSpecData {
  ReadSpecData(
    key_id: String,
    optional: Bool,
    on_change: Option(fn(Erased) -> Option(Erased)),
  )
}

pub type SharedChannel(inst) {
  SharedChannel(
    spec: ShareSpecData,
    value: Ref(Erased),
    readers: MutSet(ReaderReg(inst)),
  )
}

pub type ReaderReg(inst) {
  ReaderReg(reader: inst, spec: ReadSpecData)
}

pub type ReadBinding(inst) {
  ReadBinding(channel: SharedChannel(inst), reg: ReaderReg(inst))
}

pub type ShareEnv(inst) {
  ShareEnv(
    mark_dirty: fn(inst) -> Nil,
    push_on_change: fn(inst, fn(Erased) -> Option(Erased), Erased) -> Nil,
    send_erased: fn(inst, Erased) -> Nil,
    fail_instance: fn(inst, String, String) -> Nil,
    report_error: fn(String, String, String) -> Nil,
    log_shared_updated: fn(inst, String) -> Nil,
  )
}

/// Register the shared-state engine (called lazily by `*_with_shares*`, `*_with_read*`, `step.send`).
pub fn register() -> Nil {
  ffi.register_share_engine(
    ffi.unsafe_coerce(init_shares_impl),
    ffi.unsafe_coerce(bind_reads_impl),
    ffi.unsafe_coerce(unbind_reads_impl),
    ffi.unsafe_coerce(read_shared_for_impl),
    ffi.unsafe_coerce(sync_shares_impl),
    ffi.unsafe_coerce(deliver_owner_send_impl),
  )
}

fn init_shares_impl(
  inst: inst,
  shares: List(Erased),
  unpack: fn(Erased) -> ShareSpecData,
  model: Erased,
  props: Erased,
) -> Result(Nil, String) {
  case shares {
    [] -> Ok(Nil)
    [raw, ..rest] -> {
      let spec = unpack(raw)
      case ffi.try_call2(spec.compute, model, props) {
        Error(err) -> Error(err)
        Ok(val) -> {
          let ch =
            SharedChannel(
              spec: spec,
              value: ffi.new_ref(val),
              readers: ffi.set_new(),
            )
          ffi.map_set(inst_map_or_new(inst, "sharedChannels"), spec.key_id, ch)
          init_shares_impl(inst, rest, unpack, model, props)
        }
      }
    }
  }
}

fn bind_reads_impl(
  inst: inst,
  reads: List(Erased),
  unpack: fn(Erased) -> ReadSpecData,
) -> Result(Nil, String) {
  case reads {
    [] -> Ok(Nil)
    [raw, ..rest] -> {
      let spec = unpack(raw)
      case find_shared_owner(inst_parent(inst), spec.key_id) {
        Some(#(_owner, ch)) -> {
          let reg = ReaderReg(reader: inst, spec: spec)
          ffi.set_add(ch.readers, reg)
          ffi.vec_push(
            inst_vec_or_new(inst, "readBindings"),
            ReadBinding(channel: ch, reg: reg),
          )
          bind_reads_impl(inst, rest, unpack)
        }
        None ->
          case spec.optional {
            True -> bind_reads_impl(inst, rest, unpack)
            False ->
              Error(
                "Missing required shared state owner for key: " <> spec.key_id,
              )
          }
      }
    }
  }
}

fn unbind_reads_impl(inst: inst) -> Nil {
  let bindings = inst_coll_values_vec(inst, "readBindings")
  unbind_reads_loop(bindings, 0, ffi.vec_length(bindings))
  inst_clear_coll(inst, "readBindings")
}

fn unbind_reads_loop(vec: Vec(ReadBinding(inst)), idx: Int, len: Int) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let b = ffi.vec_get(vec, idx)
      let _ = ffi.set_delete(b.channel.readers, b.reg)
      unbind_reads_loop(vec, idx + 1, len)
    }
  }
}

fn find_shared_owner(
  cursor: Option(inst),
  key_id: String,
) -> Option(#(inst, SharedChannel(inst))) {
  case cursor {
    None -> None
    Some(anc) ->
      case inst_flag(anc, f_disposed) {
        True -> find_shared_owner(inst_parent(anc), key_id)
        False -> {
          let ch_opt: Option(SharedChannel(inst)) =
            inst_map_get(anc, "sharedChannels", key_id)
          case ch_opt {
            Some(ch) -> Some(#(anc, ch))
            None -> find_shared_owner(inst_parent(anc), key_id)
          }
        }
      }
  }
}

fn read_bound_channel(
  bindings: Vec(ReadBinding(inst)),
  idx: Int,
  len: Int,
  key_id: String,
) -> Option(Erased) {
  case idx >= len {
    True -> None
    False -> {
      let b = ffi.vec_get(bindings, idx)
      case b.channel.spec.key_id == key_id {
        True -> Some(ffi.get_ref(b.channel.value))
        False -> read_bound_channel(bindings, idx + 1, len, key_id)
      }
    }
  }
}

fn find_shared_owner_value(
  cursor: Option(inst),
  key_id: String,
) -> Option(Erased) {
  case cursor {
    None -> None
    Some(anc) ->
      case inst_flag(anc, f_disposed) {
        True -> find_shared_owner_value(inst_parent(anc), key_id)
        False -> {
          let ch_opt: Option(SharedChannel(inst)) =
            inst_map_get(anc, "sharedChannels", key_id)
          case ch_opt {
            Some(ch) -> Some(ffi.get_ref(ch.value))
            None -> find_shared_owner_value(inst_parent(anc), key_id)
          }
        }
      }
  }
}

fn read_shared_for_impl(inst: inst, key_id: String) -> Option(Erased) {
  let bindings = inst_coll_values_vec(inst, "readBindings")
  let len = ffi.vec_length(bindings)
  case len > 0 {
    True ->
      case read_bound_channel(bindings, 0, len, key_id) {
        Some(_) as found -> found
        None -> find_shared_owner_value(inst_parent(inst), key_id)
      }
    False -> find_shared_owner_value(inst_parent(inst), key_id)
  }
}

fn sync_shares_impl(env: ShareEnv(inst), inst: inst) -> Nil {
  let channels = inst_coll_values_vec(inst, "sharedChannels")
  let model = inst_model(inst)
  let props = inst_props(inst)
  sync_shares_loop(
    env,
    inst,
    channels,
    0,
    ffi.vec_length(channels),
    model,
    props,
  )
}

fn sync_shares_loop(
  env: ShareEnv(inst),
  inst: inst,
  channels: Vec(SharedChannel(inst)),
  idx: Int,
  len: Int,
  model: Erased,
  props: Erased,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let ch = ffi.vec_get(channels, idx)
      case ffi.try_call2(ch.spec.compute, model, props) {
        Error(err) -> env.fail_instance(inst, "shares", err)
        Ok(next_val) -> {
          let old_val = ffi.get_ref(ch.value)
          let same_res = case ffi.identical_erased(old_val, next_val) {
            True -> eq_true
            False ->
              case ch.spec.value_equal {
                Some(eq) -> ffi.try_call2(eq, old_val, next_val)
                None ->
                  case old_val == next_val {
                    True -> eq_true
                    False -> eq_false
                  }
              }
          }
          case same_res {
            Error(err) -> env.fail_instance(inst, "shares_equal", err)
            Ok(True) -> Nil
            Ok(False) -> {
              ffi.set_ref(ch.value, next_val)
              env.log_shared_updated(inst, ch.spec.key_id)
              case ffi.set_size(ch.readers) > 0 {
                True -> {
                  let readers = ffi.set_to_vec(ch.readers)
                  notify_readers_loop(
                    env,
                    readers,
                    0,
                    ffi.vec_length(readers),
                    next_val,
                  )
                }
                False -> Nil
              }
            }
          }
          case inst_flag(inst, f_disposed) || inst_flag(inst, f_failed) {
            True -> Nil
            False ->
              sync_shares_loop(env, inst, channels, idx + 1, len, model, props)
          }
        }
      }
    }
  }
}

fn notify_readers_loop(
  env: ShareEnv(inst),
  readers: Vec(ReaderReg(inst)),
  idx: Int,
  len: Int,
  next_val: Erased,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let reg = ffi.vec_get(readers, idx)
      case
        inst_flag(reg.reader, f_disposed) || inst_flag(reg.reader, f_failed)
      {
        True -> Nil
        False -> {
          env.mark_dirty(reg.reader)
          case reg.spec.on_change {
            Some(on_ch) -> env.push_on_change(reg.reader, on_ch, next_val)
            None -> Nil
          }
        }
      }
      notify_readers_loop(env, readers, idx + 1, len, next_val)
    }
  }
}

fn deliver_owner_send_impl(
  env: ShareEnv(inst),
  inst: inst,
  key_id: String,
  message: Erased,
) -> Nil {
  let target = case find_shared_owner(inst_parent(inst), key_id) {
    Some(found) -> Some(found)
    None -> {
      let ch_opt: Option(SharedChannel(inst)) =
        inst_map_get(inst, "sharedChannels", key_id)
      case ch_opt {
        Some(ch) -> Some(#(inst, ch))
        None -> None
      }
    }
  }
  case target {
    None ->
      env.report_error(
        inst_path(inst),
        "owner_send",
        "No enclosing shared owner for key: " <> key_id,
      )
    Some(#(owner, ch)) ->
      case ch.spec.receive {
        None ->
          env.report_error(
            inst_path(inst),
            "owner_send",
            "Shared channel is read-only: " <> key_id,
          )
        Some(receive_fn) ->
          case ffi.try_call1(receive_fn, message) {
            Ok(Some(owner_msg)) -> env.send_erased(owner, owner_msg)
            Ok(None) -> Nil
            Error(err) -> env.fail_instance(owner, "shares_receive", err)
          }
      }
  }
}
