import gleam/list
import gleam/option.{type Option, None as OptNone, Some}

/// Concurrency mode controlling how multiple runs of a command with the same
/// `(name, group)` behave inside a component instance.
pub type RunMode {
  /// Every issue runs independently in parallel.
  Concurrent
  /// Runs strictly one at a time in FIFO issue order per group.
  Queue(group: String)
  /// Interrupts any prior in-flight/queued run in the group before starting the latest.
  Switch(group: String)
}

/// Execution scheduling phase for a command.
pub type CommandTiming {
  /// Starts inline on outermost `Kernel.leave` exit (preserving user activation).
  Normal
  /// Runs in `tree.committed` immediately after host DOM commit (e.g. Focus, Measure).
  OnCommit
  /// Runs in `tree.work` during the flush loop (e.g. Router navigation).
  OnWork
}

/// Cleanup/cancellation thunk returned by cancellable commands.
pub type CancelFn =
  fn() -> Nil

/// A typed effect command issued from `init` or `update`.
pub type Command(msg) {
  None
  Batch(List(Command(msg)))
  Task(
    name: String,
    mode: RunMode,
    timing: CommandTiming,
    silent: Bool,
    after_refetch_ms: Option(Int),
    invalidate_keys: List(String),
    run: fn(fn(Option(msg)) -> Nil, fn(String) -> Nil) -> CancelFn,
  )
  StreamTask(
    name: String,
    mode: RunMode,
    silent: Bool,
    run: fn(fn(Option(msg)) -> Nil, fn() -> Nil, fn(String) -> Nil) -> CancelFn,
  )
  Interrupt(name: String, group: Option(String))
  Invalidate(keys: List(String))
}

/// A fallible command whose typed error channel `e` MUST be handled via `match`
/// before it can be issued in a `Step`.
pub opaque type Unmatched(a, e) {
  Unmatched(
    name: String,
    mode: RunMode,
    timing: CommandTiming,
    after_refetch_ms: Option(Int),
    invalidate_keys: List(String),
    run: fn(fn(Result(a, e)) -> Nil, fn(String) -> Nil) -> CancelFn,
  )
}

fn noop_cancel() -> Nil {
  Nil
}

/// No-op command.
pub fn none() -> Command(msg) {
  None
}

/// Combine multiple commands into a single command, flattening `None` and nested batches.
pub fn batch(commands: List(Command(msg))) -> Command(msg) {
  let flat = list.flat_map(commands, flatten)
  case flat {
    [] -> None
    [single] -> single
    many -> Batch(many)
  }
}

/// Flatten a command tree into a sequential list of leaf commands (omitting `None`).
pub fn flatten(cmd: Command(msg)) -> List(Command(msg)) {
  case cmd {
    None -> []
    Batch(items) -> list.flat_map(items, flatten)
    other -> [other]
  }
}

/// Create a concurrent one-shot task command.
/// Call `dispatch(msg)` once the task produces its message.
pub fn task(name: String, run: fn(fn(msg) -> Nil) -> Nil) -> Command(msg) {
  Task(
    name: name,
    mode: Concurrent,
    timing: Normal,
    silent: False,
    after_refetch_ms: OptNone,
    invalidate_keys: [],
    run: fn(resolve, _fail) {
      run(fn(m) { resolve(Some(m)) })
      noop_cancel
    },
  )
}

/// Create a cancellable one-shot task command with explicit defect reporting.
/// Call `resolve(Some(msg))` to dispatch a message, `resolve(None)` for silent completion,
/// or `fail(reason)` to report an unhandled defect.
pub fn task_cancellable(
  name: String,
  run: fn(fn(Option(msg)) -> Nil, fn(String) -> Nil) -> CancelFn,
) -> Command(msg) {
  Task(
    name: name,
    mode: Concurrent,
    timing: Normal,
    silent: False,
    after_refetch_ms: OptNone,
    invalidate_keys: [],
    run: run,
  )
}

/// Create a fire-and-forget silent task that never dispatches a message to `update`.
pub fn noop_task(name: String, run: fn() -> Nil) -> Command(msg) {
  Task(
    name: name,
    mode: Concurrent,
    timing: Normal,
    silent: True,
    after_refetch_ms: OptNone,
    invalidate_keys: [],
    run: fn(resolve, _fail) {
      run()
      resolve(OptNone)
      noop_cancel
    },
  )
}

/// Create a streaming command that may emit multiple messages before calling `done()`.
pub fn stream(
  name: String,
  run: fn(fn(msg) -> Nil, fn() -> Nil, fn(String) -> Nil) -> CancelFn,
) -> Command(msg) {
  StreamTask(
    name: name,
    mode: Concurrent,
    silent: False,
    run: fn(emit, done, fail) { run(fn(m) { emit(Some(m)) }, done, fail) },
  )
}

/// Create a typed-error task that cannot be run until both success and error
/// channels are mapped via `command.match`.
pub fn fallible_task(
  name: String,
  run: fn(fn(Result(a, e)) -> Nil, fn(String) -> Nil) -> CancelFn,
) -> Unmatched(a, e) {
  Unmatched(
    name: name,
    mode: Concurrent,
    timing: Normal,
    after_refetch_ms: OptNone,
    invalidate_keys: [],
    run: run,
  )
}

pub fn unmatched_with_mode(
  unmatched: Unmatched(a, e),
  mode: RunMode,
) -> Unmatched(a, e) {
  Unmatched(..unmatched, mode: mode)
}

pub fn unmatched_with_invalidate(
  unmatched: Unmatched(a, e),
  keys: List(String),
) -> Unmatched(a, e) {
  Unmatched(
    ..unmatched,
    invalidate_keys: list.append(unmatched.invalidate_keys, keys),
  )
}

/// Handle both `Ok(a)` and `Error(e)` of an `Unmatched` command to obtain a runnable `Command(msg)`.
pub fn match(
  unmatched: Unmatched(a, e),
  on_ok: fn(a) -> msg,
  on_error: fn(e) -> msg,
) -> Command(msg) {
  Task(
    name: unmatched.name,
    mode: unmatched.mode,
    timing: unmatched.timing,
    silent: False,
    after_refetch_ms: unmatched.after_refetch_ms,
    invalidate_keys: unmatched.invalidate_keys,
    run: fn(resolve, fail) {
      unmatched.run(
        fn(res) {
          case res {
            Ok(a) -> resolve(Some(on_ok(a)))
            Error(e) -> resolve(Some(on_error(e)))
          }
        },
        fail,
      )
    },
  )
}

/// Transform every message produced by a command.
pub fn map(cmd: Command(a), f: fn(a) -> b) -> Command(b) {
  case cmd {
    None -> None
    Batch(items) -> Batch(list.map(items, fn(c) { map(c, f) }))
    Task(name, mode, timing, silent, after_refetch_ms, invalidate_keys, run) ->
      Task(
        name: name,
        mode: mode,
        timing: timing,
        silent: silent,
        after_refetch_ms: after_refetch_ms,
        invalidate_keys: invalidate_keys,
        run: fn(resolve, fail) {
          run(fn(opt) { resolve(option.map(opt, f)) }, fail)
        },
      )
    StreamTask(name, mode, silent, run) ->
      StreamTask(
        name: name,
        mode: mode,
        silent: silent,
        run: fn(emit, done, fail) {
          run(fn(opt) { emit(option.map(opt, f)) }, done, fail)
        },
      )
    Interrupt(name, group) -> Interrupt(name: name, group: group)
    Invalidate(keys) -> Invalidate(keys: keys)
  }
}

/// Replace any emitted message from a command with a constant message `msg`.
pub fn as_msg(cmd: Command(a), msg: b) -> Command(b) {
  map(cmd, fn(_) { msg })
}

/// Convert any command into a silent command whose effect still executes,
/// participates in `RunMode` / `is_running`, and surfaces defects, but dispatches no message.
pub fn as_noop(cmd: Command(a)) -> Command(b) {
  case cmd {
    None -> None
    Batch(items) -> Batch(list.map(items, as_noop))
    Task(name, mode, timing, _silent, after_refetch_ms, invalidate_keys, run) ->
      Task(
        name: name,
        mode: mode,
        timing: timing,
        silent: True,
        after_refetch_ms: after_refetch_ms,
        invalidate_keys: invalidate_keys,
        run: fn(resolve, fail) { run(fn(_) { resolve(OptNone) }, fail) },
      )
    StreamTask(name, mode, _silent, run) ->
      StreamTask(
        name: name,
        mode: mode,
        silent: True,
        run: fn(emit, done, fail) { run(fn(_) { emit(OptNone) }, done, fail) },
      )
    Interrupt(name, group) -> Interrupt(name: name, group: group)
    Invalidate(keys) -> Invalidate(keys: keys)
  }
}

/// Set the concurrency `RunMode` on a command (or recursively on a `Batch`).
pub fn with_mode(cmd: Command(msg), mode: RunMode) -> Command(msg) {
  case cmd {
    None -> None
    Batch(items) -> Batch(list.map(items, fn(c) { with_mode(c, mode) }))
    Task(name, _mode, timing, silent, after_refetch_ms, invalidate_keys, run) ->
      Task(name, mode, timing, silent, after_refetch_ms, invalidate_keys, run)
    StreamTask(name, _mode, silent, run) -> StreamTask(name, mode, silent, run)
    Interrupt(name, group) -> Interrupt(name, group)
    Invalidate(keys) -> Invalidate(keys)
  }
}

/// Set the execution timing phase on a `Task` command.
pub fn with_timing(cmd: Command(msg), timing: CommandTiming) -> Command(msg) {
  case cmd {
    Task(name, mode, _timing, silent, after_refetch_ms, invalidate_keys, run) ->
      Task(name, mode, timing, silent, after_refetch_ms, invalidate_keys, run)
    Batch(items) -> Batch(list.map(items, fn(c) { with_timing(c, timing) }))
    other -> other
  }
}

/// Schedule a command to execute in `tree.committed` after DOM commit (e.g. focus, scroll, measure).
pub fn on_commit(cmd: Command(msg)) -> Command(msg) {
  with_timing(cmd, OnCommit)
}

/// Schedule a command to execute in `tree.work` during the flush loop (e.g. navigation).
pub fn on_work(cmd: Command(msg)) -> Command(msg) {
  with_timing(cmd, OnWork)
}

/// Hold delivery of a task's success message until invalidated watched queries settle
/// or `budget_ms` elapses.
pub fn after_refetch(cmd: Command(msg), budget_ms: Int) -> Command(msg) {
  case cmd {
    Task(name, mode, timing, silent, _budget, invalidate_keys, run) ->
      Task(name, mode, timing, silent, Some(budget_ms), invalidate_keys, run)
    Batch(items) ->
      Batch(list.map(items, fn(c) { after_refetch(c, budget_ms) }))
    other -> other
  }
}

/// Attach query invalidation keys to be invalidated when this task succeeds.
pub fn with_invalidate(cmd: Command(msg), keys: List(String)) -> Command(msg) {
  case cmd {
    Task(name, mode, timing, silent, after_refetch_ms, existing, run) ->
      Task(
        name,
        mode,
        timing,
        silent,
        after_refetch_ms,
        list.append(existing, keys),
        run,
      )
    Batch(items) -> Batch(list.map(items, fn(c) { with_invalidate(c, keys) }))
    other -> other
  }
}

/// Interrupt all active/queued runs of command `name` across all groups in this instance.
pub fn interrupt(name: String) -> Command(msg) {
  Interrupt(name: name, group: OptNone)
}

/// Interrupt all active/queued runs of command `name` matching `group` in this instance.
pub fn interrupt_group(name: String, group: String) -> Command(msg) {
  Interrupt(name: name, group: Some(group))
}

/// Invalidate one or more query keys or tags immediately.
pub fn invalidate(keys: List(String)) -> Command(msg) {
  Invalidate(keys: keys)
}
