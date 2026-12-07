@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/result
@target(javascript)
import lui/internal/ffi.{type Ref}

pub type Stamp =
  #(String, String, Int)

@target(javascript)
pub type ObservedEntry =
  #(String, Option(Stamp))

pub type ManagedEntry =
  #(String, Stamp)

@target(javascript)
pub type NativeHistoryOps {
  NativeHistoryOps(
    open: fn() -> Result(ManagedEntry, String),
    current: fn() -> Result(ObservedEntry, String),
    push: fn(String) -> Result(ManagedEntry, String),
    replace: fn(String) -> Result(ManagedEntry, String),
    go: fn(Int) -> Result(Nil, String),
    listen: fn(fn(ObservedEntry) -> Nil) -> Result(fn() -> Nil, String),
  )
}

@target(javascript)
pub type Driver {
  Driver(
    open: fn() -> Result(ManagedEntry, String),
    current: fn() -> Result(ObservedEntry, String),
    push: fn(String) -> Result(ManagedEntry, String),
    replace: fn(String) -> Result(ManagedEntry, String),
    request_go: fn(Int) -> Result(Nil, String),
    listen: fn(fn(ObservedEntry) -> Bool) -> Result(fn() -> Nil, String),
  )
}

@target(javascript)
type Phase {
  Idle
  HandlingPop
  Compensating(expected: Stamp)
}

@target(javascript)
type Cursor {
  Cursor(
    stamp: Option(Stamp),
    revision: Int,
    phase: Phase,
    queued_delta: Option(Int),
  )
}

@target(javascript)
type Listener {
  Listener(generation: Int, unsubscribe: fn() -> Nil)
}

@target(javascript)
pub fn new(ops: NativeHistoryOps) -> Driver {
  let cursor = ffi.new_ref(Cursor(None, 0, Idle, None))
  let listener = ffi.new_ref(None)
  Driver(
    open: fn() { record_write(cursor, ops.open()) },
    current: ops.current,
    push: fn(url) { record_write(cursor, ops.push(url)) },
    replace: fn(url) { record_write(cursor, ops.replace(url)) },
    request_go: fn(delta) { request_go(ops, cursor, delta) },
    listen: fn(on_pop) { install_listener(ops, cursor, listener, on_pop) },
  )
}

@target(javascript)
fn record_write(
  cursor: Ref(Cursor),
  outcome: Result(ManagedEntry, String),
) -> Result(ManagedEntry, String) {
  use entry <- result.try(outcome)
  let previous = ffi.get_ref(cursor)
  // A committed write wins over any in-progress pop callback or queued request.
  ffi.set_ref(cursor, Cursor(Some(entry.1), previous.revision + 1, Idle, None))
  Ok(entry)
}

@target(javascript)
fn request_go(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  delta: Int,
) -> Result(Nil, String) {
  let current = ffi.get_ref(cursor)
  case current.phase, delta {
    Idle, _ | HandlingPop, 0 | Compensating(_), 0 -> ops.go(delta)
    HandlingPop, _ | Compensating(_), _ -> {
      ffi.set_ref(cursor, Cursor(..current, queued_delta: Some(delta)))
      Ok(Nil)
    }
  }
}

@target(javascript)
fn install_listener(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  listener: Ref(Option(Listener)),
  on_pop: fn(ObservedEntry) -> Bool,
) -> Result(fn() -> Nil, String) {
  case ffi.get_ref(listener) {
    Some(active) -> release_listener(cursor, listener, active.generation)
    None -> Nil
  }
  let generation = ffi.next_uid()
  use unsubscribe <- result.try(
    ops.listen(fn(observed) {
      case ffi.get_ref(listener) {
        Some(active) if active.generation == generation ->
          observe_pop(ops, cursor, observed, on_pop)
        Some(_) | None -> Nil
      }
    }),
  )
  ffi.set_ref(listener, Some(Listener(generation, unsubscribe)))
  Ok(fn() { release_listener(cursor, listener, generation) })
}

@target(javascript)
fn release_listener(
  cursor: Ref(Cursor),
  listener: Ref(Option(Listener)),
  generation: Int,
) -> Nil {
  case ffi.get_ref(listener) {
    Some(active) if active.generation == generation -> {
      ffi.set_ref(listener, None)
      let current = ffi.get_ref(cursor)
      ffi.set_ref(
        cursor,
        Cursor(current.stamp, current.revision + 1, Idle, None),
      )
      active.unsubscribe()
    }
    Some(_) | None -> Nil
  }
}

@target(javascript)
fn observe_pop(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  observed: ObservedEntry,
  on_pop: fn(ObservedEntry) -> Bool,
) -> Nil {
  let previous = ffi.get_ref(cursor)
  let #(_, stamp) = observed
  let revision = previous.revision + 1
  case previous.phase, stamp {
    Compensating(#(lineage, key, _)), Some(#(observed_lineage, observed_key, _))
      if lineage == observed_lineage && key == observed_key
    -> {
      ffi.set_ref(cursor, Cursor(stamp, revision, Idle, None))
      dispatch_queued(ops, previous.queued_delta)
    }
    Idle, _ | HandlingPop, _ | Compensating(_), _ -> {
      ffi.set_ref(cursor, Cursor(stamp, revision, HandlingPop, None))
      let accepted = case ffi.try_call1(on_pop, observed) {
        Ok(accepted) -> accepted
        Error(_) -> False
      }
      let after = ffi.get_ref(cursor)
      case after.revision == revision, accepted {
        False, _ -> Nil
        True, True -> commit_pop(ops, cursor, after)
        True, False ->
          compensate(ops, cursor, previous.stamp, observed, after, on_pop)
      }
    }
  }
}

@target(javascript)
fn compensate(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  previous: Option(Stamp),
  observed: ObservedEntry,
  current: Cursor,
  on_pop: fn(ObservedEntry) -> Bool,
) -> Nil {
  let #(url, stamp) = observed
  case previous, stamp {
    Some(from), Some(to) if from.0 == to.0 && from.2 != to.2 -> {
      let delta = from.2 - to.2
      case ops.go(delta) {
        Ok(Nil) -> {
          // Requests made during the rejected callback were relative to the popped
          // entry. After the compensation echo they start at the restored entry.
          let queued_delta =
            option.map(current.queued_delta, fn(queued) { queued - delta })
          ffi.set_ref(
            cursor,
            Cursor(previous, current.revision, Compensating(from), queued_delta),
          )
        }
        Error(_) -> publish_unreversible(ops, cursor, current, url, on_pop)
      }
    }
    Some(_), Some(_) | Some(_), None | None, Some(_) | None, None ->
      publish_unreversible(ops, cursor, current, url, on_pop)
  }
}

@target(javascript)
fn publish_unreversible(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  current: Cursor,
  url: String,
  on_pop: fn(ObservedEntry) -> Bool,
) -> Nil {
  // Publish reality without a reversible stamp. A second rejection cannot undo it.
  ffi.set_ref(cursor, Cursor(..current, stamp: None))
  let _ = ffi.try_call1(on_pop, #(url, None))
  let after = ffi.get_ref(cursor)
  case after.revision == current.revision {
    True -> commit_pop(ops, cursor, after)
    False -> Nil
  }
}

@target(javascript)
fn commit_pop(
  ops: NativeHistoryOps,
  cursor: Ref(Cursor),
  current: Cursor,
) -> Nil {
  ffi.set_ref(cursor, Cursor(current.stamp, current.revision, Idle, None))
  dispatch_queued(ops, current.queued_delta)
}

@target(javascript)
fn dispatch_queued(ops: NativeHistoryOps, queued_delta: Option(Int)) -> Nil {
  case queued_delta {
    Some(delta) if delta != 0 -> {
      let _ = ops.go(delta)
      Nil
    }
    Some(_) | None -> Nil
  }
}
