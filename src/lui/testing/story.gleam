import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import lui/command.{type Command}
import lui/component.{
  type Component, type HeadlessComponent, type Logic, type LogicData,
  type ReadSpec, type UpdateContext,
}
import lui/head.{type HeadEntry, type ResolvedHead}
import lui/internal/ffi.{type Erased}
import lui/internal/path_ns
import lui/step.{
  type ListAction, type OwnerSend, type ReadKey, type SharedKey, type Step,
}
import lui/subscription.{type Subscription}

/// Pure, DOM-free state-machine testing harness for `Component`, `Logic`,
/// and `HeadlessComponent` definitions.
pub opaque type Story(props, model, msg, event) {
  Story(
    name: String,
    update_fn: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
    reads: List(ReadSpec(msg)),
    head_fn: Option(fn(model, props) -> List(HeadEntry)),
    head_reducer: Option(fn(model, props, ResolvedHead) -> ResolvedHead),
    subscriptions_fn: Option(fn(model, props) -> Subscription(msg)),
    props: props,
    model: model,
    shared_values: Dict(String, Erased),
    emitted_events: List(event),
    commands: List(Command(msg)),
    owner_sends: List(OwnerSend),
    list_actions: List(ListAction),
    view_transition: Option(List(String)),
  )
}

// --- Constructors ---

/// Start a pure `Story` from a `Component` and initial `props` by executing its `init`.
pub fn start(
  comp: Component(props, model, msg, event),
  props: props,
) -> Story(props, model, msg, event) {
  start_logic(component.component_logic(comp), props)
}

/// Start a pure `Story` from a host-neutral `Logic` definition.
pub fn start_logic(
  logic: Logic(props, model, msg, event),
  props: props,
) -> Story(props, model, msg, event) {
  let data = component.logic_data(logic)
  let initial = data.init(props)
  make_story(data: data, props: props, initial: initial)
}

/// Start a pure `Story` from a `HeadlessComponent` definition.
pub fn start_headless(
  comp: HeadlessComponent(props, model, msg, event, parts),
  props: props,
) -> Story(props, model, msg, event) {
  start_logic(component.headless_logic(comp), props)
}

fn make_story(
  data data: LogicData(props, model, msg, event),
  props props: props,
  initial initial: Step(model, msg, event),
) -> Story(props, model, msg, event) {
  Story(
    name: data.name,
    update_fn: data.update,
    reads: data.reads,
    head_fn: data.head,
    head_reducer: data.head_reducer,
    subscriptions_fn: data.subscriptions,
    props: props,
    model: initial.model,
    shared_values: dict.new(),
    emitted_events: initial.emitted_events,
    commands: flatten_commands(initial.commands),
    owner_sends: initial.owner_sends,
    list_actions: initial.list_actions,
    view_transition: initial.view_transition,
  )
}

// --- State Transitions & Context ---

/// Deliver a message through `update`, advancing the model and accumulating
/// emitted events, commands, owner sends, list actions, and view transitions.
pub fn send(
  story: Story(props, model, msg, event),
  msg: msg,
) -> Story(props, model, msg, event) {
  let ctx = make_update_ctx(story)
  let next = story.update_fn(ctx, story.model, msg)
  let next_cmds = flatten_commands(next.commands)
  Story(
    ..story,
    model: next.model,
    emitted_events: list.append(story.emitted_events, next.emitted_events),
    commands: list.append(story.commands, next_cmds),
    owner_sends: list.append(story.owner_sends, next.owner_sends),
    list_actions: list.append(story.list_actions, next.list_actions),
    view_transition: merge_view_transition(
      story.view_transition,
      next.view_transition,
    ),
  )
}

/// Deliver a list of messages sequentially through `send`.
pub fn send_all(
  story: Story(props, model, msg, event),
  msgs: List(msg),
) -> Story(props, model, msg, event) {
  list.fold(msgs, story, send)
}

/// Update the component's current `props` without re-running `init`.
pub fn update_props(
  story: Story(props, model, msg, event),
  next_props: props,
) -> Story(props, model, msg, event) {
  Story(..story, props: next_props)
}

/// Override the current `model` directly to test transitions from a specific state.
pub fn given(
  story: Story(props, model, msg, event),
  next_model: model,
) -> Story(props, model, msg, event) {
  Story(..story, model: next_model)
}

/// Inject or replace a typed shared-state context value read by `update_read`.
pub fn with_shared(
  story: Story(props, model, msg, event),
  key: ReadKey(value),
  value: value,
) -> Story(props, model, msg, event) {
  let key_id = step.read_key_id(key)
  let next_shared =
    dict.insert(story.shared_values, key_id, ffi.unsafe_coerce(value))
  Story(..story, shared_values: next_shared)
}

/// Update a shared-state context value and dispatch any matching `with_read_on_change`
/// messages declared by the component.
pub fn notify_shared(
  story: Story(props, model, msg, event),
  key: ReadKey(value),
  value: value,
) -> Story(props, model, msg, event) {
  let key_id = step.read_key_id(key)
  let raw = ffi.unsafe_coerce(value)
  let updated =
    Story(..story, shared_values: dict.insert(story.shared_values, key_id, raw))
  let triggered =
    list.filter_map(updated.reads, fn(spec) {
      case component.read_change(spec, key_id, raw) {
        Some(message) -> Ok(message)
        None -> Error(Nil)
      }
    })
  send_all(updated, triggered)
}

/// Clear all accumulated side effects (`emitted`, `commands`, `owner_sends`,
/// `list_actions`, `view_transition`) while preserving `model`, `props`, and shared context.
pub fn clear_effects(
  story: Story(props, model, msg, event),
) -> Story(props, model, msg, event) {
  Story(
    ..story,
    emitted_events: [],
    commands: [],
    owner_sends: [],
    list_actions: [],
    view_transition: None,
  )
}

// --- Inspection ---

/// Return the current component `model`.
pub fn model(story: Story(props, model, msg, event)) -> model {
  story.model
}

/// Return the current component `props`.
pub fn props(story: Story(props, model, msg, event)) -> props {
  story.props
}

/// Return all output events emitted so far (in FIFO order) since `start` or `clear_effects`.
pub fn emitted(story: Story(props, model, msg, event)) -> List(event) {
  story.emitted_events
}

/// Return all flattened commands queued so far (in FIFO order) since `start` or `clear_effects`.
pub fn commands(story: Story(props, model, msg, event)) -> List(Command(msg)) {
  story.commands
}

/// Return the command names of all queued `Task`, `StreamTask`, and `Interrupt` commands.
pub fn command_names(story: Story(props, model, msg, event)) -> List(String) {
  list.filter_map(story.commands, fn(cmd) {
    case cmd {
      command.Task(name: name, ..) -> Ok(name)
      command.StreamTask(name: name, ..) -> Ok(name)
      command.Interrupt(name: name, ..) -> Ok(name)
      command.None | command.Batch(_) | command.Invalidate(_) -> Error(Nil)
    }
  })
}

/// Return all raw `OwnerSend` records sent upward since `start` or `clear_effects`.
pub fn owner_sends(story: Story(props, model, msg, event)) -> List(OwnerSend) {
  story.owner_sends
}

/// Return all typed messages sent upward to a specific `SharedKey` owner.
pub fn owner_sends_for(
  story: Story(props, model, msg, event),
  key: SharedKey(value, owner_msg),
) -> List(owner_msg) {
  list.filter_map(story.owner_sends, fn(item) {
    case step.owner_message_for(item, key) {
      Some(message) -> Ok(message)
      None -> Error(Nil)
    }
  })
}

/// Return all pagination `ListAction` requests queued since `start` or `clear_effects`.
pub fn list_actions(
  story: Story(props, model, msg, event),
) -> List(ListAction) {
  story.list_actions
}

/// Return the merged view transition type tags requested since `start` or `clear_effects`.
pub fn view_transition(
  story: Story(props, model, msg, event),
) -> Option(List(String)) {
  story.view_transition
}

/// Evaluate the component's `head` (and optional `head_reducer`) for the current state.
pub fn head(story: Story(props, model, msg, event)) -> ResolvedHead {
  head_at(story, path_ns.child_segment(story.name, ""))
}

/// Evaluate the component's `head` (and optional `head_reducer`) at a specific
/// canonical instance path (used by `lui/testing/scene`).
@internal
pub fn head_at(
  story: Story(props, model, msg, event),
  path: String,
) -> ResolvedHead {
  let entries = case story.head_fn {
    None -> []
    Some(f) -> f(story.model, story.props)
  }
  let reducer = case story.head_reducer {
    None -> None
    Some(r) -> Some(fn(h) { r(story.model, story.props, h) })
  }
  head.fold_head_tree(
    head.HeadNode(path: path, entries: entries, reducer: reducer, children: []),
  )
}

/// Look up a raw injected shared-state entry by internal key ID (used by `lui/testing/scene`).
@internal
pub fn read_shared_raw(
  story: Story(props, model, msg, event),
  key_id: String,
) -> Option(Erased) {
  case dict.get(story.shared_values, key_id) {
    Ok(val) -> Some(val)
    Error(_) -> None
  }
}

/// Evaluate the component's active `Subscription(msg)` for the current state.
pub fn subscriptions(
  story: Story(props, model, msg, event),
) -> Subscription(msg) {
  case story.subscriptions_fn {
    None -> subscription.none()
    Some(f) -> f(story.model, story.props)
  }
}

// --- BFS State-Space Explorer ---

/// Breadth-first search over reachable component states checking `invariant`.
///
/// Clamps `max_depth` to `int.max(0, max_depth)` and `max_states` to
/// `int.max(1, max_states)`. Returns `Ok(visited_count)` if every explored
/// state satisfies `invariant`, or `Error(counterexample_msgs)` containing the
/// shortest message sequence leading to a state violating `invariant` (`Error([])`
/// if the initial state fails). Never evaluates successors once `max_states`
/// distinct states have been reached.
pub fn explore(
  comp: Component(props, model, msg, event),
  props: props,
  messages: fn(model) -> List(msg),
  invariant: fn(model) -> Bool,
  max_depth max_depth: Int,
  max_states max_states: Int,
) -> Result(Int, List(msg)) {
  let effective_depth = int.max(0, max_depth)
  let effective_states = int.max(1, max_states)
  let data = component.logic_data(component.component_logic(comp))
  let init_model = data.init(props).model
  case invariant(init_model) {
    False -> Error([])
    True ->
      case effective_depth == 0 || 1 >= effective_states {
        True -> Ok(1)
        False -> {
          let ctx = component.make_update_context(props, fn(_) { None })
          let visited = dict.insert(dict.new(), init_model, Nil)
          bfs_loop(
            data.update,
            ctx,
            messages,
            invariant,
            effective_depth,
            effective_states,
            [#(init_model, [], 0)],
            [],
            visited,
            1,
          )
        }
      }
  }
}

fn bfs_loop(
  update_fn: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
  ctx: UpdateContext(props),
  messages: fn(model) -> List(msg),
  invariant: fn(model) -> Bool,
  max_depth: Int,
  max_states: Int,
  front: List(#(model, List(msg), Int)),
  back: List(#(model, List(msg), Int)),
  visited: Dict(model, Nil),
  count: Int,
) -> Result(Int, List(msg)) {
  case count >= max_states {
    True -> Ok(count)
    False ->
      case front, back {
        [], [] -> Ok(count)
        [], _ ->
          bfs_loop(
            update_fn,
            ctx,
            messages,
            invariant,
            max_depth,
            max_states,
            list.reverse(back),
            [],
            visited,
            count,
          )
        [#(curr, path_rev, depth), ..rest_front], _ ->
          case depth >= max_depth {
            True ->
              bfs_loop(
                update_fn,
                ctx,
                messages,
                invariant,
                max_depth,
                max_states,
                rest_front,
                back,
                visited,
                count,
              )
            False ->
              case
                expand_messages(
                  update_fn,
                  ctx,
                  curr,
                  path_rev,
                  depth,
                  messages(curr),
                  invariant,
                  max_states,
                  back,
                  visited,
                  count,
                )
              {
                Error(counterexample) -> Error(counterexample)
                Ok(#(True, _next_back, _next_visited, next_count)) ->
                  Ok(next_count)
                Ok(#(False, next_back, next_visited, next_count)) ->
                  bfs_loop(
                    update_fn,
                    ctx,
                    messages,
                    invariant,
                    max_depth,
                    max_states,
                    rest_front,
                    next_back,
                    next_visited,
                    next_count,
                  )
              }
          }
      }
  }
}

fn expand_messages(
  update_fn: fn(UpdateContext(props), model, msg) -> Step(model, msg, event),
  ctx: UpdateContext(props),
  curr: model,
  path_rev: List(msg),
  depth: Int,
  msgs: List(msg),
  invariant: fn(model) -> Bool,
  max_states: Int,
  back: List(#(model, List(msg), Int)),
  visited: Dict(model, Nil),
  count: Int,
) -> Result(
  #(Bool, List(#(model, List(msg), Int)), Dict(model, Nil), Int),
  List(msg),
) {
  case count >= max_states, msgs {
    True, _ -> Ok(#(True, back, visited, count))
    False, [] -> Ok(#(False, back, visited, count))
    False, [m, ..rest] -> {
      let next_model = update_fn(ctx, curr, m).model
      case dict.has_key(visited, next_model) {
        True ->
          expand_messages(
            update_fn,
            ctx,
            curr,
            path_rev,
            depth,
            rest,
            invariant,
            max_states,
            back,
            visited,
            count,
          )
        False ->
          case invariant(next_model) {
            False -> Error(list.reverse([m, ..path_rev]))
            True -> {
              let next_count = count + 1
              let next_visited = dict.insert(visited, next_model, Nil)
              let next_back = [
                #(next_model, [m, ..path_rev], depth + 1),
                ..back
              ]
              case next_count >= max_states {
                True -> Ok(#(True, next_back, next_visited, next_count))
                False ->
                  expand_messages(
                    update_fn,
                    ctx,
                    curr,
                    path_rev,
                    depth,
                    rest,
                    invariant,
                    max_states,
                    next_back,
                    next_visited,
                    next_count,
                  )
              }
            }
          }
      }
    }
  }
}

// --- Internal Helpers ---

fn make_update_ctx(
  story: Story(props, model, msg, event),
) -> UpdateContext(props) {
  component.make_update_context(story.props, fn(key_id) {
    read_shared_raw(story, key_id)
  })
}

fn flatten_commands(cmds: List(Command(msg))) -> List(Command(msg)) {
  list.flat_map(cmds, command.flatten)
}

fn merge_view_transition(
  prev: Option(List(String)),
  next: Option(List(String)),
) -> Option(List(String)) {
  case prev, next {
    None, other -> other
    other, None -> other
    Some(a), Some(b) ->
      Some(
        list.fold(b, a, fn(acc, item) {
          case list.contains(acc, item) {
            True -> acc
            False -> list.append(acc, [item])
          }
        }),
      )
  }
}
