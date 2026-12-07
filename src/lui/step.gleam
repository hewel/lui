import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import lui/command.{type Command}
@target(javascript)
import lui/internal/cmd_engine
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/internal/share_engine

/// Typed read-only shared-state token linking an ancestor owner (`shares` /
/// `shares_readonly`) with descendant readers (`reads`, `view.read`,
/// `component.update_read`, `component.part_read`).
///
/// Every call to `read_key` mints a fresh unique identity so unrelated modules
/// can never accidentally collide by choosing the same display name.
pub opaque type ReadKey(value) {
  ReadKey(id: String, name: String)
}

/// Typed read/write shared-state channel token linking an ancestor owner
/// (`shares`), descendant readers (`to_read_key`), and upward
/// `step.send(step, key, owner_msg)` messages.
///
/// The phantom type parameters `value` and `owner_msg` guarantee compile-time
/// agreement between owners, readers, and senders.
pub opaque type SharedKey(value, owner_msg) {
  SharedKey(read: ReadKey(value))
}

/// Create a fresh read-only `ReadKey` with a human-readable `name`.
pub fn read_key(name: String) -> ReadKey(value) {
  ReadKey(id: "k#" <> int.to_string(ffi.next_uid()) <> "/" <> name, name: name)
}

@target(erlang)
/// Internal reserved framework singleton `ReadKey` (disjoint from `k#<uid>/...`).
@internal
pub fn reserved_read_key(reserved_id: String, name: String) -> ReadKey(value) {
  ReadKey(id: "r#" <> reserved_id, name: name)
}

/// Create a fresh bidirectional `SharedKey` with a human-readable `name`.
pub fn shared_key(name: String) -> SharedKey(value, owner_msg) {
  SharedKey(read: read_key(name))
}

/// Project a `SharedKey` to its read-only `ReadKey` capability (zero-allocation).
pub fn to_read_key(key: SharedKey(value, owner_msg)) -> ReadKey(value) {
  key.read
}

/// Return the human-readable display name of a `ReadKey`.
pub fn read_key_name(key: ReadKey(value)) -> String {
  key.name
}

/// Return the human-readable display name of a `SharedKey`.
pub fn shared_key_name(key: SharedKey(value, owner_msg)) -> String {
  key.read.name
}

/// Internal unique runtime channel identifier of a `ReadKey`.
@internal
pub fn read_key_id(key: ReadKey(value)) -> String {
  key.id
}

/// Internal unique runtime channel identifier of a `SharedKey`.
@internal
pub fn shared_key_id(key: SharedKey(value, owner_msg)) -> String {
  key.read.id
}

/// Opaque message sent upward to the nearest enclosing shared-state owner.
pub opaque type OwnerSend {
  OwnerSend(key_id: String, message: Erased)
}

/// Extract the typed `owner_msg` from an `OwnerSend` if it targets `key`.
pub fn owner_message_for(
  send: OwnerSend,
  key: SharedKey(value, owner_msg),
) -> Option(owner_msg) {
  case send.key_id == key.read.id {
    True -> Some(ffi.unsafe_coerce(send.message))
    False -> None
  }
}

/// Internal target channel ID of an `OwnerSend`.
@internal
pub fn owner_send_key_id(send: OwnerSend) -> String {
  send.key_id
}

/// Internal erased payload of an `OwnerSend`.
@internal
pub fn owner_send_message(send: OwnerSend) -> Erased {
  send.message
}

/// Infinite-query pagination action requested by a component transition.
pub type ListAction {
  LoadMore(query_name: String)
  ResetQuery(query_name: String)
}

/// Pure, immutable result of `init` or `update` carrying the next `model`
/// plus declarative side effects (`commands`, `emitted_events`, `owner_sends`,
/// `list_actions`, and optional `view_transition` types).
pub type Step(model, msg, event) {
  Step(
    model: model,
    commands: List(Command(msg)),
    emitted_events: List(event),
    owner_sends: List(OwnerSend),
    list_actions: List(ListAction),
    view_transition: Option(List(String)),
  )
}

/// Start a pure transition with `model` and no side effects.
pub fn stay(model: model) -> Step(model, msg, event) {
  Step(
    model: model,
    commands: [],
    emitted_events: [],
    owner_sends: [],
    list_actions: [],
    view_transition: None,
  )
}

/// Replace the `model` in an existing `Step` while keeping accumulated effects.
pub fn with_model(
  step: Step(model, msg, event),
  model: model,
) -> Step(model, msg, event) {
  Step(..step, model: model)
}

/// Transform `model` with `f` and start a pure `Step`.
pub fn evolve(model: model, f: fn(model) -> model) -> Step(model, msg, event) {
  stay(f(model))
}

/// Transform the `model` inside an existing `Step` while preserving accumulated effects.
pub fn evolve_step(
  step: Step(model, msg, event),
  f: fn(model) -> model,
) -> Step(model, msg, event) {
  Step(..step, model: f(step.model))
}

@target(javascript)
/// Queue a `Command(msg)` onto the transition (skips `command.None`).
pub fn run(
  step: Step(model, msg, event),
  cmd: Command(msg),
) -> Step(model, msg, event) {
  case cmd {
    command.None -> step
    _ -> {
      cmd_engine.register()
      case step.commands {
        [] -> Step(..step, commands: [cmd])
        existing -> Step(..step, commands: list.append(existing, [cmd]))
      }
    }
  }
}

@target(erlang)
pub fn run(
  step: Step(model, msg, event),
  cmd: Command(msg),
) -> Step(model, msg, event) {
  case cmd {
    command.None -> step
    _ ->
      case step.commands {
        [] -> Step(..step, commands: [cmd])
        existing -> Step(..step, commands: list.append(existing, [cmd]))
      }
  }
}

@target(javascript)
/// Queue multiple commands onto the transition in FIFO order.
pub fn run_all(
  step: Step(model, msg, event),
  cmds: List(Command(msg)),
) -> Step(model, msg, event) {
  let non_empty =
    list.filter(cmds, fn(c) {
      case c {
        command.None -> False
        _ -> True
      }
    })
  case non_empty {
    [] -> step
    _ -> {
      cmd_engine.register()
      case step.commands {
        [] -> Step(..step, commands: non_empty)
        existing -> Step(..step, commands: list.append(existing, non_empty))
      }
    }
  }
}

@target(erlang)
pub fn run_all(
  step: Step(model, msg, event),
  cmds: List(Command(msg)),
) -> Step(model, msg, event) {
  let non_empty =
    list.filter(cmds, fn(c) {
      case c {
        command.None -> False
        _ -> True
      }
    })
  case non_empty {
    [] -> step
    _ ->
      case step.commands {
        [] -> Step(..step, commands: non_empty)
        existing -> Step(..step, commands: list.append(existing, non_empty))
      }
  }
}

/// Emit an output `event` directly to the declaring parent's `on_emit` handler.
pub fn emit(
  step: Step(model, msg, event),
  event: event,
) -> Step(model, msg, event) {
  case step.emitted_events {
    [] -> Step(..step, emitted_events: [event])
    existing -> Step(..step, emitted_events: list.append(existing, [event]))
  }
}

/// Emit multiple output events in FIFO order.
pub fn emit_all(
  step: Step(model, msg, event),
  events: List(event),
) -> Step(model, msg, event) {
  case events {
    [] -> step
    _ ->
      case step.emitted_events {
        [] -> Step(..step, emitted_events: events)
        existing -> Step(..step, emitted_events: list.append(existing, events))
      }
  }
}

@target(javascript)
/// Send a typed message upward to the nearest enclosing shared-state owner for `key`.
pub fn send(
  step: Step(model, msg, event),
  key: SharedKey(value, owner_msg),
  owner_msg: owner_msg,
) -> Step(model, msg, event) {
  share_engine.register()
  let item =
    OwnerSend(key_id: key.read.id, message: ffi.unsafe_coerce(owner_msg))
  case step.owner_sends {
    [] -> Step(..step, owner_sends: [item])
    existing -> Step(..step, owner_sends: list.append(existing, [item]))
  }
}

@target(erlang)
pub fn send(
  step: Step(model, msg, event),
  key: SharedKey(value, owner_msg),
  owner_msg: owner_msg,
) -> Step(model, msg, event) {
  let item =
    OwnerSend(key_id: key.read.id, message: ffi.unsafe_coerce(owner_msg))
  case step.owner_sends {
    [] -> Step(..step, owner_sends: [item])
    existing -> Step(..step, owner_sends: list.append(existing, [item]))
  }
}

/// Request loading the next page of a named infinite query.
pub fn load_more(
  step: Step(model, msg, event),
  query_name: String,
) -> Step(model, msg, event) {
  let item = LoadMore(query_name: query_name)
  case step.list_actions {
    [] -> Step(..step, list_actions: [item])
    existing -> Step(..step, list_actions: list.append(existing, [item]))
  }
}

/// Reset a named infinite query back to its initial page.
pub fn reset_query(
  step: Step(model, msg, event),
  query_name: String,
) -> Step(model, msg, event) {
  let item = ResetQuery(query_name: query_name)
  case step.list_actions {
    [] -> Step(..step, list_actions: [item])
    existing -> Step(..step, list_actions: list.append(existing, [item]))
  }
}

/// Request a browser View Transition with optional transition type tags.
pub fn view_transition(
  step: Step(model, msg, event),
  types: List(String),
) -> Step(model, msg, event) {
  let merged = case step.view_transition {
    None -> types
    Some(existing) -> union_strings(existing, types)
  }
  Step(..step, view_transition: Some(merged))
}

/// Left-fold multiple update slices passing the evolving `model` and combining
/// all commands, emitted events, owner sends, list actions, and view transitions.
pub fn combine(
  model: model,
  updaters: List(fn(model) -> Step(model, msg, event)),
) -> Step(model, msg, event) {
  list.fold(updaters, stay(model), fn(acc, updater) {
    let next = updater(acc.model)
    let vt = case acc.view_transition, next.view_transition {
      None, other -> other
      other, None -> other
      Some(a), Some(b) -> Some(union_strings(a, b))
    }
    Step(
      model: next.model,
      commands: list.append(acc.commands, next.commands),
      emitted_events: list.append(acc.emitted_events, next.emitted_events),
      owner_sends: list.append(acc.owner_sends, next.owner_sends),
      list_actions: list.append(acc.list_actions, next.list_actions),
      view_transition: vt,
    )
  })
}

/// Map the message type of all queued commands in a `Step`.
pub fn map_msg(
  step: Step(model, a, event),
  f: fn(a) -> b,
) -> Step(model, b, event) {
  Step(
    model: step.model,
    commands: list.map(step.commands, fn(c) { command.map(c, f) }),
    emitted_events: step.emitted_events,
    owner_sends: step.owner_sends,
    list_actions: step.list_actions,
    view_transition: step.view_transition,
  )
}

/// Map the emitted event type of a `Step`.
pub fn map_event(
  step: Step(model, msg, a),
  f: fn(a) -> b,
) -> Step(model, msg, b) {
  Step(
    model: step.model,
    commands: step.commands,
    emitted_events: list.map(step.emitted_events, f),
    owner_sends: step.owner_sends,
    list_actions: step.list_actions,
    view_transition: step.view_transition,
  )
}

fn union_strings(a: List(String), b: List(String)) -> List(String) {
  list.fold(b, a, fn(acc, item) {
    case list.contains(acc, item) {
      True -> acc
      False -> list.append(acc, [item])
    }
  })
}
