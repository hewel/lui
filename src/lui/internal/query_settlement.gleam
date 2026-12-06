import gleam/list
import gleam/option.{type Option, None, Some}
import lui/internal/ffi.{type Ref}

pub opaque type Slot(t) {
  Slot(run: Ref(Option(Run(t))))
}

pub opaque type Run(t) {
  Run(id: Int, status: Ref(Status), waiters: Ref(List(Waiter(t))))
}

type Status {
  Launching
  Running(cancel: fn() -> Nil)
  Settled
  Cancelled
}

type Waiter(t) {
  Waiter(id: Int, on_done: fn(t) -> Nil, on_cancel: fn() -> Nil)
}

pub fn new_slot() -> Slot(t) {
  Slot(ffi.new_ref(None))
}

pub fn current(slot: Slot(t)) -> Option(Run(t)) {
  ffi.get_ref(slot.run)
}

/// Installs a run. Callers replacing one should detach it before committing cache state.
pub fn begin(slot: Slot(t)) -> Run(t) {
  let cancel = detach(slot)
  let run = Run(ffi.next_uid(), ffi.new_ref(Launching), ffi.new_ref([]))
  ffi.set_ref(slot.run, Some(run))
  cancel()
  run
}

pub fn active(slot: Slot(t), run: Run(t)) -> Bool {
  case current(slot) {
    Some(current_run) -> current_run.id == run.id
    None -> False
  }
}

pub fn join(
  slot: Slot(t),
  run: Run(t),
  on_done: fn(t) -> Nil,
  on_cancel: fn() -> Nil,
  on_detach: fn() -> Nil,
) -> fn() -> Nil {
  case active(slot, run) {
    False -> {
      guarded(on_cancel)
      noop
    }
    True -> {
      let id = ffi.next_uid()
      ffi.set_ref(run.waiters, [
        Waiter(id, on_done, on_cancel),
        ..ffi.get_ref(run.waiters)
      ])
      fn() {
        let waiters = ffi.get_ref(run.waiters)
        case list.any(waiters, fn(waiter) { waiter.id == id }) {
          False -> Nil
          True -> {
            ffi.set_ref(
              run.waiters,
              list.filter(waiters, fn(waiter) { waiter.id != id }),
            )
            guarded(on_detach)
          }
        }
      }
    }
  }
}

pub fn has_waiters(run: Run(t)) -> Bool {
  !list.is_empty(ffi.get_ref(run.waiters))
}

pub fn launch(
  slot: Slot(t),
  run: Run(t),
  start: fn(fn(t) -> Nil) -> fn() -> Nil,
  on_result: fn(t) -> Nil,
  on_start_throw: fn() -> Nil,
) -> Nil {
  case active(slot, run), ffi.get_ref(run.status) {
    True, Launching ->
      case
        ffi.try_call(fn() {
          start(fn(value) {
            case active(slot, run) {
              True -> on_result(value)
              False -> Nil
            }
          })
        })
      {
        Error(_) -> {
          case active(slot, run) {
            True -> on_start_throw()
            False -> Nil
          }
        }
        Ok(cancel) ->
          case ffi.get_ref(run.status) {
            Launching -> ffi.set_ref(run.status, Running(cancel))
            Cancelled -> guarded(cancel)
            Settled | Running(_) -> Nil
          }
      }
    False, Launching
    | True, Running(_)
    | False, Running(_)
    | _, Settled
    | _, Cancelled
    -> Nil
  }
}

pub fn finish(
  slot: Slot(t),
  run: Run(t),
  value: t,
  publish: fn() -> Nil,
) -> Nil {
  // A slot only holds nonterminal runs. Revoke it before invoking any callbacks.
  case active(slot, run) {
    False -> Nil
    True -> {
      let waiters = take_waiters(slot, run, Settled)
      ffi.try_finally(publish, fn() {
        list.each(waiters, fn(waiter) { deliver(value, waiter.on_done) })
      })
    }
  }
}

pub fn detach(slot: Slot(t)) -> fn() -> Nil {
  case current(slot) {
    None -> noop
    Some(run) -> {
      let status = ffi.get_ref(run.status)
      let waiters = take_waiters(slot, run, Cancelled)
      case status, waiters {
        Launching, [] | Settled, [] | Cancelled, [] -> noop
        Launching, [_, ..]
        | Running(_), _
        | Settled, [_, ..]
        | Cancelled, [_, ..]
        -> {
          let called = ffi.new_ref(False)
          fn() {
            case ffi.get_ref(called) {
              True -> Nil
              False -> {
                ffi.set_ref(called, True)
                case status {
                  Running(cancel) -> guarded(cancel)
                  Launching | Settled | Cancelled -> Nil
                }
                list.each(waiters, fn(waiter) { guarded(waiter.on_cancel) })
              }
            }
          }
        }
      }
    }
  }
}

pub fn warm(value: t, on_done: fn(t) -> Nil) -> fn() -> Nil {
  deliver(value, on_done)
  noop
}

fn take_waiters(slot: Slot(t), run: Run(t), status: Status) -> List(Waiter(t)) {
  let waiters = ffi.get_ref(run.waiters)
  ffi.set_ref(run.status, status)
  ffi.set_ref(slot.run, None)
  ffi.set_ref(run.waiters, [])
  list.reverse(waiters)
}

fn deliver(value: t, on_done: fn(t) -> Nil) -> Nil {
  let _ = ffi.try_call1(on_done, value)
  Nil
}

fn guarded(callback: fn() -> Nil) -> Nil {
  let _ = ffi.try_call(callback)
  Nil
}

fn noop() -> Nil {
  Nil
}
