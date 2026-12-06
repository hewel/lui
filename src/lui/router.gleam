import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/command.{type Command}
import lui/internal/ffi.{type MutMap, type Ref}
import lui/route.{type Route}
import lui/step.{type SharedKey}
import lui/subscription.{type Subscription}
import lui/view.{
  type EventHandler, type EventPayload, type Node, EmptyPayload, EventHandler,
  EventOptions, KeepAlive, KeepWhen, PointerPayload, PreventOnHandled,
}

// --- Browser DOM History FFI (`src/lui_dom_ffi.mjs`) ---

@external(javascript, "../lui_dom_ffi.mjs", "get_pathname")
fn ffi_get_pathname() -> String

@external(javascript, "../lui_dom_ffi.mjs", "get_search")
fn ffi_get_search() -> String

@external(javascript, "../lui_dom_ffi.mjs", "push_state")
fn ffi_push_state(url: String) -> Nil

@external(javascript, "../lui_dom_ffi.mjs", "replace_state")
fn ffi_replace_state(url: String) -> Nil

@external(javascript, "../lui_dom_ffi.mjs", "on_popstate")
fn ffi_on_popstate(callback: fn(String) -> Nil) -> fn() -> Nil

// --- Core Router Types ---

/// Cause of the latest `Location` transition.
pub type NavAction {
  NavInitial
  NavPush
  NavReplace
  NavPop
}

/// Outcome of a navigation request (`push`, `replace`, `back`, `forward`, `go`, `retry`).
pub type Outcome {
  Navigated
  Blocked
}

/// Outcome of a same-page search query patch (`patch_search`).
pub type PatchOutcome {
  PatchNavigated
  PatchBlocked
  PatchStale
}

/// Immutable snapshot of the router's current location.
pub type Location(a) {
  Location(
    route: a,
    url: String,
    hash: String,
    action: NavAction,
    seq: Int,
    index: Int,
  )
}

/// Blocked navigation attempt delivered to the newest active blocker's callback
/// so it can later be resumed via `retry`.
pub type Attempt {
  AttemptNavigate(href: String, replace: Bool)
  AttemptLoad(href: String)
  AttemptGo(index: Int)
}

/// Host history backend abstraction (implemented by `browser_history`, `memory_history`,
/// or custom native/test history drivers).
///
/// The `listen` callback returns `True` when the pop navigation is accepted and `False`
/// when a navigation blocker rejects it so the backend can preserve its history cursor.
pub type HistoryPort {
  HistoryPort(
    current_url: fn() -> String,
    push: fn(String) -> Nil,
    replace: fn(String) -> Nil,
    go: fn(Int) -> Bool,
    listen: fn(fn(String, Option(Int)) -> Bool) -> fn() -> Nil,
  )
}

type BlockEntry {
  BlockEntry(id: Int, key: String, on_attempt: fn(Attempt) -> Nil)
}

/// Stateful host-agnostic router engine ported from `@effect/ui`'s `Router.ts`.
pub opaque type Router(a) {
  Router(
    id: String,
    routes: Route(a),
    fallback: a,
    history: HistoryPort,
    is_static: Bool,
    location: Ref(Location(a)),
    subscribers: MutMap(Int, fn(Location(a)) -> Nil),
    blocks: Ref(List(BlockEntry)),
    unlisten: Ref(fn() -> Nil),
    disposed: Ref(Bool),
  )
}

/// Deterministic in-memory router harness for unit tests.
pub type TestRouter(a) {
  TestRouter(
    router: Router(a),
    history_entries: fn() -> List(String),
    history_index: fn() -> Int,
    simulate_pop: fn(String) -> Nil,
  )
}

// --- RouteStack Types (Keep-Alive Screen Stack, ported from `RouterStack.ts`) ---

/// Single screen entry inside a `RouteStack` with a stable keep-alive identifier.
pub type StackEntry(a) {
  StackEntry(id: Int, route: a)
}

/// Non-empty keep-alive screen stack preserving covered screens underneath the active route.
pub opaque type RouteStack(a) {
  RouteStack(
    entries: List(StackEntry(a)),
    next_id: Int,
    alive_keys: Ref(List(String)),
  )
}

// --- History Backends ---

/// Read the current browser URL (`pathname + search`) from `window.location` via `lui_dom_ffi.mjs`.
pub fn current_browser_url() -> String {
  ffi_get_pathname() <> ffi_get_search()
}

/// Build a `HistoryPort` backed by the browser History API (`lui_dom_ffi.mjs`, pathname + search).
pub fn browser_history() -> HistoryPort {
  let initial = current_browser_url()
  let entries_ref = ffi.new_ref([initial])
  let index_ref = ffi.new_ref(0)
  let pop_listener_ref: Ref(Option(fn(String, Option(Int)) -> Bool)) =
    ffi.new_ref(None)

  HistoryPort(
    current_url: current_browser_url,
    push: fn(url) {
      let idx = ffi.get_ref(index_ref)
      let kept = list.take(from: ffi.get_ref(entries_ref), up_to: idx + 1)
      ffi.set_ref(entries_ref, list.append(kept, [url]))
      ffi.set_ref(index_ref, idx + 1)
      ffi_push_state(url)
    },
    replace: fn(url) {
      let idx = ffi.get_ref(index_ref)
      let updated = replace_at(ffi.get_ref(entries_ref), idx, url)
      ffi.set_ref(entries_ref, updated)
      ffi_replace_state(url)
    },
    go: fn(delta) {
      let entries = ffi.get_ref(entries_ref)
      let cur_idx = ffi.get_ref(index_ref)
      let next_idx = cur_idx + delta
      case list_at(entries, next_idx) {
        None -> False
        Some(target_url) -> {
          ffi.set_ref(index_ref, next_idx)
          let accepted = case ffi.get_ref(pop_listener_ref) {
            Some(cb) -> cb(target_url, Some(next_idx))
            None -> True
          }
          case accepted {
            True -> {
              ffi_replace_state(target_url)
              True
            }
            False -> {
              case ffi.get_ref(index_ref) == next_idx {
                True -> ffi.set_ref(index_ref, cur_idx)
                False -> Nil
              }
              False
            }
          }
        }
      }
    },
    listen: fn(on_pop) {
      ffi.set_ref(pop_listener_ref, Some(on_pop))
      let unsub =
        ffi_on_popstate(fn(url) {
          let entries = ffi.get_ref(entries_ref)
          let cur_idx = ffi.get_ref(index_ref)
          let matched_idx = find_last_index(entries, url)
          let candidate_idx = option.unwrap(matched_idx, or: cur_idx)
          case on_pop(url, Some(candidate_idx)) {
            True ->
              case matched_idx {
                Some(i) -> ffi.set_ref(index_ref, i)
                None ->
                  ffi.set_ref(entries_ref, replace_at(entries, cur_idx, url))
              }
            False -> {
              let prev_url = option.unwrap(list_at(entries, cur_idx), or: "/")
              ffi_replace_state(prev_url)
            }
          }
        })
      fn() {
        ffi.set_ref(pop_listener_ref, None)
        unsub()
      }
    },
  )
}

/// Build a pure in-memory `HistoryPort` initialized at `initial_url`.
pub fn memory_history(initial_url: String) -> HistoryPort {
  let #(port, _entries, _idx, _sim) = build_memory_history(initial_url)
  port
}

fn build_memory_history(
  initial_url: String,
) -> #(HistoryPort, fn() -> List(String), fn() -> Int, fn(String) -> Nil) {
  let normalized = normalize_url_string(initial_url)
  let entries_ref = ffi.new_ref([normalized])
  let index_ref = ffi.new_ref(0)
  let listener_ref: Ref(Option(fn(String, Option(Int)) -> Bool)) =
    ffi.new_ref(None)

  let port =
    HistoryPort(
      current_url: fn() {
        let entries = ffi.get_ref(entries_ref)
        let idx = ffi.get_ref(index_ref)
        option.unwrap(list_at(entries, idx), or: "/")
      },
      push: fn(url) {
        let clean = normalize_url_string(url)
        let idx = ffi.get_ref(index_ref)
        let kept = list.take(from: ffi.get_ref(entries_ref), up_to: idx + 1)
        ffi.set_ref(entries_ref, list.append(kept, [clean]))
        ffi.set_ref(index_ref, idx + 1)
      },
      replace: fn(url) {
        let clean = normalize_url_string(url)
        let idx = ffi.get_ref(index_ref)
        ffi.set_ref(
          entries_ref,
          replace_at(ffi.get_ref(entries_ref), idx, clean),
        )
      },
      go: fn(delta) {
        let entries = ffi.get_ref(entries_ref)
        let cur_idx = ffi.get_ref(index_ref)
        let next_idx = cur_idx + delta
        case list_at(entries, next_idx) {
          None -> False
          Some(target_url) -> {
            ffi.set_ref(index_ref, next_idx)
            let accepted = case ffi.get_ref(listener_ref) {
              Some(cb) -> cb(target_url, Some(next_idx))
              None -> True
            }
            case accepted {
              True -> True
              False -> {
                case ffi.get_ref(index_ref) == next_idx {
                  True -> ffi.set_ref(index_ref, cur_idx)
                  False -> Nil
                }
                False
              }
            }
          }
        }
      },
      listen: fn(on_pop) {
        ffi.set_ref(listener_ref, Some(on_pop))
        fn() { ffi.set_ref(listener_ref, None) }
      },
    )

  let get_entries = fn() { ffi.get_ref(entries_ref) }
  let get_index = fn() { ffi.get_ref(index_ref) }
  let simulate_pop = fn(url) {
    let clean = normalize_url_string(url)
    let entries = ffi.get_ref(entries_ref)
    let cur_idx = ffi.get_ref(index_ref)
    let matched_idx = find_last_index(entries, clean)
    let candidate_idx = option.unwrap(matched_idx, or: cur_idx)
    let accepted = case ffi.get_ref(listener_ref) {
      Some(cb) -> cb(clean, Some(candidate_idx))
      None -> True
    }
    case accepted {
      True ->
        case matched_idx {
          Some(i) -> ffi.set_ref(index_ref, i)
          None -> ffi.set_ref(entries_ref, replace_at(entries, cur_idx, clean))
        }
      False -> Nil
    }
  }

  #(port, get_entries, get_index, simulate_pop)
}

// --- Router Constructors ---

/// Create a `Router(a)` over any `HistoryPort`.
pub fn make(routes: Route(a), history: HistoryPort, fallback: a) -> Router(a) {
  create_router(routes, history, fallback, False)
}

/// Create a browser-backed `Router(a)` synced with `window.location` and `popstate`.
pub fn browser(routes: Route(a), fallback: a) -> Router(a) {
  create_router(routes, browser_history(), fallback, False)
}

/// Create an in-memory `Router(a)` starting at `initial_url`.
pub fn memory(routes: Route(a), initial_url: String, fallback: a) -> Router(a) {
  create_router(routes, memory_history(initial_url), fallback, False)
}

/// Create an in-memory `Router(a)` starting from a typed `initial_route`.
pub fn from_route(routes: Route(a), initial_route: a) -> Router(a) {
  let initial_url = route.print_url(routes, initial_route)
  create_router(routes, memory_history(initial_url), initial_route, False)
}

/// Create a read-only static `Router(a)` for SSR (all navigation commands return `Blocked`).
pub fn static(routes: Route(a), url: String, fallback: a) -> Router(a) {
  create_router(routes, memory_history(url), fallback, True)
}

/// Shared-state channel key for sharing a `Router(a)` down a component tree.
pub fn shared_key() -> SharedKey(Router(a), Nil) {
  step.shared_key("lui/router:instance")
}

fn create_router(
  routes: Route(a),
  history: HistoryPort,
  fallback: a,
  is_static: Bool,
) -> Router(a) {
  let initial_raw = history.current_url()
  let #(initial_url, initial_hash) = split_url_and_hash_for(routes, initial_raw)
  let initial_route =
    option.unwrap(route.parse_url(routes, initial_raw), or: fallback)
  let initial_loc =
    Location(
      route: initial_route,
      url: initial_url,
      hash: initial_hash,
      action: NavInitial,
      seq: 0,
      index: 0,
    )

  let loc_ref = ffi.new_ref(initial_loc)
  let subs = ffi.map_new()
  let blocks_ref = ffi.new_ref([])
  let unlisten_ref = ffi.new_ref(noop)
  let disposed_ref = ffi.new_ref(False)

  let router =
    Router(
      id: "router:" <> int.to_string(ffi.next_uid()),
      routes: routes,
      fallback: fallback,
      history: history,
      is_static: is_static,
      location: loc_ref,
      subscribers: subs,
      blocks: blocks_ref,
      unlisten: unlisten_ref,
      disposed: disposed_ref,
    )

  case is_static {
    True -> router
    False -> {
      let unsub =
        history.listen(fn(pop_raw, opt_index) {
          handle_pop(router, pop_raw, opt_index)
        })
      ffi.set_ref(unlisten_ref, unsub)
      router
    }
  }
}

// --- TestRouter (In-Memory Unit Testing Harness) ---

/// Create an in-memory `TestRouter(a)` starting at `initial_url` for unit tests.
pub fn new_test_router(
  routes: Route(a),
  initial_url: String,
  fallback: a,
) -> TestRouter(a) {
  let #(port, get_entries, get_index, simulate_pop) =
    build_memory_history(initial_url)
  let r = make(routes, port, fallback)
  TestRouter(
    router: r,
    history_entries: get_entries,
    history_index: get_index,
    simulate_pop: simulate_pop,
  )
}

/// Create an in-memory `TestRouter(a)` starting from a typed `initial_route`.
pub fn test_router_from_route(
  routes: Route(a),
  initial_route: a,
) -> TestRouter(a) {
  let initial_url = route.print_url(routes, initial_route)
  new_test_router(routes, initial_url, initial_route)
}

/// Read the current `Location(a)` of a `TestRouter(a)`.
pub fn test_current(tr: TestRouter(a)) -> Location(a) {
  current(tr.router)
}

/// Read all URLs recorded in the `TestRouter`'s history stack.
pub fn test_history(tr: TestRouter(a)) -> List(String) {
  tr.history_entries()
}

/// Read the active cursor index inside the `TestRouter`'s history stack.
pub fn test_index(tr: TestRouter(a)) -> Int {
  tr.history_index()
}

/// Simulate a browser `popstate` transition to `url` on a `TestRouter`.
pub fn test_pop_url(tr: TestRouter(a), url: String) -> Nil {
  tr.simulate_pop(url)
}

// --- Navigation Operations ---

/// Read the current `Location(a)` of `router`.
pub fn current(router: Router(a)) -> Location(a) {
  ffi.get_ref(router.location)
}

/// Navigate by pushing a typed route onto history.
pub fn push(router: Router(a), target: a) -> Outcome {
  let url = route.print_url(router.routes, target)
  navigate_internal(router, target, url, "", False)
}

/// Navigate by replacing the current history entry with a typed route.
pub fn replace(router: Router(a), target: a) -> Outcome {
  let url = route.print_url(router.routes, target)
  navigate_internal(router, target, url, "", True)
}

/// Navigate by pushing a raw URL or path string (`href`).
pub fn push_href(router: Router(a), href: String) -> Outcome {
  navigate_href(router, href, False)
}

/// Navigate by replacing the current history entry with a raw URL or path string (`href`).
pub fn replace_href(router: Router(a), href: String) -> Outcome {
  navigate_href(router, href, True)
}

/// Update query parameters on the current route without firing navigation blockers.
///
/// Returns `PatchStale` if `next_route` no longer matches the current route's path.
pub fn patch_search(
  router: Router(a),
  next_route: a,
  replace_history: Bool,
) -> PatchOutcome {
  case router.is_static || ffi.get_ref(router.disposed) {
    True -> PatchBlocked
    False -> {
      let cur = ffi.get_ref(router.location)
      let cur_path = route.print_path(router.routes, cur.route)
      let next_path = route.print_path(router.routes, next_route)
      case cur_path == next_path {
        False -> PatchStale
        True -> {
          let next_url = route.print_url(router.routes, next_route)
          let full = next_url <> cur.hash
          let #(next_index, action) = case replace_history {
            True -> {
              router.history.replace(full)
              #(cur.index, NavReplace)
            }
            False -> {
              router.history.push(full)
              #(cur.index + 1, NavPush)
            }
          }
          let next_loc =
            Location(
              route: next_route,
              url: next_url,
              hash: cur.hash,
              action: action,
              seq: cur.seq + 1,
              index: next_index,
            )
          commit_location(router, next_loc)
          PatchNavigated
        }
      }
    }
  }
}

/// Move one entry backward in history (`go(router, -1)`).
pub fn back(router: Router(a)) -> Outcome {
  go(router, -1)
}

/// Move one entry forward in history (`go(router, 1)`).
pub fn forward(router: Router(a)) -> Outcome {
  go(router, 1)
}

/// Move `delta` entries through history (negative = back, positive = forward).
pub fn go(router: Router(a), delta: Int) -> Outcome {
  case router.is_static || ffi.get_ref(router.disposed) {
    True -> Blocked
    False ->
      case delta == 0 {
        True -> Navigated
        False -> {
          let cur = ffi.get_ref(router.location)
          let target_index = cur.index + delta
          case target_index < 0 {
            True -> Blocked
            False ->
              case notify_newest_block(router, AttemptGo(index: target_index)) {
                True -> Blocked
                False ->
                  case router.history.go(delta) {
                    True -> Navigated
                    False -> Blocked
                  }
              }
          }
        }
      }
  }
}

/// Register a navigation blocker (e.g. unsaved form guard).
///
/// Only the most recently registered blocker receives `on_attempt` when navigation is intercepted.
/// Returns a release function that removes this blocker.
pub fn block(
  router: Router(a),
  key: String,
  on_attempt: fn(Attempt) -> Nil,
) -> fn() -> Nil {
  let id = ffi.next_uid()
  let entry = BlockEntry(id: id, key: key, on_attempt: on_attempt)
  ffi.set_ref(router.blocks, [entry, ..ffi.get_ref(router.blocks)])
  fn() {
    let remaining =
      list.filter(ffi.get_ref(router.blocks), fn(b) { b.id != id })
    ffi.set_ref(router.blocks, remaining)
  }
}

/// Return `True` if at least one navigation blocker is currently active on `router`.
pub fn is_blocked(router: Router(a)) -> Bool {
  case ffi.get_ref(router.blocks) {
    [] -> False
    [_, ..] -> True
  }
}

/// Return the keys of all currently active navigation blockers (newest first).
pub fn block_keys(router: Router(a)) -> List(String) {
  list.map(ffi.get_ref(router.blocks), fn(b) { b.key })
}

/// Retry a previously blocked `Attempt` (typically after releasing the blocker).
pub fn retry(router: Router(a), attempt: Attempt) -> Outcome {
  case attempt {
    AttemptNavigate(href: href, replace: is_replace) ->
      navigate_href(router, href, is_replace)
    AttemptLoad(href: href) -> navigate_href(router, href, False)
    AttemptGo(index: target) -> {
      let cur = ffi.get_ref(router.location)
      go(router, target - cur.index)
    }
  }
}

/// Dispose the router, detaching history listeners and clearing subscribers/blockers.
pub fn dispose(router: Router(a)) -> Nil {
  case ffi.get_ref(router.disposed) {
    True -> Nil
    False -> {
      ffi.set_ref(router.disposed, True)
      let unsub = ffi.get_ref(router.unlisten)
      ffi.set_ref(router.unlisten, noop)
      unsub()
      ffi.map_clear(router.subscribers)
      ffi.set_ref(router.blocks, [])
    }
  }
}

// --- Subscriptions & Commands ---

/// Subscribe imperatively to location transitions on `router`. Returns an unsubscribe thunk.
pub fn listen(
  router: Router(a),
  on_change: fn(Location(a)) -> Nil,
) -> fn() -> Nil {
  let sub_id = ffi.next_uid()
  ffi.map_set(router.subscribers, sub_id, on_change)
  fn() {
    let _ = ffi.map_delete(router.subscribers, sub_id)
    Nil
  }
}

/// Keyed `Subscription(msg)` delivering `Location(a)` updates from `router` without stale closures.
pub fn subscription(
  router: Router(a),
  to_msg: fn(Location(a)) -> msg,
) -> Subscription(msg) {
  subscription.make("lui/router", router.id, fn(dispatch) {
    listen(router, dispatch)
  })
  |> subscription.map(to_msg)
}

/// Browser `popstate` subscription using `lui_dom_ffi.mjs`, emitting raw URL strings (`pathname + search`).
pub fn browser_location_subscription(
  to_msg: fn(String) -> msg,
) -> Subscription(msg) {
  subscription.make("lui/router:browser-location", "popstate", fn(dispatch) {
    ffi_on_popstate(dispatch)
  })
  |> subscription.map(to_msg)
}

/// Browser `popstate` subscription parsed through `routes` with `fallback` for unmatched paths.
pub fn browser_route_subscription(
  routes: Route(a),
  fallback: a,
  to_msg: fn(a) -> msg,
) -> Subscription(msg) {
  subscription.make("lui/router:browser-route", "popstate", fn(dispatch) {
    ffi_on_popstate(dispatch)
  })
  |> subscription.map(fn(url) {
    let parsed = option.unwrap(route.parse_url(routes, url), or: fallback)
    to_msg(parsed)
  })
}

/// Command (`OnWork`) that pushes `target` onto `router` and reports `Outcome`.
pub fn push_cmd(
  router: Router(a),
  target: a,
  to_msg: fn(Outcome) -> msg,
) -> Command(msg) {
  command.task("router:push", fn(dispatch) {
    dispatch(to_msg(push(router, target)))
  })
  |> command.on_work
}

/// Command (`OnWork`) that replaces the current entry with `target` and reports `Outcome`.
pub fn replace_cmd(
  router: Router(a),
  target: a,
  to_msg: fn(Outcome) -> msg,
) -> Command(msg) {
  command.task("router:replace", fn(dispatch) {
    dispatch(to_msg(replace(router, target)))
  })
  |> command.on_work
}

/// Command (`OnWork`) that navigates backward one entry and reports `Outcome`.
pub fn back_cmd(router: Router(a), to_msg: fn(Outcome) -> msg) -> Command(msg) {
  command.task("router:back", fn(dispatch) { dispatch(to_msg(back(router))) })
  |> command.on_work
}

/// Command (`OnWork`) that navigates forward one entry and reports `Outcome`.
pub fn forward_cmd(
  router: Router(a),
  to_msg: fn(Outcome) -> msg,
) -> Command(msg) {
  command.task("router:forward", fn(dispatch) {
    dispatch(to_msg(forward(router)))
  })
  |> command.on_work
}

/// Command (`OnWork`) that moves `delta` entries through history and reports `Outcome`.
pub fn go_cmd(
  router: Router(a),
  delta: Int,
  to_msg: fn(Outcome) -> msg,
) -> Command(msg) {
  command.task("router:go", fn(dispatch) { dispatch(to_msg(go(router, delta))) })
  |> command.on_work
}

/// Fire-and-forget silent `OnWork` command pushing `target` onto `router`.
pub fn push_noop(router: Router(a), target: a) -> Command(msg) {
  command.noop_task("router:push", fn() {
    let _ = push(router, target)
    Nil
  })
  |> command.on_work
}

/// Fire-and-forget silent `OnWork` command replacing the current route on `router`.
pub fn replace_noop(router: Router(a), target: a) -> Command(msg) {
  command.noop_task("router:replace", fn() {
    let _ = replace(router, target)
    Nil
  })
  |> command.on_work
}

/// Fire-and-forget silent `OnWork` command navigating backward on `router`.
pub fn back_noop(router: Router(a)) -> Command(msg) {
  command.noop_task("router:back", fn() {
    let _ = back(router)
    Nil
  })
  |> command.on_work
}

/// Direct browser history push command (`window.history.pushState` via `lui_dom_ffi.mjs`).
pub fn browser_push_cmd(url: String) -> Command(msg) {
  command.noop_task("router:browser-push", fn() { ffi_push_state(url) })
  |> command.on_work
}

/// Direct browser history replace command (`window.history.replaceState` via `lui_dom_ffi.mjs`).
pub fn browser_replace_cmd(url: String) -> Command(msg) {
  command.noop_task("router:browser-replace", fn() { ffi_replace_state(url) })
  |> command.on_work
}

// --- Link Click Interception Helpers ---

/// Print a safe `href` URL string for an anchor element targeting `target`.
pub fn link_href(routes: Route(a), target: a) -> String {
  let printed = route.print_url(routes, target)
  case ffi.is_blocked_url(printed) {
    True -> "/"
    False -> printed
  }
}

/// Return `True` if a click `EventPayload` is an unmodified primary-button click
/// that should be intercepted for client-side navigation (leaving Cmd/Ctrl/Shift/Alt
/// and middle/right clicks to native browser behavior).
pub fn should_intercept_click(payload: EventPayload) -> Bool {
  case payload {
    PointerPayload(
      button: 0,
      alt_key: False,
      ctrl_key: False,
      meta_key: False,
      shift_key: False,
      ..,
    ) -> True
    EmptyPayload -> True
    _ -> False
  }
}

/// Build a `click` `EventHandler(msg)` that intercepts unmodified primary-button clicks
/// (preventing default browser navigation via `PreventOnHandled`) and dispatches `msg`.
pub fn navigate_on_click(msg: msg) -> EventHandler(msg) {
  let opts =
    EventOptions(
      ..view.default_event_options(),
      prevent_default: PreventOnHandled,
    )
  EventHandler(event: "click", options: opts, handler: fn(payload) {
    case should_intercept_click(payload) {
      True -> Some(msg)
      False -> None
    }
  })
}

/// Pipeable helper attaching both `href` and `navigate_on_click` onto an anchor `Node(msg)`.
pub fn link(
  node: Node(msg),
  routes: Route(a),
  target: a,
  on_navigate: fn(a) -> msg,
) -> Node(msg) {
  node
  |> view.with_attr("href", link_href(routes, target))
  |> view.with_event(navigate_on_click(on_navigate(target)))
}

// --- RouteStack Keep-Alive Screen Stack ---

/// Initialize a `RouteStack` with a single root screen (`id: 0`).
pub fn stack_init(initial_route: a) -> RouteStack(a) {
  let entries = [StackEntry(id: 0, route: initial_route)]
  RouteStack(
    entries: entries,
    next_id: 1,
    alive_keys: ffi.new_ref([stack_keep_key(0)]),
  )
}

/// Return all currently active stack entries in bottom-to-top order.
pub fn stack_entries(stack: RouteStack(a)) -> List(StackEntry(a)) {
  stack.entries
}

/// Return the topmost (visible) screen entry in the stack.
pub fn stack_top(stack: RouteStack(a)) -> Option(StackEntry(a)) {
  case list.last(stack.entries) {
    Ok(top) -> Some(top)
    Error(Nil) -> None
  }
}

/// Return the number of mounted/kept screens in `stack`.
pub fn stack_depth(stack: RouteStack(a)) -> Int {
  list.length(stack.entries)
}

/// Return `True` if a screen with keep-alive `id` is currently present in `stack`.
pub fn stack_contains_id(stack: RouteStack(a), id: Int) -> Bool {
  list.any(stack.entries, fn(e) { e.id == id })
}

/// Push a new screen onto the top of `stack`, keeping covered screens parked alive.
pub fn stack_push(stack: RouteStack(a), target: a) -> RouteStack(a) {
  let entry = StackEntry(id: stack.next_id, route: target)
  update_stack(
    list.append(stack.entries, [entry]),
    stack.next_id + 1,
    stack.alive_keys,
  )
}

/// Replace the top screen of `stack`, reusing its keep-alive `id` if the path did not change.
pub fn stack_replace(
  stack: RouteStack(a),
  routes: Route(a),
  target: a,
) -> RouteStack(a) {
  let depth = list.length(stack.entries)
  case depth {
    0 -> stack_init(target)
    _ -> {
      let prefix = list.take(from: stack.entries, up_to: depth - 1)
      case list.last(stack.entries) {
        Ok(top) -> {
          let same_screen =
            route.print_path(routes, top.route)
            == route.print_path(routes, target)
          case same_screen {
            True ->
              update_stack(
                list.append(prefix, [StackEntry(id: top.id, route: target)]),
                stack.next_id,
                stack.alive_keys,
              )
            False ->
              update_stack(
                list.append(prefix, [
                  StackEntry(id: stack.next_id, route: target),
                ]),
                stack.next_id + 1,
                stack.alive_keys,
              )
          }
        }
        Error(Nil) -> stack_init(target)
      }
    }
  }
}

/// Pop the top screen from `stack` (never pops below the root screen).
pub fn stack_pop(stack: RouteStack(a)) -> RouteStack(a) {
  let depth = list.length(stack.entries)
  case depth <= 1 {
    True -> stack
    False ->
      update_stack(
        list.take(from: stack.entries, up_to: depth - 1),
        stack.next_id,
        stack.alive_keys,
      )
  }
}

/// Synchronize a `RouteStack` with a `Router` `Location(a)` transition (ported from `RouterStack.follow`).
///
/// Truncates entries above `location.index` and reuses the existing screen's keep-alive `id`
/// whenever the entry at `location.index` shares the same printed path.
pub fn stack_follow(
  routes: Route(a),
  stack: RouteStack(a),
  location: Location(a),
) -> RouteStack(a) {
  let idx = int.max(0, location.index)
  let prefix = list.take(from: stack.entries, up_to: idx)
  case list_at(stack.entries, idx) {
    Some(existing) -> {
      let same_screen =
        route.print_path(routes, existing.route)
        == route.print_path(routes, location.route)
      case same_screen {
        True ->
          update_stack(
            list.append(prefix, [
              StackEntry(id: existing.id, route: location.route),
            ]),
            stack.next_id,
            stack.alive_keys,
          )
        False ->
          update_stack(
            list.append(prefix, [
              StackEntry(id: stack.next_id, route: location.route),
            ]),
            stack.next_id + 1,
            stack.alive_keys,
          )
      }
    }
    None ->
      update_stack(
        list.append(prefix, [
          StackEntry(id: stack.next_id, route: location.route),
        ]),
        stack.next_id + 1,
        stack.alive_keys,
      )
  }
}

/// Render the active top screen of `stack` wrapped in `view.KeepAlive`, parking all
/// covered entries still in `stack` and automatically evicting popped entries.
pub fn render_stack(
  stack: RouteStack(a),
  render_screen: fn(StackEntry(a)) -> Node(msg),
) -> Node(msg) {
  let current_keys = list.map(stack.entries, fn(e) { stack_keep_key(e.id) })
  ffi.set_ref(stack.alive_keys, current_keys)
  case stack_top(stack) {
    None -> view.empty()
    Some(top) -> {
      let alive_ref = stack.alive_keys
      KeepAlive(
        key: stack_keep_key(top.id),
        policy: KeepWhen(fn(k, _model, _props) {
          list.contains(ffi.get_ref(alive_ref), any: k)
        }),
        child: render_screen(top),
      )
    }
  }
}

fn update_stack(
  entries: List(StackEntry(a)),
  next_id: Int,
  alive_keys: Ref(List(String)),
) -> RouteStack(a) {
  ffi.set_ref(alive_keys, list.map(entries, fn(e) { stack_keep_key(e.id) }))
  RouteStack(entries: entries, next_id: next_id, alive_keys: alive_keys)
}

fn stack_keep_key(id: Int) -> String {
  "route-stack:" <> int.to_string(id)
}

// --- Internal Helpers ---

fn noop() -> Nil {
  Nil
}

fn navigate_href(
  router: Router(a),
  raw_href: String,
  is_replace: Bool,
) -> Outcome {
  let #(clean_url, hash) = split_url_and_hash_for(router.routes, raw_href)
  let parsed =
    option.unwrap(route.parse_url(router.routes, raw_href), or: router.fallback)
  navigate_internal(router, parsed, clean_url, hash, is_replace)
}

fn navigate_internal(
  router: Router(a),
  target: a,
  clean_url: String,
  hash: String,
  is_replace: Bool,
) -> Outcome {
  case router.is_static || ffi.get_ref(router.disposed) {
    True -> Blocked
    False -> {
      let full_href = clean_url <> hash
      case
        notify_newest_block(
          router,
          AttemptNavigate(href: full_href, replace: is_replace),
        )
      {
        True -> Blocked
        False -> {
          let cur = ffi.get_ref(router.location)
          case cur.url == clean_url && cur.hash == hash && cur.route == target {
            True -> Navigated
            False -> {
              let #(next_index, action) = case is_replace {
                True -> {
                  router.history.replace(full_href)
                  #(cur.index, NavReplace)
                }
                False -> {
                  router.history.push(full_href)
                  #(cur.index + 1, NavPush)
                }
              }
              let next_loc =
                Location(
                  route: target,
                  url: clean_url,
                  hash: hash,
                  action: action,
                  seq: cur.seq + 1,
                  index: next_index,
                )
              commit_location(router, next_loc)
              Navigated
            }
          }
        }
      }
    }
  }
}

fn handle_pop(
  router: Router(a),
  raw_url: String,
  opt_index: Option(Int),
) -> Bool {
  case ffi.get_ref(router.disposed) {
    True -> False
    False -> {
      let cur = ffi.get_ref(router.location)
      let next_index = option.unwrap(opt_index, or: cur.index)
      case notify_newest_block(router, AttemptGo(index: next_index)) {
        True -> False
        False -> {
          let #(clean_url, hash) =
            split_url_and_hash_for(router.routes, raw_url)
          let parsed =
            option.unwrap(
              route.parse_url(router.routes, raw_url),
              or: router.fallback,
            )
          let next_loc =
            Location(
              route: parsed,
              url: clean_url,
              hash: hash,
              action: NavPop,
              seq: cur.seq + 1,
              index: next_index,
            )
          commit_location(router, next_loc)
          True
        }
      }
    }
  }
}

fn commit_location(router: Router(a), next_loc: Location(a)) -> Nil {
  ffi.set_ref(router.location, next_loc)
  let cbs = ffi.map_values(router.subscribers)
  list.each(cbs, fn(cb) { cb(next_loc) })
}

fn notify_newest_block(router: Router(a), attempt: Attempt) -> Bool {
  case ffi.get_ref(router.blocks) {
    [] -> False
    [newest, ..] -> {
      newest.on_attempt(attempt)
      True
    }
  }
}

fn normalize_url_string(raw: String) -> String {
  case raw {
    "" -> "/"
    s -> s
  }
}

fn split_url_and_hash_for(routes: Route(a), raw: String) -> #(String, String) {
  let clean = normalize_url_string(raw)
  case route.base(routes) == "#" {
    True -> #(clean, "")
    False ->
      case string.split_once(clean, on: "#") {
        Ok(#(before, h)) -> {
          let url_part = case before {
            "" -> "/"
            other -> other
          }
          #(url_part, "#" <> h)
        }
        Error(Nil) -> #(clean, "")
      }
  }
}

fn list_at(items: List(a), index: Int) -> Option(a) {
  case index < 0 {
    True -> None
    False -> list_at_loop(items, index)
  }
}

fn list_at_loop(items: List(a), remaining: Int) -> Option(a) {
  case items, remaining {
    [], _ -> None
    [head, ..], 0 -> Some(head)
    [_, ..tail], n -> list_at_loop(tail, n - 1)
  }
}

fn replace_at(items: List(a), index: Int, value: a) -> List(a) {
  list.index_map(items, fn(item, i) {
    case i == index {
      True -> value
      False -> item
    }
  })
}

fn find_last_index(items: List(a), target: a) -> Option(Int) {
  list.index_fold(over: items, from: None, with: fn(acc, item, i) {
    case item == target {
      True -> Some(i)
      False -> acc
    }
  })
}
