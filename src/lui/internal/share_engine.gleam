@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{type Erased, type MutSet, type Ref, type Vec}
@target(javascript)
import lui/internal/instance.{type Instance}

@target(javascript)
const eq_true = Ok(True)

@target(javascript)
const eq_false = Ok(False)

@target(javascript)
/// Internal unpacked share channel descriptor (avoids cycle with `lui/component`).
pub type ShareSpecData {
  ShareSpecData(
    key_id: String,
    compute: fn(Erased, Erased) -> Erased,
    receive: Option(fn(Erased) -> Option(Erased)),
    value_equal: Option(fn(Erased, Erased) -> Bool),
  )
}

@target(javascript)
/// Internal unpacked read descriptor.
pub type ReadSpecData {
  ReadSpecData(
    key_id: String,
    optional: Bool,
    on_change: Option(fn(Erased) -> Option(Erased)),
  )
}

@target(javascript)
pub type SharedChannel(h) {
  SharedChannel(
    spec: ShareSpecData,
    value: Ref(Erased),
    readers: MutSet(ReaderReg(h)),
  )
}

@target(javascript)
pub type ReaderReg(h) {
  ReaderReg(reader: Instance(h), spec: ReadSpecData)
}

@target(javascript)
pub type ReadBinding(h) {
  ReadBinding(channel: SharedChannel(h), reg: ReaderReg(h))
}

@target(javascript)
pub type ShareEnv(h) {
  ShareEnv(
    mark_dirty: fn(Instance(h)) -> Nil,
    push_on_change: fn(Instance(h), fn(Erased) -> Option(Erased), Erased) -> Nil,
    send_erased: fn(Instance(h), Erased) -> Nil,
    fail_instance: fn(Instance(h), String, String) -> Nil,
    report_error: fn(String, String, String) -> Nil,
    log_shared_updated: fn(Instance(h), String) -> Nil,
  )
}

@target(javascript)
/// Register the shared-state engine (called lazily by `with_shares*`, `with_read*`, `step.send`).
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

@target(javascript)
fn init_shares_impl(
  inst: Instance(h),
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
          ffi.map_set(instance.shared_channels_map(inst), spec.key_id, ch)
          init_shares_impl(inst, rest, unpack, model, props)
        }
      }
    }
  }
}

@target(javascript)
fn bind_reads_impl(
  inst: Instance(h),
  reads: List(Erased),
  unpack: fn(Erased) -> ReadSpecData,
) -> Result(Nil, String) {
  case reads {
    [] -> Ok(Nil)
    [raw, ..rest] -> {
      let spec = unpack(raw)
      case find_shared_owner(instance.parent(inst), spec.key_id) {
        Some(#(_owner, ch)) -> {
          let reg = ReaderReg(reader: inst, spec: spec)
          ffi.set_add(ch.readers, reg)
          ffi.vec_push(
            instance.read_bindings_vec_or_new(inst),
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

@target(javascript)
fn unbind_reads_impl(inst: Instance(h)) -> Nil {
  let bindings: Vec(ReadBinding(h)) = instance.read_bindings_vec(inst)
  unbind_reads_loop(bindings, 0, ffi.vec_length(bindings))
  instance.clear_read_bindings(inst)
}

@target(javascript)
fn unbind_reads_loop(vec: Vec(ReadBinding(h)), idx: Int, len: Int) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let b = ffi.vec_get(vec, idx)
      let _ = ffi.set_delete(b.channel.readers, b.reg)
      unbind_reads_loop(vec, idx + 1, len)
    }
  }
}

@target(javascript)
fn find_shared_owner(
  cursor: Option(Instance(h)),
  key_id: String,
) -> Option(#(Instance(h), SharedChannel(h))) {
  case cursor {
    None -> None
    Some(anc) ->
      case instance.is_disposed(anc) {
        True -> find_shared_owner(instance.parent(anc), key_id)
        False -> {
          let ch_opt: Option(SharedChannel(h)) =
            instance.get_shared_channel(anc, key_id)
          case ch_opt {
            Some(ch) -> Some(#(anc, ch))
            None -> find_shared_owner(instance.parent(anc), key_id)
          }
        }
      }
  }
}

@target(javascript)
fn read_bound_channel(
  bindings: Vec(ReadBinding(h)),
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

@target(javascript)
fn find_shared_owner_value(
  cursor: Option(Instance(h)),
  key_id: String,
) -> Option(Erased) {
  case cursor {
    None -> None
    Some(anc) ->
      case instance.is_disposed(anc) {
        True -> find_shared_owner_value(instance.parent(anc), key_id)
        False -> {
          let ch_opt: Option(SharedChannel(h)) =
            instance.get_shared_channel(anc, key_id)
          case ch_opt {
            Some(ch) -> Some(ffi.get_ref(ch.value))
            None -> find_shared_owner_value(instance.parent(anc), key_id)
          }
        }
      }
  }
}

@target(javascript)
fn read_shared_for_impl(inst: Instance(h), key_id: String) -> Option(Erased) {
  let bindings: Vec(ReadBinding(h)) = instance.read_bindings_vec(inst)
  let len = ffi.vec_length(bindings)
  case len > 0 {
    True ->
      case read_bound_channel(bindings, 0, len, key_id) {
        Some(_) as found -> found
        None -> find_shared_owner_value(instance.parent(inst), key_id)
      }
    False -> find_shared_owner_value(instance.parent(inst), key_id)
  }
}

@target(javascript)
fn sync_shares_impl(env: ShareEnv(h), inst: Instance(h)) -> Nil {
  let channels: Vec(SharedChannel(h)) = instance.shared_channels_vec(inst)
  let model = instance.model(inst)
  let props = instance.props(inst)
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

@target(javascript)
fn sync_shares_loop(
  env: ShareEnv(h),
  inst: Instance(h),
  channels: Vec(SharedChannel(h)),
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
          let same_res = case ffi.identical(old_val, next_val) {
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
          case instance.is_disposed_or_failed(inst) {
            True -> Nil
            False ->
              sync_shares_loop(env, inst, channels, idx + 1, len, model, props)
          }
        }
      }
    }
  }
}

@target(javascript)
fn notify_readers_loop(
  env: ShareEnv(h),
  readers: Vec(ReaderReg(h)),
  idx: Int,
  len: Int,
  next_val: Erased,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let reg = ffi.vec_get(readers, idx)
      case instance.is_disposed_or_failed(reg.reader) {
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

@target(javascript)
fn deliver_owner_send_impl(
  env: ShareEnv(h),
  inst: Instance(h),
  key_id: String,
  message: Erased,
) -> Nil {
  let target = case find_shared_owner(instance.parent(inst), key_id) {
    Some(found) -> Some(found)
    None -> {
      let ch_opt: Option(SharedChannel(h)) =
        instance.get_shared_channel(inst, key_id)
      case ch_opt {
        Some(ch) -> Some(#(inst, ch))
        None -> None
      }
    }
  }
  case target {
    None ->
      env.report_error(
        instance.path(inst),
        "owner_send",
        "No enclosing shared owner for key: " <> key_id,
      )
    Some(#(owner, ch)) ->
      case ch.spec.receive {
        None ->
          env.report_error(
            instance.path(inst),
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

@internal
pub type JsOnlyTarget
