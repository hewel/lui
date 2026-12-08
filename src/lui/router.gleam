import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
@target(javascript)
import gleam/string
import lui/command.{type Command}
@target(javascript)
import lui/internal/ffi.{type MutMap, type Ref}
@target(erlang)
import lui/internal/ffi
@target(javascript)
import lui/internal/history_traversal.{
  type ManagedEntry, type ObservedEntry, type Stamp,
}
import lui/route.{type Route}
import lui/step.{type ReadKey}
import lui/subscription.{type Subscription}
import lui/view.{
  type EventHandler, type EventPayload, type Node, EmptyPayload, EventOptions,
  PointerPayload, PreventOnHandled,
}

// --- Browser DOM History FFI (`src/lui_dom_ffi.mjs`) ---

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_open")
fn history_open() -> Result(ManagedEntry, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_current")
fn history_current() -> Result(ObservedEntry, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_push")
fn history_push(url: String) -> Result(ManagedEntry, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_replace")
fn history_replace(url: String) -> Result(ManagedEntry, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_go")
fn history_go(delta: Int) -> Result(Nil, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "history_listen")
fn history_listen(
  on_pop: fn(ObservedEntry) -> Nil,
) -> Result(fn() -> Nil, String)

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "listen_same_document_hash_clicks")
fn listen_same_document_hash_clicks(
  on_hash_click: fn(String, String) -> Bool,
) -> fn() -> Nil

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "scroll_to_hash")
fn ffi_scroll_to_hash(hash: String) -> Bool

@target(javascript)
@external(javascript, "../lui_dom_ffi.mjs", "scroll_to_top")
fn ffi_scroll_to_top() -> Bool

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

pub type HistoryMode {
  PushEntry
  ReplaceEntry
}

/// Blocked navigation attempt delivered to the newest active blocker's callback
/// so it can later be resumed via `retry`.
pub type Attempt {
  AttemptNavigate(href: String, mode: HistoryMode)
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
    current: fn() -> Result(HistoryEntry, String),
    push: fn(String) -> Result(HistoryEntry, String),
    replace: fn(String) -> Result(HistoryEntry, String),
    go: fn(Int) -> Result(Traversal, String),
    listen: fn(fn(HistoryEntry) -> Bool) -> Result(fn() -> Nil, String),
  )
}

@target(javascript)
type BlockEntry {
  BlockEntry(id: Int, key: String, on_attempt: fn(Attempt) -> Nil)
}

@target(javascript)
type PendingPop {
  PendingPop(
    entry: HistoryEntry,
    target_index: Int,
    seq: Int,
    accepted: Ref(Bool),
    blocker_id: Int,
  )
}

@target(javascript)
/// Stateful host-agnostic router engine ported from `@effect/ui`'s `Router.ts`.
pub opaque type Router(a) {
  Router(
    id: String,
    sub_key: subscription.SubKey(Location(a)),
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

@target(erlang)
/// Immutable static router for SSR.
pub opaque type Router(a) {
  Router(
    id: String,
    sub_key: subscription.SubKey(Location(a)),
    routes: Route(a),
    fallback: a,
    location: Location(a),
  )
}

@target(javascript)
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

type StackItem(a) {
  StackItem(entry: StackEntry(a), min_index: Int, max_index: Int)
}

@target(javascript)
/// Non-empty keep-alive screen stack preserving covered screens underneath the active route.
pub opaque type RouteStack(a) {
  RouteStack(
    items: List(StackItem(a)),
    next_id: Int,
    alive_keys: Ref(List(String)),
  )
}

@target(erlang)
/// Non-empty keep-alive screen stack preserving covered screens underneath the active route.
pub opaque type RouteStack(a) {
  RouteStack(items: List(StackItem(a)), next_id: Int)
}

// --- History Backends ---

/// Read the current URL without opening or modifying a history entry.
pub fn current_url(history: HistoryPort) -> Result(String, String) {
  result.map(history.current(), fn(entry) { entry.url })
}

@target(javascript)
/// Read `pathname + search + hash`, or `/` when there is no browser location.
pub fn current_browser_url() -> String {
  result.unwrap(current_url(browser_history()), "/")
}

@target(javascript)
/// Build a native history adapter. Entry stamps, not URLs, identify traversal targets.
pub fn browser_history() -> HistoryPort {
  let driver = history_traversal.new(browser_native_ops())
  HistoryPort(
    open: fn() { result.map(driver.open(), managed_history_entry) },
    current: fn() { result.map(driver.current(), observed_history_entry) },
    push: fn(url) { result.map(driver.push(url), managed_history_entry) },
    replace: fn(url) { result.map(driver.replace(url), managed_history_entry) },
    go: fn(delta) {
      use Nil <- result.try(driver.request_go(delta))
      Ok(RequestedTraversal)
    },
    listen: fn(on_pop) {
      driver.listen(fn(observed) { on_pop(observed_history_entry(observed)) })
    },
  )
}

@target(javascript)
fn browser_native_ops() -> history_traversal.NativeHistoryOps {
  history_traversal.NativeHistoryOps(
    open: history_open,
    current: history_current,
    push: history_push,
    replace: history_replace,
    go: history_go,
    listen: history_listen,
  )
}

@target(javascript)
fn entry_id(stamp: Stamp) -> EntryId {
  let #(lineage, key, index) = stamp
  EntryId(lineage, key, index)
}

@target(javascript)
fn managed_history_entry(entry: ManagedEntry) -> HistoryEntry {
  HistoryEntry(entry.0, Some(entry_id(entry.1)))
}

@target(javascript)
fn observed_history_entry(entry: ObservedEntry) -> HistoryEntry {
  HistoryEntry(entry.0, option.map(entry.1, entry_id))
}

@target(javascript)
type MemoryPage {
  MemoryPage(url: String, key: String)
}

@target(javascript)
type Zipper {
  Zipper(
    previous: List(MemoryPage),
    page: MemoryPage,
    next: List(MemoryPage),
    index: Int,
    end_index: Int,
  )
}

@target(javascript)
type MemoryHistory {
  MemoryHistory(
    lineage: String,
    cursor: Ref(#(Int, Zipper)),
    listener: Ref(Option(#(Int, fn(HistoryEntry) -> Bool))),
  )
}

@target(javascript)
/// Build an in-memory `HistoryPort` initialized at `initial_url`.
pub fn memory_history(initial_url: String) -> HistoryPort {
  new_memory_history(initial_url) |> memory_port
}

@target(javascript)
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

@target(javascript)
fn memory_port(memory: MemoryHistory) -> HistoryPort {
  HistoryPort(
    open: fn() { Ok(memory_entry(memory, ffi.get_ref(memory.cursor).1)) },
    current: fn() { Ok(memory_entry(memory, ffi.get_ref(memory.cursor).1)) },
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

@target(javascript)
fn memory_entry(memory: MemoryHistory, cursor: Zipper) -> HistoryEntry {
  HistoryEntry(
    cursor.page.url,
    Some(EntryId(memory.lineage, cursor.page.key, cursor.index)),
  )
}

@target(javascript)
fn write_memory_entry(memory: MemoryHistory, target: Zipper) -> HistoryEntry {
  ffi.set_ref(memory.cursor, #(ffi.next_uid(), target))
  memory_entry(memory, target)
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
/// Create a browser-backed `Router(a)` synced with `window.location` and `popstate`.
///
/// For path-based routes (`route.base(routes) != "#"`), unmodified primary clicks on
/// same-document `#hash` anchors that are not already prevented by a handler are
/// intercepted to keep `__lui_history` entry stamps intact, bypass `router.block`,
/// and scroll the target fragment into view.
pub fn browser(
  routes: Route(a),
  fallback: a,
) -> Result(Router(a), NavigationError) {
  use router <- result.try(make(routes, browser_history(), fallback))
  case route.base(routes) == "#" {
    True -> Ok(router)
    False -> {
      let unlisten_clicks =
        listen_same_document_hash_clicks(fn(href, target_hash) {
          handle_hash_click(router, href, target_hash)
        })
      let prev_unlisten = ffi.get_ref(router.unlisten)
      ffi.set_ref(router.unlisten, fn() {
        unlisten_clicks()
        prev_unlisten()
      })
      Ok(router)
    }
  }
}

@target(javascript)
/// Create an in-memory `Router(a)` starting at `initial_url`.
pub fn memory(routes: Route(a), initial_url: String, fallback: a) -> Router(a) {
  memory_router(routes, new_memory_history(initial_url), fallback, False)
}

@target(javascript)
/// Create an in-memory `Router(a)` starting from a typed `initial_route`.
pub fn from_route(
  routes: Route(a),
  initial_route: a,
) -> Result(Router(a), NavigationError) {
  use initial_url <- result.try(link_href(routes, initial_route))
  Ok(memory(routes, initial_url, initial_route))
}

@target(javascript)
/// Create a read-only static `Router(a)` for SSR (all navigation commands return `Blocked`).
pub fn static(routes: Route(a), url: String, fallback: a) -> Router(a) {
  memory_router(routes, new_memory_history(url), fallback, True)
}

/// Shared-state channel key for sharing a `Router(a)` down a component tree.
pub fn shared_key(name: String) -> ReadKey(Router(a)) {
  step.read_key(name)
}

@target(javascript)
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

@target(javascript)
fn create_router(
  routes: Route(a),
  history: HistoryPort,
  fallback: a,
  initial: HistoryEntry,
  is_static: Bool,
) -> Router(a) {
  let #(url, hash) = split_url_and_hash_for(routes, initial.url)
  let parsed = option.unwrap(route.parse_url(routes, initial.url), fallback)
  let id = "router:" <> fresh_key()
  Router(
    id: id,
    sub_key: subscription.sub_key(id),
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

@target(javascript)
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

@target(javascript)
/// Create an in-memory `TestRouter(a)` starting from a typed `initial_route`.
pub fn test_router_from_route(
  routes: Route(a),
  initial_route: a,
) -> Result(TestRouter(a), NavigationError) {
  use initial_url <- result.try(link_href(routes, initial_route))
  Ok(new_test_router(routes, initial_url, initial_route))
}

@target(javascript)
/// Read the current `Location(a)` of a `TestRouter(a)`.
pub fn test_current(harness: TestRouter(a)) -> Location(a) {
  current(harness.router)
}

@target(javascript)
/// Read all URLs recorded in the `TestRouter`'s history stack.
pub fn test_history(harness: TestRouter(a)) -> List(String) {
  harness.history_entries()
}

@target(javascript)
/// Read the active cursor index inside the `TestRouter`'s history stack.
pub fn test_index(harness: TestRouter(a)) -> Int {
  harness.history_index()
}

@target(javascript)
/// Simulate a browser `popstate` transition to `url` on a `TestRouter`.
pub fn test_pop_url(harness: TestRouter(a), url: String) -> Nil {
  harness.simulate_pop(url)
}

// --- Navigation Operations ---

@target(javascript)
/// Read the current `Location(a)` of `router`.
pub fn current(router: Router(a)) -> Location(a) {
  ffi.get_ref(router.location)
}

/// Navigate by pushing a typed route onto history.
pub fn push(router: Router(a), target: a) -> NavigationResult {
  navigate_route(router, target, PushEntry)
}

/// Navigate by replacing the current history entry with a typed route.
pub fn replace(router: Router(a), target: a) -> NavigationResult {
  navigate_route(router, target, ReplaceEntry)
}

/// Navigate by pushing a raw URL or path string (`href`).
pub fn push_href(router: Router(a), href: String) -> NavigationResult {
  navigate_href(router, href, PushEntry)
}

/// Navigate by replacing the current history entry with a raw URL or path string (`href`).
pub fn replace_href(router: Router(a), href: String) -> NavigationResult {
  navigate_href(router, href, ReplaceEntry)
}

@target(javascript)
/// Update query parameters on the current route without firing navigation blockers.
///
/// Returns `PatchStale` if `next_route` no longer matches the current route's path.
pub fn patch_search(
  router: Router(a),
  next_route: a,
  mode: HistoryMode,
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
                mode,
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

@target(javascript)
/// Move `delta` entries through history (negative = back, positive = forward).
pub fn go(router: Router(a), delta: Int) -> NavigationResult {
  case can_navigate(router), delta {
    False, _ -> Ok(Blocked)
    True, 0 -> Ok(Navigated)
    True, _ -> {
      let location = current(router)
      let desired = location.index + delta
      case ffi.get_ref(router.pending_pop) {
        Some(pending) if pending.seq == location.seq ->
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
/// Return `True` if at least one navigation blocker is currently active on `router`.
pub fn is_blocked(router: Router(a)) -> Bool {
  case ffi.get_ref(router.blocks) {
    [] -> False
    [_, ..] -> True
  }
}

@target(javascript)
/// Return the keys of all currently active navigation blockers (newest first).
pub fn block_keys(router: Router(a)) -> List(String) {
  list.map(ffi.get_ref(router.blocks), fn(blocker) { blocker.key })
}

/// Retry a previously blocked `Attempt` (typically after releasing the blocker).
pub fn retry(router: Router(a), attempt: Attempt) -> NavigationResult {
  case attempt {
    AttemptNavigate(href, mode) -> navigate_href(router, href, mode)
    AttemptLoad(href) -> navigate_href(router, href, PushEntry)
    AttemptGo(index: target) -> {
      let location = current(router)
      go(router, target - location.index)
    }
  }
}

@target(javascript)
/// Dispose the router, detaching history listeners and clearing subscribers/blockers.
pub fn dispose(router: Router(a)) -> Nil {
  case ffi.get_ref(router.disposed) {
    True -> Nil
    False -> {
      ffi.set_ref(router.disposed, True)
      let unsubscribe = ffi.get_ref(router.unlisten)
      ffi.set_ref(router.unlisten, noop)
      ffi.map_clear(router.subscribers)
      ffi.set_ref(router.blocks, [])
      ffi.set_ref(router.pending_pop, None)
      unsubscribe()
    }
  }
}

// --- Subscriptions & Commands ---

@target(javascript)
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

@target(javascript)
/// Keyed `Subscription(msg)` delivering `Location(a)` updates from `router` without stale closures.
pub fn subscription(
  router: Router(a),
  to_msg: fn(Location(a)) -> msg,
) -> Subscription(msg) {
  subscription.make_keyed_as(
    router.sub_key,
    "lui/router",
    router.id,
    fn(dispatch) { listen(router, dispatch) },
  )
  |> subscription.map(to_msg)
}

/// Subscribe to typed route changes across all navigation actions (`NavPush`, `NavReplace`, `NavPop`),
/// ignoring same-route `#hash`-only transitions.
pub fn route_subscription(
  router: Router(a),
  to_msg: fn(a) -> msg,
) -> Subscription(msg) {
  route_change_subscription(router, "lui/router:route", False)
  |> subscription.map(fn(location) { to_msg(location.route) })
}

/// Subscribe to accepted pop transitions, emitting `pathname + search + hash`.
pub fn browser_location_subscription(
  router: Router(a),
  to_msg: fn(String) -> msg,
) -> Subscription(msg) {
  pop_subscription(router, "lui/router:browser-location")
  |> subscription.map(fn(location) { to_msg(location.url <> location.hash) })
}

/// Subscribe to typed route changes on accepted pop transitions (`NavPop`),
/// ignoring same-route `#hash`-only pops.
pub fn browser_route_subscription(
  router: Router(a),
  to_msg: fn(a) -> msg,
) -> Subscription(msg) {
  route_change_subscription(router, "lui/router:browser-route", True)
  |> subscription.map(fn(location) { to_msg(location.route) })
}

@target(javascript)
fn pop_subscription(
  router: Router(a),
  name: String,
) -> Subscription(Location(a)) {
  subscription.make_keyed_as(router.sub_key, name, router.id, fn(dispatch) {
    listen(router, fn(location) {
      case location.action {
        NavPop -> dispatch(location)
        NavInitial | NavPush | NavReplace -> Nil
      }
    })
  })
}

@target(javascript)
fn route_change_subscription(
  router: Router(a),
  name: String,
  pop_only: Bool,
) -> Subscription(Location(a)) {
  subscription.make_keyed_as(router.sub_key, name, router.id, fn(dispatch) {
    let last_route = ffi.new_ref(current(router).route)
    listen(router, fn(location) {
      let prev = ffi.get_ref(last_route)
      let route_changed = location.route != prev
      case route_changed {
        True -> ffi.set_ref(last_route, location.route)
        False -> Nil
      }
      case route_changed, pop_only, location.action {
        True, False, NavPush | True, False, NavReplace | True, False, NavPop ->
          dispatch(location)
        True, True, NavPop -> dispatch(location)
        False, _, _
        | True, False, NavInitial
        | True, True, NavInitial
        | True, True, NavPush
        | True, True, NavReplace
        -> Nil
      }
    })
  })
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
/// `OnWork` command reporting the result of moving backward one entry.
pub fn back_cmd(
  router: Router(a),
  to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.task("router:back", fn(dispatch) { dispatch(to_msg(back(router))) })
  |> command.on_work
}

@target(javascript)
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

@target(javascript)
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

/// Push an href through the router as a silent `OnWork` command.
pub fn browser_push_cmd(router: Router(a), href: String) -> Command(msg) {
  command.noop_task("router:browser-push", fn() {
    let _ = push_href(router, href)
    Nil
  })
  |> command.on_work
}

/// Replace an href through the router as a silent `OnWork` command.
pub fn browser_replace_cmd(router: Router(a), href: String) -> Command(msg) {
  command.noop_task("router:browser-replace", fn() {
    let _ = replace_href(router, href)
    Nil
  })
  |> command.on_work
}

@target(javascript)
/// Patch the current search parameters on work and report the outcome.
pub fn patch_search_command(
  router: Router(a),
  next_route: a,
  mode: HistoryMode,
  on_result: fn(Result(PatchOutcome, NavigationError)) -> msg,
) -> Command(msg) {
  command.task("router:patch-search", fn(dispatch) {
    dispatch(on_result(patch_search(router, next_route, mode)))
  })
  |> command.on_work
}

/// Patch the current search parameters as a silent `OnWork` command.
pub fn patch_search_noop(
  router: Router(a),
  next_route: a,
  mode: HistoryMode,
) -> Command(msg) {
  command.noop_task("router:patch-search", fn() {
    let _ = patch_search(router, next_route, mode)
    Nil
  })
  |> command.on_work
}

// --- Fragment & Location Scroll Helpers ---

@target(javascript)
/// Scroll the element matching `hash` (percent-decoded `id` or `<a name>`) into view.
///
/// Scrolls to `(0, 0)` for `"#"` or `"#top"` (when no `#top` target exists).
/// Returns `True` if a scroll action was performed, `False` otherwise.
pub fn scroll_to_hash(hash: String) -> Bool {
  ffi_scroll_to_hash(hash)
}

@target(erlang)
/// No-op on BEAM SSR; always returns `False`.
pub fn scroll_to_hash(_hash: String) -> Bool {
  False
}

@target(javascript)
fn scroll_to_top() -> Bool {
  ffi_scroll_to_top()
}

@target(erlang)
fn scroll_to_top() -> Bool {
  False
}

/// `OnCommit` command scrolling to `hash` after DOM commit (e.g. initial mount on
/// `/guide#subpaths`, cross-route navigation, or after async/lazy content loads).
pub fn scroll_to_hash_cmd(hash: String) -> Command(msg) {
  command.noop_task("router:scroll-to-hash", fn() {
    let _ = scroll_to_hash(hash)
    Nil
  })
  |> command.on_commit
}

/// `OnCommit` command scrolling to `location.hash` after DOM commit when present,
/// or to `(0, 0)` on `NavPush` / `NavReplace` without a hash.
///
/// Leaves scroll untouched on `NavInitial` / `NavPop` without a hash so native
/// reload and Back/Forward scroll restoration are preserved.
pub fn scroll_to_location_cmd(location: Location(a)) -> Command(msg) {
  command.noop_task("router:scroll-to-location", fn() {
    case location.hash {
      "" ->
        case location.action {
          NavPush | NavReplace -> {
            let _ = scroll_to_top()
            Nil
          }
          NavInitial | NavPop -> Nil
        }
      hash -> {
        let _ = scroll_to_hash(hash)
        Nil
      }
    }
  })
  |> command.on_commit
}

// --- Link Click Interception Helpers ---

/// Print a safe `href` URL string for an anchor element targeting `target`.
pub fn link_href(
  routes: Route(a),
  target: a,
) -> Result(String, NavigationError) {
  use printed <- result.try(result.map_error(
    route.print_url(routes, target),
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
pub fn navigate_on_click(message: msg) -> EventHandler(msg) {
  let options =
    EventOptions(
      ..view.default_event_options(),
      prevent_default: PreventOnHandled,
    )
  view.on("click", options, fn(payload) {
    case should_intercept_click(payload) {
      True -> Some(message)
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

@target(javascript)
/// Initialize a `RouteStack` with a single root screen (`id: 0`).
pub fn stack_init(initial_route: a) -> RouteStack(a) {
  let items = [StackItem(StackEntry(id: 0, route: initial_route), 0, 0)]
  RouteStack(
    items: items,
    next_id: 1,
    alive_keys: ffi.new_ref([stack_keep_key(0)]),
  )
}

/// Return all currently active stack entries in bottom-to-top order.
pub fn stack_entries(stack: RouteStack(a)) -> List(StackEntry(a)) {
  list.map(stack.items, fn(item) { item.entry })
}

/// Return the topmost (visible) screen entry in the stack.
pub fn stack_top(stack: RouteStack(a)) -> Option(StackEntry(a)) {
  case list.last(stack.items) {
    Ok(top) -> Some(top.entry)
    Error(Nil) -> None
  }
}

/// Return the number of mounted/kept screens in `stack`.
pub fn stack_depth(stack: RouteStack(a)) -> Int {
  list.length(stack.items)
}

/// Return `True` if a screen with keep-alive `id` is currently present in `stack`.
pub fn stack_contains_id(stack: RouteStack(a), id: Int) -> Bool {
  list.any(stack.items, fn(item) { item.entry.id == id })
}

@target(javascript)
/// Push a new screen onto the top of `stack`, keeping covered screens parked alive.
pub fn stack_push(stack: RouteStack(a), target: a) -> RouteStack(a) {
  let #(items, next_id) = push_stack_item(stack.items, stack.next_id, target)
  update_stack(items, next_id, stack.alive_keys)
}

@target(javascript)
/// Replace the top screen of `stack`, reusing its keep-alive `id` if the path did not change.
pub fn stack_replace(
  stack: RouteStack(a),
  routes: Route(a),
  target: a,
) -> RouteStack(a) {
  case stack.items {
    [] -> stack_init(target)
    items -> {
      let #(next_items, next_id) =
        replace_top_item(routes, items, stack.next_id, target)
      update_stack(next_items, next_id, stack.alive_keys)
    }
  }
}

@target(javascript)
/// Pop the top screen from `stack` (never pops below the root screen).
pub fn stack_pop(stack: RouteStack(a)) -> RouteStack(a) {
  let depth = list.length(stack.items)
  case depth <= 1 {
    True -> stack
    False ->
      update_stack(
        list.take(from: stack.items, up_to: depth - 1),
        stack.next_id,
        stack.alive_keys,
      )
  }
}

@target(javascript)
/// Synchronize a `RouteStack` with a `Router` `Location(a)` transition (ported from `RouterStack.follow`).
///
/// Truncates entries starting above `location.index`, keeps the active screen alive across
/// same-path `#hash` / query transitions, and reuses the existing screen's keep-alive `id`
/// whenever the target screen shares the same printed path.
pub fn stack_follow(
  routes: Route(a),
  stack: RouteStack(a),
  location: Location(a),
) -> RouteStack(a) {
  let index = int.max(0, location.index)
  let #(items, next_id) =
    follow_stack_items(
      routes,
      stack.items,
      stack.next_id,
      index,
      location.route,
    )
  update_stack(items, next_id, stack.alive_keys)
}

@target(javascript)
/// Render the active top screen of `stack` wrapped in `view.KeepAlive`, parking all
/// covered entries still in `stack` and automatically evicting popped entries.
pub fn render_stack(
  stack: RouteStack(a),
  render_screen: fn(StackEntry(a)) -> Node(msg),
) -> Node(msg) {
  let current_keys =
    list.map(stack.items, fn(item) { stack_keep_key(item.entry.id) })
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

@target(javascript)
fn update_stack(
  items: List(StackItem(a)),
  next_id: Int,
  alive_keys: Ref(List(String)),
) -> RouteStack(a) {
  ffi.set_ref(
    alive_keys,
    list.map(items, fn(item) { stack_keep_key(item.entry.id) }),
  )
  RouteStack(items: items, next_id: next_id, alive_keys: alive_keys)
}

fn push_stack_item(
  items: List(StackItem(a)),
  next_id: Int,
  target: a,
) -> #(List(StackItem(a)), Int) {
  let hist_index = case list.last(items) {
    Ok(top) -> top.max_index + 1
    Error(Nil) -> 0
  }
  let created =
    StackItem(
      entry: StackEntry(id: next_id, route: target),
      min_index: hist_index,
      max_index: hist_index,
    )
  #(list.append(items, [created]), next_id + 1)
}

fn replace_top_item(
  routes: Route(a),
  items: List(StackItem(a)),
  next_id: Int,
  target: a,
) -> #(List(StackItem(a)), Int) {
  case split_last(items) {
    None -> #(
      [StackItem(StackEntry(id: next_id, route: target), 0, 0)],
      next_id + 1,
    )
    Some(#(prefix, top)) ->
      case same_path(routes, top.entry.route, target) {
        True -> #(
          list.append(prefix, [
            StackItem(..top, entry: StackEntry(id: top.entry.id, route: target)),
          ]),
          next_id,
        )
        False -> #(
          list.append(prefix, [
            StackItem(..top, entry: StackEntry(id: next_id, route: target)),
          ]),
          next_id + 1,
        )
      }
  }
}

fn follow_stack_items(
  routes: Route(a),
  items: List(StackItem(a)),
  next_id: Int,
  index: Int,
  target: a,
) -> #(List(StackItem(a)), Int) {
  let kept = list.filter(items, fn(item) { item.min_index <= index })
  case split_last(kept) {
    None -> #(
      [StackItem(StackEntry(id: next_id, route: target), index, index)],
      next_id + 1,
    )
    Some(#(prefix, top)) ->
      case same_path(routes, top.entry.route, target) {
        True -> {
          // Same path: keep screen alive and align its upper index to `index` so
          // a subsequent push at `index + 1` opens a fresh screen cleanly.
          let updated =
            StackItem(
              entry: StackEntry(id: top.entry.id, route: target),
              min_index: top.min_index,
              max_index: index,
            )
          #(list.append(prefix, [updated]), next_id)
        }
        False ->
          case index > top.min_index {
            True -> {
              // Either pushing after `top`, or replacing a later slot inside `top`'s
              // hash/query span while earlier slots (`top.min_index .. index - 1`) remain `top`.
              let clamped_top =
                StackItem(..top, max_index: int.min(top.max_index, index - 1))
              let created =
                StackItem(
                  entry: StackEntry(id: next_id, route: target),
                  min_index: index,
                  max_index: index,
                )
              #(list.append(prefix, [clamped_top, created]), next_id + 1)
            }
            False -> {
              let created =
                StackItem(
                  entry: StackEntry(id: next_id, route: target),
                  min_index: index,
                  max_index: index,
                )
              #(list.append(prefix, [created]), next_id + 1)
            }
          }
      }
  }
}

fn split_last(items: List(a)) -> Option(#(List(a), a)) {
  case items {
    [] -> None
    _ -> split_last_loop(items, [])
  }
}

fn split_last_loop(
  items: List(a),
  rev_prefix: List(a),
) -> Option(#(List(a), a)) {
  case items {
    [] -> None
    [last] -> Some(#(list.reverse(rev_prefix), last))
    [head, ..tail] -> split_last_loop(tail, [head, ..rev_prefix])
  }
}

fn stack_keep_key(id: Int) -> String {
  "route-stack:" <> int.to_string(id)
}

// --- Internal Helpers ---

fn noop() -> Nil {
  Nil
}

@target(javascript)
fn can_navigate(router: Router(a)) -> Bool {
  !router.is_static && !ffi.get_ref(router.disposed)
}

fn safe_href(href: String) -> Result(String, NavigationError) {
  case ffi.is_blocked_url(href) {
    True -> Error(UnsafeUrl)
    False -> Ok(href)
  }
}

@target(javascript)
fn printable_path(
  routes: Route(a),
  target: a,
) -> Result(String, NavigationError) {
  result.map_error(route.print_path(routes, target), Unprintable)
}

fn same_path(routes: Route(a), first: a, second: a) -> Bool {
  case route.print_path(routes, first), route.print_path(routes, second) {
    Ok(first_path), Ok(second_path) -> first_path == second_path
    Error(_), Ok(_) | Ok(_), Error(_) | Error(_), Error(_) -> False
  }
}

@target(javascript)
fn navigate_route(
  router: Router(a),
  target: a,
  mode: HistoryMode,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True -> {
      use href <- result.try(link_href(router.routes, target))
      navigate(router, href, Some(target), mode)
    }
  }
}

@target(javascript)
fn navigate_href(
  router: Router(a),
  href: String,
  mode: HistoryMode,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True -> {
      use href <- result.try(safe_href(href))
      navigate(router, normalize_url_string(href), None, mode)
    }
  }
}

@target(javascript)
fn navigate(
  router: Router(a),
  href: String,
  target: Option(a),
  mode: HistoryMode,
) -> NavigationResult {
  case can_navigate(router) {
    False -> Ok(Blocked)
    True ->
      case notify_newest_block(router, AttemptNavigate(href, mode)) {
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
              result.map(write_history(router, href, target, mode), fn(written) {
                case written {
                  True -> Navigated
                  False -> Blocked
                }
              })
          }
        }
      }
  }
}

@target(javascript)
fn write_history(
  router: Router(a),
  href: String,
  target: Option(a),
  mode: HistoryMode,
) -> Result(Bool, NavigationError) {
  let before = current(router)
  let #(written, action, fallback_index) = case mode {
    ReplaceEntry -> #(router.history.replace(href), NavReplace, before.index)
    PushEntry -> #(router.history.push(href), NavPush, before.index + 1)
  }
  use entry <- result.try(result.map_error(written, HistoryError))
  case can_navigate(router) && current(router).seq == before.seq {
    False -> Ok(False)
    True -> Ok(accept_location(router, entry, target, action, fallback_index))
  }
}

@target(javascript)
fn handle_hash_click(
  router: Router(a),
  href: String,
  target_hash: String,
) -> Bool {
  case can_navigate(router) {
    False -> False
    True -> {
      let before = current(router)
      let next_url_full = normalize_url_string(href)
      let #(next_url, next_hash) =
        split_url_and_hash_for(router.routes, next_url_full)
      case next_url == before.url && next_hash == before.hash {
        True -> {
          let _ = scroll_to_hash(target_hash)
          True
        }
        False ->
          case router.history.push(next_url_full) {
            Error(_) -> False
            Ok(entry) -> {
              let #(entry_url, _) =
                split_url_and_hash_for(router.routes, entry.url)
              let target = case entry_url == before.url {
                True -> Some(before.route)
                False -> None
              }
              let accepted = case
                can_navigate(router) && current(router).seq == before.seq
              {
                True ->
                  accept_location(
                    router,
                    entry,
                    target,
                    NavPush,
                    before.index + 1,
                  )
                False -> False
              }
              case accepted && current(router).seq == before.seq + 1 {
                True -> {
                  let _ = scroll_to_hash(target_hash)
                  Nil
                }
                False -> Nil
              }
              True
            }
          }
      }
    }
  }
}

@target(javascript)
fn handle_pop(router: Router(a), entry: HistoryEntry) -> Bool {
  case can_navigate(router) {
    False -> False
    True -> {
      let before = current(router)
      let #(url, hash) = split_url_and_hash_for(router.routes, entry.url)
      let target =
        option.unwrap(
          route.parse_url(router.routes, entry.url),
          router.fallback,
        )
      let same_page = url == before.url && target == before.route
      let previous = ffi.get_ref(router.entry_id)
      // Pure no-op pop (identical entry identity, URL, hash, and route): accept silently.
      case same_page && hash == before.hash && entry.id == previous {
        True -> {
          ffi.set_ref(router.pending_pop, None)
          True
        }
        False -> {
          // Staying on the same URL + route (only `#hash` changed) does not leave
          // the page, so active navigation blockers are not triggered.
          let blockable = case same_page, previous, entry.id {
            True, _, _ -> False
            False, Some(from), Some(to) ->
              from.lineage == to.lineage && from.index != to.index
            False, Some(_), None | False, None, Some(_) | False, None, None ->
              False
          }
          let fallback_index = case same_page {
            True -> before.index
            False -> 0
          }
          let index = index_of(entry, fallback_index)
          // Unknown or foreign entries have no reversible delta relative to the router.
          case blockable, ffi.get_ref(router.blocks) {
            True, [newest, ..] -> {
              let accepted_ref = ffi.new_ref(False)
              let pending =
                PendingPop(
                  entry: entry,
                  target_index: index,
                  seq: before.seq,
                  accepted: accepted_ref,
                  blocker_id: newest.id,
                )
              ffi.set_ref(router.pending_pop, Some(pending))
              let _ = ffi.try_call(fn() { newest.on_attempt(AttemptGo(index)) })
              ffi.set_ref(router.pending_pop, None)
              ffi.get_ref(accepted_ref)
            }
            False, _ | True, [] ->
              accept_location(router, entry, Some(target), NavPop, index)
          }
        }
      }
    }
  }
}

@target(javascript)
fn index_of(entry: HistoryEntry, fallback: Int) -> Int {
  case entry.id {
    Some(id) -> id.index
    None -> fallback
  }
}

@target(javascript)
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

@target(javascript)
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
    url -> url
  }
}

@target(javascript)
fn split_url_and_hash_for(routes: Route(a), raw: String) -> #(String, String) {
  let clean = normalize_url_string(raw)
  case route.base(routes) == "#" {
    True -> #(clean, "")
    False ->
      case string.split_once(clean, on: "#") {
        Ok(#(before, fragment)) -> {
          let url_part = case before {
            "" -> "/"
            other -> other
          }
          #(url_part, "#" <> fragment)
        }
        Error(Nil) -> #(clean, "")
      }
  }
}

@target(erlang)
fn split_url_and_hash_for(routes: Route(a), raw: String) -> #(String, String) {
  let clean = normalize_url_string(raw)
  case route.base(routes) == "#" {
    True -> #(clean, "")
    False ->
      case ffi.split_once_ascii_byte(clean, 35) {
        Ok(#(before, fragment)) -> {
          let url_part = case before {
            "" -> "/"
            other -> other
          }
          #(url_part, "#" <> fragment)
        }
        Error(Nil) -> #(clean, "")
      }
  }
}

// --- Immutable BEAM router and screen stack ---

@target(erlang)
/// Create a read-only static router for SSR.
pub fn static(routes: Route(a), url: String, fallback: a) -> Router(a) {
  let raw = normalize_url_string(url)
  let #(url, hash) = split_url_and_hash_for(routes, raw)
  let parsed = option.unwrap(route.parse_url(routes, raw), fallback)
  let id = "router:" <> fresh_key()
  Router(
    id: id,
    sub_key: subscription.sub_key(id),
    routes: routes,
    fallback: fallback,
    location: Location(parsed, url, hash, NavInitial, 0, 0),
  )
}

@target(erlang)
/// Read the current `Location(a)` of `router`.
pub fn current(router: Router(a)) -> Location(a) {
  router.location
}

@target(erlang)
fn navigate_route(
  _router: Router(a),
  _target: a,
  _mode: HistoryMode,
) -> NavigationResult {
  Ok(Blocked)
}

@target(erlang)
fn navigate_href(
  _router: Router(a),
  _href: String,
  _mode: HistoryMode,
) -> NavigationResult {
  Ok(Blocked)
}

@target(erlang)
pub fn patch_search(
  _router: Router(a),
  _next_route: a,
  _mode: HistoryMode,
) -> Result(PatchOutcome, NavigationError) {
  Ok(PatchBlocked)
}

@target(erlang)
pub fn go(_router: Router(a), _delta: Int) -> NavigationResult {
  Ok(Blocked)
}

@target(erlang)
/// A static router cannot register navigation blockers.
pub fn is_blocked(_router: Router(a)) -> Bool {
  False
}

@target(erlang)
pub fn block_keys(_router: Router(a)) -> List(String) {
  []
}

@target(erlang)
pub fn subscription(
  router: Router(a),
  to_msg: fn(Location(a)) -> msg,
) -> Subscription(msg) {
  pop_subscription(router, "lui/router")
  |> subscription.map(to_msg)
}

@target(erlang)
fn pop_subscription(
  router: Router(a),
  name: String,
) -> Subscription(Location(a)) {
  subscription.make_keyed_as(router.sub_key, name, router.id, fn(_) { noop })
}

@target(erlang)
fn route_change_subscription(
  router: Router(a),
  name: String,
  _pop_only: Bool,
) -> Subscription(Location(a)) {
  pop_subscription(router, name)
}

@target(erlang)
pub fn push_cmd(
  _router: Router(a),
  _target: a,
  _to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.noop_task("router:push", noop) |> command.on_work
}

@target(erlang)
pub fn replace_cmd(
  _router: Router(a),
  _target: a,
  _to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.noop_task("router:replace", noop) |> command.on_work
}

@target(erlang)
pub fn back_cmd(
  _router: Router(a),
  _to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.noop_task("router:back", noop) |> command.on_work
}

@target(erlang)
pub fn forward_cmd(
  _router: Router(a),
  _to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.noop_task("router:forward", noop) |> command.on_work
}

@target(erlang)
pub fn go_cmd(
  _router: Router(a),
  _delta: Int,
  _to_msg: fn(NavigationResult) -> msg,
) -> Command(msg) {
  command.noop_task("router:go", noop) |> command.on_work
}

@target(erlang)
pub fn patch_search_command(
  _router: Router(a),
  _next_route: a,
  _mode: HistoryMode,
  _on_result: fn(Result(PatchOutcome, NavigationError)) -> msg,
) -> Command(msg) {
  command.noop_task("router:patch-search", noop) |> command.on_work
}

@target(erlang)
pub fn stack_init(initial_route: a) -> RouteStack(a) {
  RouteStack(
    items: [StackItem(StackEntry(id: 0, route: initial_route), 0, 0)],
    next_id: 1,
  )
}

@target(erlang)
pub fn stack_push(stack: RouteStack(a), target: a) -> RouteStack(a) {
  let #(items, next_id) = push_stack_item(stack.items, stack.next_id, target)
  RouteStack(items, next_id)
}

@target(erlang)
pub fn stack_replace(
  stack: RouteStack(a),
  routes: Route(a),
  target: a,
) -> RouteStack(a) {
  case stack.items {
    [] -> stack_init(target)
    items -> {
      let #(next_items, next_id) =
        replace_top_item(routes, items, stack.next_id, target)
      RouteStack(next_items, next_id)
    }
  }
}

@target(erlang)
pub fn stack_pop(stack: RouteStack(a)) -> RouteStack(a) {
  let depth = stack_depth(stack)
  case depth <= 1 {
    True -> stack
    False ->
      RouteStack(..stack, items: list.take(stack.items, up_to: depth - 1))
  }
}

@target(erlang)
pub fn stack_follow(
  routes: Route(a),
  stack: RouteStack(a),
  location: Location(a),
) -> RouteStack(a) {
  let index = int.max(0, location.index)
  let #(items, next_id) =
    follow_stack_items(
      routes,
      stack.items,
      stack.next_id,
      index,
      location.route,
    )
  RouteStack(items, next_id)
}

@target(erlang)
pub fn render_stack(
  stack: RouteStack(a),
  render_screen: fn(StackEntry(a)) -> Node(msg),
) -> Node(msg) {
  case stack_top(stack) {
    None -> view.empty()
    Some(top) -> {
      let keys =
        list.map(stack.items, fn(item) { stack_keep_key(item.entry.id) })
      view.keep_alive_when(
        stack_keep_key(top.id),
        fn(key) { list.contains(keys, key) },
        render_screen(top),
      )
    }
  }
}
