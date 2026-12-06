import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import lui/command.{type Command}
import lui/internal/ffi.{type MutMap, type Ref}
import lui/route.{type Route}
import lui/step.{type SharedKey}
import lui/subscription.{type Subscription}
import lui/view.{
  type EventHandler, type EventPayload, type Node, EmptyPayload, EventHandler,
  EventOptions, PointerPayload, PreventOnHandled,
}

// --- Browser DOM History FFI (`src/lui_dom_ffi.mjs`) ---

type Stamp =
  #(String, String, Int)

type ObservedEntry =
  #(String, Option(Stamp))

type ManagedEntry =
  #(String, Stamp)

@external(javascript, "../lui_dom_ffi.mjs", "history_open")
fn history_open() -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_current")
fn history_current() -> Result(ObservedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_push")
fn history_push(url: String) -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_replace")
fn history_replace(url: String) -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_go")
fn history_go(delta: Int) -> Result(Nil, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_listen")
fn history_listen(
  on_pop: fn(ObservedEntry) -> Nil,
) -> Result(fn() -> Nil, String)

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
  /// Native traversal was requested; the next location, if any, arrives via `popstate`.
  Requested
}

pub type NavigationError {
  Unprintable(route.PrintError)
  UnsafeUrl
  HistoryError(String)
}

pub type NavigationResult =
  Result(Outcome, NavigationError)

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

pub type EntryId {
  EntryId(lineage: String, key: String, index: Int)
}

pub type HistoryEntry {
  HistoryEntry(url: String, id: Option(EntryId))
}

pub type Traversal {
  Traversed
  BlockedTraversal
  RequestedTraversal
}

/// Host history backend abstraction (implemented by `browser_history`, `memory_history`,
/// or custom native/test history drivers).
///
/// The `listen` callback returns `False` to reject a pop the backend can reverse.
pub type HistoryPort {
  HistoryPort(
    open: fn() -> Result(HistoryEntry, String),
    push: fn(String) -> Result(HistoryEntry, String),
    replace: fn(String) -> Result(HistoryEntry, String),
    go: fn(Int) -> Result(Traversal, String),
    listen: fn(fn(HistoryEntry) -> Bool) -> Result(fn() -> Nil, String),
  )
}

type BlockEntry {
  BlockEntry(id: Int, key: String, on_attempt: fn(Attempt) -> Nil)
}

type PendingPop {
  PendingPop(
    entry: HistoryEntry,
    target_index: Int,
    seq: Int,
    accepted: Ref(Bool),
    blocker_id: Int,
  )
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
    entry_id: Ref(Option(EntryId)),
    pending_pop: Ref(Option(PendingPop)),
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

type BrowserCursor {
  BrowserCursor(
    entry: Option(EntryId),
    expected_pop: Option(EntryId),
    committed_revision: Int,
    pop_revision: Option(Int),
    queued_go: Option(Int),
  )
}

/// Read `pathname + search + hash`, or `/` when there is no browser location.
pub fn current_browser_url() -> String {
  case history_current() {
    Ok(#(url, _)) -> url
    Error(_) -> "/"
  }
}

/// Build a native history adapter. Entry stamps, not URLs, identify traversal targets.
pub fn browser_history() -> HistoryPort {
  let cursor = ffi.new_ref(BrowserCursor(None, None, 0, None, None))
  let listener = ffi.new_ref(None)
  HistoryPort(
    open: fn() { record_browser_entry(cursor, history_open()) },
    push: fn(url) { record_browser_entry(cursor, history_push(url)) },
    replace: fn(url) { record_browser_entry(cursor, history_replace(url)) },
    go: fn(delta) {
      case delta == 0 {
        True -> {
          use _ <- result.try(history_go(delta))
          Ok(RequestedTraversal)
        }
        False -> {
          let current = ffi.get_ref(cursor)
          case current.pop_revision {
            Some(pop_rev) if pop_rev == current.committed_revision -> {
              // Inside an un-superseded pop callback: defer the traversal until
              // pop acceptance or rejected-pop compensation completes.
              ffi.set_ref(
                cursor,
                BrowserCursor(..current, queued_go: Some(delta)),
              )
              Ok(RequestedTraversal)
            }
            Some(_) | None -> {
              use _ <- result.try(history_go(delta))
              Ok(RequestedTraversal)
            }
          }
        }
      }
    },
    listen: fn(on_pop) {
      case ffi.get_ref(listener) {
        Some(#(_, unsubscribe)) -> {
          ffi.set_ref(listener, None)
          supersede_browser_listener(cursor)
          unsubscribe()
        }
        None -> Nil
      }
      let token = ffi.next_uid()
      use unsubscribe <- result.try(
        history_listen(fn(observed) {
          case ffi.get_ref(listener) {
            Some(#(active, _)) if active == token ->
              observe_browser_pop(cursor, observed, on_pop)
            Some(_) | None -> Nil
          }
        }),
      )
      ffi.set_ref(listener, Some(#(token, unsubscribe)))
      Ok(fn() {
        case ffi.get_ref(listener) {
          Some(#(active, _)) if active == token -> {
            ffi.set_ref(listener, None)
            supersede_browser_listener(cursor)
            unsubscribe()
          }
          Some(_) | None -> Nil
        }
      })
    },
  )
}

fn supersede_browser_listener(cursor: Ref(BrowserCursor)) -> Nil {
  let current = ffi.get_ref(cursor)
  ffi.set_ref(
    cursor,
    BrowserCursor(
      entry: current.entry,
      expected_pop: None,
      committed_revision: current.committed_revision + 1,
      pop_revision: None,
      queued_go: None,
    ),
  )
}

fn entry_id(stamp: Stamp) -> EntryId {
  let #(lineage, key, index) = stamp
  EntryId(lineage, key, index)
}

fn record_browser_entry(
  cursor: Ref(BrowserCursor),
  outcome: Result(ManagedEntry, String),
) -> Result(HistoryEntry, String) {
  use #(url, stamp) <- result.try(outcome)
  let id = Some(entry_id(stamp))
  let revision = ffi.get_ref(cursor).committed_revision + 1
  ffi.set_ref(cursor, BrowserCursor(id, None, revision, None, None))
  Ok(HistoryEntry(url, id))
}

fn observe_browser_pop(
  cursor: Ref(BrowserCursor),
  observed: ObservedEntry,
  on_pop: fn(HistoryEntry) -> Bool,
) -> Nil {
  let #(url, stamp) = observed
  let popped = option.map(stamp, entry_id)
  let previous = ffi.get_ref(cursor)
  let revision = previous.committed_revision + 1
  case is_expected_echo(previous.expected_pop, popped) {
    True -> {
      ffi.set_ref(cursor, BrowserCursor(popped, None, revision, None, None))
      case previous.queued_go {
        Some(delta) -> {
          let _ = history_go(delta)
          Nil
        }
        None -> Nil
      }
    }
    False -> {
      ffi.set_ref(
        cursor,
        BrowserCursor(popped, None, revision, Some(revision), None),
      )
      let outcome =
        ffi.try_finally(
          fn() { ffi.try_call(fn() { on_pop(HistoryEntry(url, popped)) }) },
          fn() {
            let cur = ffi.get_ref(cursor)
            case cur.pop_revision {
              Some(pop_rev) if pop_rev == revision ->
                ffi.set_ref(cursor, BrowserCursor(..cur, pop_revision: None))
              Some(_) | None -> Nil
            }
          },
        )
      let accepted = case outcome {
        Ok(value) -> value
        Error(_) -> False
      }
      let after = ffi.get_ref(cursor)
      case after.committed_revision != revision {
        True -> Nil
        False ->
          case accepted {
            True -> {
              ffi.set_ref(
                cursor,
                BrowserCursor(popped, None, revision, None, None),
              )
              case after.queued_go {
                Some(delta) -> {
                  let _ = history_go(delta)
                  Nil
                }
                None -> Nil
              }
            }
            False ->
              case previous.entry, popped {
                Some(from), Some(to)
                  if from.lineage == to.lineage && from.index != to.index
                -> {
                  let comp_delta = from.index - to.index
                  let next_go = case after.queued_go {
                    Some(delta) if delta - comp_delta != 0 ->
                      Some(delta - comp_delta)
                    Some(_) | None -> None
                  }
                  case history_go(comp_delta) {
                    Ok(Nil) ->
                      ffi.set_ref(
                        cursor,
                        BrowserCursor(
                          previous.entry,
                          Some(from),
                          revision,
                          None,
                          next_go,
                        ),
                      )
                    Error(_) -> {
                      // This pop cannot be blocked. Publish the actual URL without a retryable stamp.
                      ffi.set_ref(
                        cursor,
                        BrowserCursor(None, None, revision, None, None),
                      )
                      let _ = on_pop(HistoryEntry(url, None))
                      Nil
                    }
                  }
                }
                Some(_), Some(_) | Some(_), None | None, Some(_) | None, None ->
                  Nil
              }
          }
      }
    }
  }
}

fn is_expected_echo(
  expected: Option(EntryId),
  popped: Option(EntryId),
) -> Bool {
  case expected, popped {
    Some(a), Some(b) -> a.lineage == b.lineage && a.key == b.key
    Some(_), None | None, Some(_) | None, None -> False
  }
}

type MemoryPage {
  MemoryPage(url: String, key: String)
}

type Zipper {
  Zipper(
    previous: List(MemoryPage),
    page: MemoryPage,
    next: List(MemoryPage),
    index: Int,
    end_index: Int,
  )
}

type MemoryHistory {
  MemoryHistory(
    lineage: String,
    cursor: Ref(#(Int, Zipper)),
    listener: Ref(Option(#(Int, fn(HistoryEntry) -> Bool))),
  )
}

/// Build an in-memory `HistoryPort` initialized at `initial_url`.
pub fn memory_history(initial_url: String) -> HistoryPort {
  new_memory_history(initial_url) |> memory_port
}

fn new_memory_history(initial_url: String) -> MemoryHistory {
  MemoryHistory(
    lineage: "memory:" <> fresh_key(),
    cursor: ffi.new_ref(#(
      0,
      Zipper(
        [],
        MemoryPage(normalize_url_string(initial_url), fresh_key()),
        [],
        0,
        0,
      ),
    )),
    listener: ffi.new_ref(None),
  )
}

fn memory_port(memory: MemoryHistory) -> HistoryPort {
  HistoryPort(
    open: fn() { Ok(memory_entry(memory, ffi.get_ref(memory.cursor).1)) },
    push: fn(url) {
      let current = ffi.get_ref(memory.cursor).1
      let index = current.index + 1
      let target =
        Zipper(
          [current.page, ..current.previous],
          MemoryPage(normalize_url_string(url), fresh_key()),
          [],
          index,
          index,
        )
      Ok(write_memory_entry(memory, target))
    },
    replace: fn(url) {
      let current = ffi.get_ref(memory.cursor).1
      let target =
        Zipper(
          ..current,
          page: MemoryPage(normalize_url_string(url), current.page.key),
        )
      Ok(write_memory_entry(memory, target))
    },
    go: fn(delta) {
      let current = ffi.get_ref(memory.cursor).1
      let index = current.index + delta
      case delta == 0, index >= 0 && index <= current.end_index {
        True, _ -> Ok(Traversed)
        False, False -> Ok(BlockedTraversal)
        False, True ->
          case move_cursor(current, delta) {
            Some(target) -> Ok(pop_memory_entry(memory, target))
            None -> Ok(BlockedTraversal)
          }
      }
    },
    listen: fn(on_pop) { Ok(listen_memory(memory, on_pop)) },
  )
}

fn fresh_key() -> String {
  int.to_string(ffi.next_uid())
}

fn memory_entry(memory: MemoryHistory, cursor: Zipper) -> HistoryEntry {
  HistoryEntry(
    cursor.page.url,
    Some(EntryId(memory.lineage, cursor.page.key, cursor.index)),
  )
}

fn write_memory_entry(memory: MemoryHistory, target: Zipper) -> HistoryEntry {
  ffi.set_ref(memory.cursor, #(ffi.next_uid(), target))
  memory_entry(memory, target)
}

fn listen_memory(
  memory: MemoryHistory,
  on_pop: fn(HistoryEntry) -> Bool,
) -> fn() -> Nil {
  let token = ffi.next_uid()
  ffi.set_ref(memory.listener, Some(#(token, on_pop)))
  fn() {
    case ffi.get_ref(memory.listener) {
      Some(#(active, _)) if active == token -> ffi.set_ref(memory.listener, None)
      Some(_) | None -> Nil
    }
  }
}

fn move_cursor(cursor: Zipper, delta: Int) -> Option(Zipper) {
  case delta {
    0 -> Some(cursor)
    _ if delta < 0 ->
      case cursor.previous {
        [] -> None
        [page, ..previous] ->
          move_cursor(
            Zipper(
              ..cursor,
              previous: previous,
              page: page,
              next: [cursor.page, ..cursor.next],
              index: cursor.index - 1,
            ),
            delta + 1,
          )
      }
    _ ->
      case cursor.next {
        [] -> None
        [page, ..next] ->
          move_cursor(
            Zipper(
              ..cursor,
              previous: [cursor.page, ..cursor.previous],
              page: page,
              next: next,
              index: cursor.index + 1,
            ),
            delta - 1,
          )
      }
  }
}

fn pop_memory_entry(memory: MemoryHistory, target: Zipper) -> Traversal {
  let previous = ffi.get_ref(memory.cursor)
  let token = ffi.next_uid()
  ffi.set_ref(memory.cursor, #(token, target))
  let accepted = case ffi.get_ref(memory.listener) {
    Some(#(_, on_pop)) -> on_pop(memory_entry(memory, target))
    None -> True
  }
  case accepted {
    True -> Traversed
    False -> {
      // A nested navigation wins; a rejected one restores its predecessor token.
      case ffi.get_ref(memory.cursor).0 == token {
        True -> ffi.set_ref(memory.cursor, previous)
        False -> Nil
      }
      BlockedTraversal
    }
  }
}

fn simulate_memory_pop(memory: MemoryHistory, url: String) -> Nil {
  let url = normalize_url_string(url)
  let cursor = ffi.get_ref(memory.cursor).1
  // A URL-only test event is ambiguous; retain the harness's last-match behavior.
  let delta =
    list.index_fold(cursor.next, None, fn(found, page, index) {
      case page.url == url {
        True -> Some(index + 1)
        False -> found
      }
    })
  let delta = case delta, cursor.page.url == url {
    Some(_), _ -> delta
    None, True -> Some(0)
    None, False -> find_previous_page(cursor.previous, url, -1)
  }
  let target = case
    option.then(delta, fn(delta) { move_cursor(cursor, delta) })
  {
    Some(target) -> target
    None -> Zipper(..cursor, page: MemoryPage(url, cursor.page.key))
  }
  let _ = pop_memory_entry(memory, target)
  Nil
}

fn find_previous_page(
  pages: List(MemoryPage),
  url: String,
  delta: Int,
) -> Option(Int) {
  case pages {
    [] -> None
    [page, ..] if page.url == url -> Some(delta)
    [_, ..previous] -> find_previous_page(previous, url, delta - 1)
  }
}

// --- Router Constructors ---

/// Create a `Router(a)` over any `HistoryPort`.
pub fn make(
  routes: Route(a),
  history: HistoryPort,
  fallback: a,
) -> Result(Router(a), NavigationError) {
  use initial <- result.try(result.map_error(history.open(), HistoryError))
  let router = create_router(routes, history, fallback, initial, False)
  case history.listen(fn(entry) { handle_pop(router, entry) }) {
    Ok(unlisten) -> {
      ffi.set_ref(router.unlisten, unlisten)
      Ok(router)
    }
    Error(reason) -> {
      dispose(router)
      Error(HistoryError(reason))
    }
  }
}

/// Create a browser-backed `Router(a)` synced with `window.location` and `popstate`.
pub fn browser(
  routes: Route(a),
  fallback: a,
) -> Result(Router(a), NavigationError) {
  make(routes, browser_history(), fallback)
}

/// Create an in-memory `Router(a)` starting at `initial_url`.
pub fn memory(routes: Route(a), initial_url: String, fallback: a) -> Router(a) {
  memory_router(routes, new_memory_history(initial_url), fallback, False)
}

/// Create an in-memory `Router(a)` starting from a typed `initial_route`.
pub fn from_route(
  routes: Route(a),
  initial_route: a,
) -> Result(Router(a), NavigationError) {
  use initial_url <- result.try(link_href(routes, initial_route))
  Ok(memory(routes, initial_url, initial_route))
}

/// Create a read-only static `Router(a)` for SSR (all navigation commands return `Blocked`).
pub fn static(routes: Route(a), url: String, fallback: a) -> Router(a) {
  memory_router(routes, new_memory_history(url), fallback, True)
}

/// Shared-state channel key for sharing a `Router(a)` down a component tree.
pub fn shared_key() -> SharedKey(Router(a), Nil) {
  step.shared_key("lui/router:instance")
}

fn memory_router(
  routes: Route(a),
  memory: MemoryHistory,
  fallback: a,
  is_static: Bool,
) -> Router(a) {
  let initial = memory_entry(memory, ffi.get_ref(memory.cursor).1)
  let router =
    create_router(routes, memory_port(memory), fallback, initial, is_static)
  case is_static {
    True -> Nil
    False ->
      ffi.set_ref(
        router.unlisten,
        listen_memory(memory, fn(entry) { handle_pop(router, entry) }),
      )
  }
  router
}

fn create_router(
  routes: Route(a),
  history: HistoryPort,
  fallback: a,
  initial: HistoryEntry,
  is_static: Bool,
) -> Router(a) {
  let #(url, hash) = split_url_and_hash_for(routes, initial.url)
  let parsed = option.unwrap(route.parse_url(routes, initial.url), fallback)
  Router(
    id: "router:" <> fresh_key(),
    routes: routes,
    fallback: fallback,
    history: history,
    is_static: is_static,
    location: ffi.new_ref(Location(
      parsed,
      url,
      hash,
      NavInitial,
      0,
      index_of(initial, 0),
    )),
    entry_id: ffi.new_ref(initial.id),
    pending_pop: ffi.new_ref(None),
    subscribers: ffi.map_new(),
    blocks: ffi.new_ref([]),
    unlisten: ffi.new_ref(noop),
    disposed: ffi.new_ref(False),
  )
}

// --- TestRouter (In-Memory Unit Testing Harness) ---

/// Create an in-memory `TestRouter(a)` starting at `initial_url` for unit tests.
pub fn new_test_router(
  routes: Route(a),
  initial_url: String,
  fallback: a,
) -> TestRouter(a) {
  let history = new_memory_history(initial_url)
  TestRouter(
    router: memory_router(routes, history, fallback, False),
    history_entries: fn() {
      let cursor = ffi.get_ref(history.cursor).1
      list.fold(
        cursor.previous,
        [cursor.page.url, ..list.map(cursor.next, fn(page) { page.url })],
        fn(urls, page) { [page.url, ..urls] },
      )
    },
    history_index: fn() { ffi.get_ref(history.cursor).1.index },
    simulate_pop: fn(url) { simulate_memory_pop(history, url) },
  )
}

/// Create an in-memory `TestRouter(a)` starting from a typed `initial_route`.
pub fn test_router_from_route(
  routes: Route(a),
  initial_route: a,
) -> Result(TestRouter(a), NavigationError) {
  use initial_url <- result.try(link_href(routes, initial_route))
  Ok(new_test_router(routes, initial_url, initial_route))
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
pub fn push(router: Router(a), target: a) -> NavigationResult {
  navigate_route(router, target, False)
}

/// Navigate by replacing the current history entry with a typed route.
pub fn replace(router: Router(a), target: a) -> NavigationResult {
  navigate_route(router, target, True)
}

/// Navigate by pushing a raw URL or path string (`href`).
pub fn push_href(router: Router(a), href: String) -> NavigationResult {
  navigate_href(router, href, False)
}

/// Navigate by replacing the current history entry with a raw URL or path string (`href`).
pub fn replace_href(router: Router(a), href: String) -> NavigationResult {
  navigate_href(router, href, True)
}

/// Update query parameters on the current route without firing navigation blockers.
///
/// Returns `PatchStale` if `next_route` no longer matches the current route's path.
pub fn patch_search(
  router: Router(a),
  next_route: a,
  replace_history: Bool,
) -> Result(PatchOutcome, NavigationError) {
  case can_navigate(router) {
    False -> Ok(PatchBlocked)
    True -> {
      let current = current(router)
      use current_path <- result.try(printable_path(
        router.routes,
        current.route,
      ))
      use next_path <- result.try(printable_path(router.routes, next_route))
      case current_path == next_path {
        False -> Ok(PatchStale)
        True -> {
          use url <- result.try(link_href(router.routes, next_route))
          case
            can_navigate(router),
            ffi.get_ref(router.location).seq == current.seq
          {
            False, _ -> Ok(PatchBlocked)
            True, False -> Ok(PatchStale)
            True, True -> {
              use written <- result.try(write_history(
                router,
                url <> current.hash,
                Some(next_route),
                replace_history,
              ))
              case written {
                True -> Ok(PatchNavigated)
                False -> Ok(PatchBlocked)
              }
            }
          }
        }
      }
    }
  }
}

/// Move one entry backward in history (`go(router, -1)`).
pub fn back(router: Router(a)) -> NavigationResult {
  go(router, -1)
}

/// Move one entry forward in history (`go(router, 1)`).
pub fn forward(router: Router(a)) -> NavigationResult {
  go(router, 1)
}

/// Move `delta` entries through history (negative = back, positive = forward).
pub fn go(router: Router(a), delta: Int) -> NavigationResult {
  case can_navigate(router), delta {
    False, _ -> Ok(Blocked)
    True, 0 -> Ok(Navigated)
    True, _ -> {
      let cur = current(router)
      let desired = cur.index + delta
      case ffi.get_ref(router.pending_pop) {
        Some(pending) if pending.seq == cur.seq ->
          case ffi.get_ref(pending.accepted) {
            True -> dispatch_history_go(router, delta)
            False ->
              case desired == pending.target_index {
                True -> accept_or_reblock_pending_pop(router, pending)
                False ->
                  dispatch_history_go(router, desired - pending.target_index)
              }
          }
        Some(_) | None -> dispatch_history_go(router, delta)
      }
    }
  }
}

fn dispatch_history_go(router: Router(a), delta: Int) -> NavigationResult {
  case delta == 0 {
    True -> Ok(Navigated)
    False ->
      case router.history.go(delta) {
        Ok(Traversed) -> Ok(Navigated)
        Ok(BlockedTraversal) -> Ok(Blocked)
        Ok(RequestedTraversal) -> Ok(Requested)
        Error(reason) -> Error(HistoryError(reason))
      }
  }
}

fn accept_or_reblock_pending_pop(
  router: Router(a),
  pending: PendingPop,
) -> NavigationResult {
  case ffi.get_ref(router.blocks) {
    [] -> {
      ffi.set_ref(pending.accepted, True)
      ffi.set_ref(router.pending_pop, None)
      case
        accept_location(
          router,
          pending.entry,
          None,
          NavPop,
          pending.target_index,
        )
      {
        True -> Ok(Navigated)
        False -> Ok(Blocked)
      }
    }
    [newest, ..] if newest.id == pending.blocker_id -> Ok(Blocked)
    [newest, ..] -> {
      let next_pending = PendingPop(..pending, blocker_id: newest.id)
      ffi.set_ref(router.pending_pop, Some(next_pending))
      let _ =
        ffi.try_call(fn() { newest.on_attempt(AttemptGo(pending.target_index)) })
      case ffi.get_ref(pending.accepted) {
        True -> {
          ffi.set_ref(router.pending_pop, None)
          Ok(Navigated)
        }
        False -> {
          ffi.set_ref(router.pending_pop, Some(pending))
          Ok(Blocked)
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
  case ffi.get_ref(router.disposed) {
    True -> noop
    False -> {
      let id = ffi.next_uid()
      let entry = BlockEntry(id: id, key: key, on_attempt: on_attempt)
      ffi.set_ref(router.blocks, [entry, ..ffi.get_ref(router.blocks)])
      fn() {
        let remaining =
          list.filter(ffi.get_ref(router.blocks), fn(block) { block.id != id })
        ffi.set_ref(router.blocks, remaining)
      }
    }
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
pub fn retry(router: Router(a), attempt: Attempt) -> NavigationResult {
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
      ffi.map_clear(router.subscribers)
      ffi.set_ref(router.blocks, [])
      ffi.set_ref(router.pending_pop, None)
      unsub()
    }
  }
}

// --- Subscriptions & Commands ---

/// Subscribe imperatively to location transitions on `router`. Returns an unsubscribe thunk.
pub fn listen(
  router: Router(a),
  on_change: fn(Location(a)) -> Nil,
) -> fn() -> Nil {
  case ffi.get_ref(router.disposed) {
    True -> noop
    False -> {
      let id = ffi.next_uid()
      ffi.map_set(router.subscribers, id, on_change)
      fn() {
        let _ = ffi.map_delete(router.subscribers, id)
        Nil
      }
    }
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

/// Browser `popstate` subscription emitting `pathname + search + hash`.
pub fn browser_location_subscription(
  to_msg: fn(String) -> msg,
) -> Subscription(msg) {
  subscription.make("lui/router:browser-location", "popstate", fn(dispatch) {
    listen_browser_url(dispatch)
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
    listen_browser_url(dispatch)
  })
  |> subscription.map(fn(url) {
    let parsed = option.unwrap(route.parse_url(routes, url), or: fallback)
    to_msg(parsed)
  })
}

fn listen_browser_url(dispatch: fn(String) -> Nil) -> fn() -> Nil {
  case history_listen(fn(observed) { dispatch(observed.0) }) {
    Ok(unsubscribe) -> unsubscribe
    Error(_) -> noop
  }
}

/// `OnWork` command reporting the result of pushing `target`.
pub fn push_cmd(
  router: Router(a),
  target: a,
  to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.task("router:push", fn(dispatch) {
    dispatch(to_msg(push(router, target)))
  })
  |> command.on_work
}

/// `OnWork` command reporting the result of replacing the current entry.
pub fn replace_cmd(
  router: Router(a),
  target: a,
  to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.task("router:replace", fn(dispatch) {
    dispatch(to_msg(replace(router, target)))
  })
  |> command.on_work
}

/// `OnWork` command reporting the result of moving backward one entry.
pub fn back_cmd(
  router: Router(a),
  to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.task("router:back", fn(dispatch) { dispatch(to_msg(back(router))) })
  |> command.on_work
}

/// `OnWork` command reporting the result of moving forward one entry.
pub fn forward_cmd(
  router: Router(a),
  to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.task("router:forward", fn(dispatch) {
    dispatch(to_msg(forward(router)))
  })
  |> command.on_work
}

/// `OnWork` command reporting the result of moving `delta` entries.
pub fn go_cmd(
  router: Router(a),
  delta: Int,
  to_msg: fn(NavigationResult) -> msg,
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
  command.noop_task("router:browser-push", fn() {
    write_browser_url(url, history_push)
  })
  |> command.on_work
}

/// Direct browser history replace command (`window.history.replaceState` via `lui_dom_ffi.mjs`).
pub fn browser_replace_cmd(url: String) -> Command(msg) {
  command.noop_task("router:browser-replace", fn() {
    write_browser_url(url, history_replace)
  })
  |> command.on_work
}

fn write_browser_url(
  url: String,
  write: fn(String) -> Result(ManagedEntry, String),
) -> Nil {
  case safe_href(url) {
    Error(_) -> Nil
    Ok(url) ->
      case history_open() {
        Error(_) -> Nil
        Ok(_) -> {
          let _ = write(url)
          Nil
        }
      }
  }
}

// --- Link Click Interception Helpers ---

/// Print a safe `href` URL string for an anchor element targeting `target`.
pub fn link_href(
  routes: Route(a),
  target: a,
) -> Result(String, NavigationError) {
  use printed <- result.try(result.map_error(
    route.try_print_url(routes, target),
    Unprintable,
  ))
  safe_href(printed)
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
    PointerPayload(..)
    | view.KeyPayload(..)
    | view.InputPayload(..)
    | view.CheckedPayload(..)
    | view.ValuePayload(..)
    | view.FocusPayload(..)
    | view.ScrollPayload(..)
    | view.SubmitPayload(..)
    | view.TogglePayload(..)
    | view.DragPayload(..)
    | view.PastePayload(..)
    | view.CustomPayload(..) -> False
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
  case link_href(routes, target) {
    Error(_) -> node
    Ok(href) ->
      node
      |> view.with_attr("href", href)
      |> view.with_event(navigate_on_click(on_navigate(target)))
  }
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
          case same_path(routes, top.route, target) {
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
      case same_path(routes, existing.route, location.route) {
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
    Some(top) ->
      view.keep_alive_when(
        stack_keep_key(top.id),
        fn(key) { list.contains(ffi.get_ref(stack.alive_keys), key) },
        render_screen(top),
      )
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

fn can_navigate(router: Router(a)) -> Bool {
  !router.is_static && !ffi.get_ref(router.disposed)
}

fn safe_href(href: String) -> Result(String, NavigationError) {
  case ffi.is_blocked_url(href) {
    True -> Error(UnsafeUrl)
    False -> Ok(href)
  }
}

fn printable_path(
  routes: Route(a),
  target: a,
) -> Result(String, NavigationError) {
  result.map_error(route.try_print_path(routes, target), Unprintable)
}

fn same_path(routes: Route(a), a: a, b: a) -> Bool {
  case route.try_print_path(routes, a), route.try_print_path(routes, b) {
    Ok(a), Ok(b) -> a == b
    Error(_), Ok(_) | Ok(_), Error(_) | Error(_), Error(_) -> False
  }
}

fn navigate_route(
  router: Router(a),
  target: a,
  is_replace: Bool,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True -> {
      use href <- result.try(link_href(router.routes, target))
      navigate(router, href, Some(target), is_replace)
    }
  }
}

fn navigate_href(
  router: Router(a),
  href: String,
  is_replace: Bool,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True -> {
      use href <- result.try(safe_href(href))
      navigate(router, normalize_url_string(href), None, is_replace)
    }
  }
}

fn navigate(
  router: Router(a),
  href: String,
  target: Option(a),
  is_replace: Bool,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True ->
      case notify_newest_block(router, AttemptNavigate(href, is_replace)) {
        True -> Ok(Blocked)
        False -> {
          let current = current(router)
          let unchanged_route = case target {
            Some(target) -> current.route == target
            None -> True
          }
          case href == current.url <> current.hash && unchanged_route {
            True -> Ok(Navigated)
            False ->
              result.map(
                write_history(router, href, target, is_replace),
                fn(written) {
                  case written {
                    True -> Navigated
                    False -> Blocked
                  }
                },
              )
          }
        }
      }
  }
}

fn write_history(
  router: Router(a),
  href: String,
  target: Option(a),
  is_replace: Bool,
) -> Result(Bool, NavigationError) {
  let before = current(router)
  let #(written, action) = case is_replace {
    True -> #(router.history.replace(href), NavReplace)
    False -> #(router.history.push(href), NavPush)
  }
  use entry <- result.try(result.map_error(written, HistoryError))
  case can_navigate(router) && current(router).seq == before.seq {
    False -> Ok(False)
    True -> {
      let fallback_index = case is_replace {
        True -> before.index
        False -> before.index + 1
      }
      Ok(accept_location(router, entry, target, action, fallback_index))
    }
  }
}

fn handle_pop(router: Router(a), entry: HistoryEntry) -> Bool {
  case can_navigate(router) {
    False -> False
    True -> {
      let previous = ffi.get_ref(router.entry_id)
      let blockable = case previous, entry.id {
        Some(from), Some(to) ->
          from.lineage == to.lineage && from.index != to.index
        Some(_), None | None, Some(_) | None, None -> False
      }
      let index = index_of(entry, 0)
      // Unknown or foreign entries have no reversible delta relative to the router.
      case blockable, ffi.get_ref(router.blocks) {
        True, [newest, ..] -> {
          let accepted_ref = ffi.new_ref(False)
          let pending =
            PendingPop(
              entry: entry,
              target_index: index,
              seq: current(router).seq,
              accepted: accepted_ref,
              blocker_id: newest.id,
            )
          ffi.set_ref(router.pending_pop, Some(pending))
          let _ = ffi.try_call(fn() { newest.on_attempt(AttemptGo(index)) })
          ffi.set_ref(router.pending_pop, None)
          ffi.get_ref(accepted_ref)
        }
        False, _ | True, [] ->
          accept_location(router, entry, None, NavPop, index)
      }
    }
  }
}

fn index_of(entry: HistoryEntry, fallback: Int) -> Int {
  case entry.id {
    Some(id) -> id.index
    None -> fallback
  }
}

fn accept_location(
  router: Router(a),
  entry: HistoryEntry,
  target: Option(a),
  action: NavAction,
  fallback_index: Int,
) -> Bool {
  let before = current(router)
  let #(url, hash) = split_url_and_hash_for(router.routes, entry.url)
  let target = case target {
    Some(target) -> target
    None ->
      option.unwrap(route.parse_url(router.routes, entry.url), router.fallback)
  }
  case can_navigate(router) && current(router).seq == before.seq {
    False -> False
    True -> {
      let next =
        Location(
          target,
          url,
          hash,
          action,
          before.seq + 1,
          index_of(entry, fallback_index),
        )
      ffi.set_ref(router.entry_id, entry.id)
      ffi.set_ref(router.pending_pop, None)
      ffi.set_ref(router.location, next)
      list.each(ffi.map_entries(router.subscribers), fn(pair) {
        case
          !ffi.get_ref(router.disposed)
          && current(router).seq == next.seq
          && ffi.map_has(router.subscribers, pair.0)
        {
          True -> {
            let _ = ffi.try_call(fn() { pair.1(next) })
            Nil
          }
          False -> Nil
        }
      })
      True
    }
  }
}

fn notify_newest_block(router: Router(a), attempt: Attempt) -> Bool {
  case ffi.get_ref(router.disposed), ffi.get_ref(router.blocks) {
    False, [newest, ..] -> {
      newest.on_attempt(attempt)
      True
    }
    True, _ | False, [] -> False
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
