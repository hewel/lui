import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import lui/command.{type Command}
import lui/internal/ffi.{type Erased, type MutMap, type Ref}
import lui/renderer.{type MountOptions, MountOptions}
import lui/step.{type SharedKey}
import lui/subscription.{type Subscription}

/// Asynchronous query result state ported from `@effect/ui`'s `AsyncResult` / `Query.ts`.
pub type AsyncResult(a, e) {
  /// No data has been loaded yet and no fetch is currently running.
  Initial
  /// Initial fetch is in flight (or refetch with `drop_previous: True`).
  Loading
  /// Data is available; `waiting: True` indicates stale-while-revalidate background refresh.
  Success(value: a, waiting: Bool, updated_at: Int)
  /// Last fetch failed; `previous` retains the last known `Success` value unless `drop_previous: True`.
  Failure(error: e, waiting: Bool, previous: Option(a))
}

pub type FetchError(e) {
  FetchFailed(e)
  FetchCancelled
}

/// Declarative definition for a keyed cached query.
pub type QueryDef(args, a, e) {
  QueryDef(
    name: String,
    key_fn: fn(args) -> String,
    fetch: fn(args, fn(Result(a, e)) -> Nil) -> fn() -> Nil,
    stale_ms: Int,
    drop_previous: Bool,
    redacted: Bool,
    tags: List(String),
  )
}

/// Optional codec for lossless SSR dehydration/hydration of custom Gleam types.
pub type QueryCodec(a) {
  QueryCodec(
    encode: fn(a) -> Result(Erased, String),
    decode: fn(Erased) -> Result(a, String),
  )
}

pub fn string_codec() -> QueryCodec(String) {
  QueryCodec(fn(value) { Ok(ffi.unsafe_coerce(value)) }, ffi.decode_json_string)
}

pub fn int_codec() -> QueryCodec(Int) {
  QueryCodec(fn(value) { Ok(ffi.unsafe_coerce(value)) }, ffi.decode_json_int)
}

pub fn float_codec() -> QueryCodec(Float) {
  QueryCodec(fn(value) { Ok(ffi.unsafe_coerce(value)) }, ffi.decode_json_float)
}

pub fn bool_codec() -> QueryCodec(Bool) {
  QueryCodec(fn(value) { Ok(ffi.unsafe_coerce(value)) }, ffi.decode_json_bool)
}

/// Opaque rollback handle returned by `set_data` and `update_data`.
pub opaque type OptimisticSnapshot {
  OptimisticSnapshot(
    client: QueryClient,
    entry: CacheEntry,
    write_token: Int,
    previous: EntryState,
  )
}

type ErasedCodec {
  ErasedCodec(
    encode: fn(Erased) -> Result(Erased, String),
    decode: fn(Erased) -> Result(Erased, String),
    redacted: Bool,
  )
}

type Waiter {
  Waiter(
    id: Int,
    settle: fn(Result(Erased, Erased)) -> Nil,
    cancel: fn() -> Nil,
  )
}

type RunStatus {
  Starting
  Running(cancel: fn() -> Nil)
  Cancelled
  Settled
}

type InFlight {
  InFlight(id: Int, status: Ref(RunStatus), waiters: Ref(List(Waiter)))
}

type EntryState {
  EntryState(
    result: AsyncResult(Erased, Erased),
    invalidated: Bool,
    pending_wire: Option(#(Erased, Int)),
    write_token: Int,
  )
}

type CacheEntry {
  CacheEntry(
    id: Int,
    key: String,
    name: String,
    subkey: String,
    redacted: Ref(Bool),
    tags: Ref(List(String)),
    state: Ref(EntryState),
    in_flight: Ref(Option(InFlight)),
    subscribers: MutMap(Int, fn(AsyncResult(Erased, Erased)) -> Nil),
    refetch: Ref(Option(fn() -> Nil)),
  )
}

/// Keyed query cache with in-flight deduplication, stale-while-revalidate,
/// key/prefix/tag invalidation, optimistic updates with rollback, and SSR dehydration.
pub opaque type QueryClient {
  QueryClient(
    entries: MutMap(String, CacheEntry),
    codecs: MutMap(String, ErasedCodec),
    now: fn() -> Int,
  )
}

// --- AsyncResult Helpers ---

pub fn is_initial(result: AsyncResult(a, e)) -> Bool {
  case result {
    Initial -> True
    Loading | Success(..) | Failure(..) -> False
  }
}

pub fn is_loading(result: AsyncResult(a, e)) -> Bool {
  case result {
    Loading -> True
    Initial | Success(..) | Failure(..) -> False
  }
}

pub fn is_success(result: AsyncResult(a, e)) -> Bool {
  case result {
    Success(..) -> True
    Initial | Loading | Failure(..) -> False
  }
}

pub fn is_failure(result: AsyncResult(a, e)) -> Bool {
  case result {
    Failure(..) -> True
    Initial | Loading | Success(..) -> False
  }
}

/// Return `True` when a fetch is currently in flight (`Loading` or `waiting: True`).
pub fn is_waiting(result: AsyncResult(a, e)) -> Bool {
  case result {
    Initial -> False
    Loading -> True
    Success(waiting: w, ..) -> w
    Failure(waiting: w, ..) -> w
  }
}

/// Extract the latest available value (`Success.value` or `Failure.previous`).
pub fn value(result: AsyncResult(a, e)) -> Option(a) {
  case result {
    Success(value: v, ..) -> Some(v)
    Failure(previous: prev, ..) -> prev
    Initial | Loading -> None
  }
}

/// Extract the error if the result is `Failure`.
pub fn error(result: AsyncResult(a, e)) -> Option(e) {
  case result {
    Failure(error: err, ..) -> Some(err)
    Initial | Loading | Success(..) -> None
  }
}

/// Return the available value or `default`.
pub fn get_or_else(result: AsyncResult(a, e), default: a) -> a {
  option.unwrap(value(result), or: default)
}

/// Transform the success/previous value inside an `AsyncResult`.
pub fn map(result: AsyncResult(a, e), f: fn(a) -> b) -> AsyncResult(b, e) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Success(value: v, waiting: w, updated_at: ts) ->
      Success(value: f(v), waiting: w, updated_at: ts)
    Failure(error: err, waiting: w, previous: prev) ->
      Failure(error: err, waiting: w, previous: option.map(prev, with: f))
  }
}

/// Transform the error value inside an `AsyncResult`.
pub fn map_error(
  result: AsyncResult(a, e1),
  f: fn(e1) -> e2,
) -> AsyncResult(a, e2) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Success(value: v, waiting: w, updated_at: ts) ->
      Success(value: v, waiting: w, updated_at: ts)
    Failure(error: err, waiting: w, previous: prev) ->
      Failure(error: f(err), waiting: w, previous: prev)
  }
}

/// Chain a function returning an `AsyncResult` over a `Success`.
pub fn flat_map(
  result: AsyncResult(a, e),
  f: fn(a) -> AsyncResult(b, e),
) -> AsyncResult(b, e) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Failure(error: err, waiting: w, previous: _) ->
      Failure(error: err, waiting: w, previous: None)
    Success(value: v, waiting: w, ..) ->
      case f(v) {
        Success(value: b, waiting: bw, updated_at: ts) ->
          Success(value: b, waiting: w || bw, updated_at: ts)
        Failure(error: err, waiting: fw, previous: prev) ->
          Failure(error: err, waiting: w || fw, previous: prev)
        Initial -> Initial
        Loading -> Loading
      }
  }
}

/// Combine a list of `AsyncResult`s: fails on first `Failure`, else `Loading`/`Initial`
/// if any entry is unsettled, else `Success` with all values in order.
pub fn all_results(
  results: List(AsyncResult(a, e)),
) -> AsyncResult(List(a), e) {
  combine_results(results, [], False, 0, False)
}

fn combine_results(
  remaining: List(AsyncResult(a, e)),
  acc_rev: List(a),
  any_waiting: Bool,
  latest_ts: Int,
  saw_loading: Bool,
) -> AsyncResult(List(a), e) {
  case remaining {
    [] ->
      case saw_loading {
        True -> Loading
        False ->
          Success(
            value: list.reverse(acc_rev),
            waiting: any_waiting,
            updated_at: latest_ts,
          )
      }
    [Failure(error: err, waiting: w, ..), ..] ->
      Failure(error: err, waiting: w || any_waiting, previous: None)
    [Initial, ..rest] ->
      case has_failure(rest) {
        Some(f) -> f
        None ->
          case saw_loading || has_loading(rest) {
            True -> Loading
            False -> Initial
          }
      }
    [Loading, ..rest] ->
      case has_failure(rest) {
        Some(f) -> f
        None -> Loading
      }
    [Success(value: v, waiting: w, updated_at: ts), ..rest] -> {
      let next_ts = case ts > latest_ts {
        True -> ts
        False -> latest_ts
      }
      combine_results(
        rest,
        [v, ..acc_rev],
        any_waiting || w,
        next_ts,
        saw_loading,
      )
    }
  }
}

fn has_failure(
  items: List(AsyncResult(a, e)),
) -> Option(AsyncResult(List(a), e)) {
  case items {
    [] -> None
    [Failure(error: err, waiting: w, ..), ..] ->
      Some(Failure(error: err, waiting: w, previous: None))
    [Initial, ..rest] | [Loading, ..rest] | [Success(..), ..rest] ->
      has_failure(rest)
  }
}

fn has_loading(items: List(AsyncResult(a, e))) -> Bool {
  list.any(items, is_loading)
}

// --- QueryDef Constructors & Builders ---

/// Define a keyed query with sensible defaults (`stale_ms: 0`, `drop_previous: False`, `redacted: False`).
pub fn define(
  name name: String,
  key_fn key_fn: fn(args) -> String,
  fetch fetch: fn(args, fn(Result(a, e)) -> Nil) -> fn() -> Nil,
) -> QueryDef(args, a, e) {
  QueryDef(
    name: name,
    key_fn: key_fn,
    fetch: fetch,
    stale_ms: 0,
    drop_previous: False,
    redacted: False,
    tags: [],
  )
}

/// Set how long (in milliseconds) a `Success` entry stays fresh before stale-while-revalidate refetch.
pub fn with_stale_ms(
  def: QueryDef(args, a, e),
  stale_ms: Int,
) -> QueryDef(args, a, e) {
  let clamped = case stale_ms < 0 {
    True -> 0
    False -> stale_ms
  }
  QueryDef(..def, stale_ms: clamped)
}

/// Configure whether stale/failed refetches drop previous data (`Loading` / `previous: None`).
pub fn with_drop_previous(
  def: QueryDef(args, a, e),
  drop_previous: Bool,
) -> QueryDef(args, a, e) {
  QueryDef(..def, drop_previous: drop_previous)
}

/// Mark a query as redacted so its cached values are strictly excluded from SSR `dehydrate()`.
pub fn with_redacted(
  def: QueryDef(args, a, e),
  redacted: Bool,
) -> QueryDef(args, a, e) {
  QueryDef(..def, redacted: redacted)
}

/// Attach invalidation tags to a query definition (invalidatable via `invalidate_tag`).
pub fn with_tags(
  def: QueryDef(args, a, e),
  tags: List(String),
) -> QueryDef(args, a, e) {
  QueryDef(..def, tags: tags)
}

/// Compute the canonical cache key string for `(def, args)`.
pub fn cache_key(def: QueryDef(args, a, e), args: args) -> String {
  storage_key(def.name, def.key_fn(args))
}

fn storage_key(name: String, subkey: String) -> String {
  "q:" <> escape_key_segment(name) <> ":" <> escape_key_segment(subkey)
}

fn escape_key_segment(segment: String) -> String {
  segment
  |> string.replace(each: "%", with: "%25")
  |> string.replace(each: ":", with: "%3A")
  |> string.replace(each: "*", with: "%2A")
}

// --- QueryClient Lifecycle ---

/// Create a new `QueryClient` backed by the host wall clock (`ffi.now_ms`).
pub fn new_client() -> QueryClient {
  QueryClient(entries: ffi.map_new(), codecs: ffi.map_new(), now: ffi.now_ms)
}

/// Create a `QueryClient` with a deterministic custom clock (ideal for unit tests).
pub fn new_client_with_clock(now: fn() -> Int) -> QueryClient {
  QueryClient(entries: ffi.map_new(), codecs: ffi.map_new(), now: now)
}

/// Shared-state channel key for injecting a `QueryClient` through component trees.
pub fn client_shared_key() -> SharedKey(QueryClient, Nil) {
  step.shared_key("lui/query:client")
}

/// Register a custom JSON-compatible codec for `def.name` to support lossless SSR
/// dehydration/hydration of custom Gleam record or union types.
pub fn register_codec(
  client: QueryClient,
  def: QueryDef(args, a, e),
  codec: QueryCodec(a),
) -> Nil {
  let erased_codec =
    ErasedCodec(
      encode: fn(raw) { codec.encode(ffi.unsafe_coerce(raw)) },
      decode: fn(raw) { result.map(codec.decode(raw), ffi.unsafe_coerce) },
      redacted: def.redacted,
    )
  ffi.map_set(client.codecs, def.name, erased_codec)
  list.each(ffi.map_values(client.entries), fn(entry) {
    case entry.name == def.name {
      True -> {
        case def.redacted {
          True -> ffi.set_ref(entry.redacted, True)
          False -> Nil
        }
        decode_if_registered(client, entry)
      }
      False -> Nil
    }
  })
}

/// Read the current cached `AsyncResult` without triggering a network fetch.
pub fn peek(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> AsyncResult(a, e) {
  let key = cache_key(def, args)
  case ffi.map_get(client.entries, key) {
    None -> Initial
    Some(entry) -> coerce_result(ffi.get_ref(entry.state).result)
  }
}

/// Check whether the cache contains this exact canonical key.
pub fn has_key(client: QueryClient, key: String) -> Bool {
  ffi.map_has(client.entries, key)
}

/// Return the number of entries currently stored in the cache.
pub fn size(client: QueryClient) -> Int {
  ffi.map_size(client.entries)
}

/// Fetch `(def, args)` with caching, in-flight deduplication, and stale-while-revalidate.
///
/// Returns a cancel thunk that detaches this caller's waiter (and cancels the underlying
/// request if no other waiters or active subscribers remain).
pub fn fetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
) -> fn() -> Nil {
  fetch_with(client, def, args, on_done, noop)
}

/// Force an immediate refetch for `(def, args)`, cancelling any superseded in-flight fetch.
pub fn refetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
) -> fn() -> Nil {
  let entry = get_or_create_entry(client, def, args)
  cancel_in_flight(entry)
  start_or_join(client, entry, def, args, new_waiter(on_done, noop))
}

/// Warm the cache for `(def, args)` if stale and not already in flight.
pub fn prefetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  let entry = get_or_create_entry(client, def, args)
  case ffi.get_ref(entry.in_flight) {
    Some(_) -> Nil
    None ->
      case is_entry_fresh(client, entry, def.stale_ms) {
        True -> Nil
        False -> {
          let _ = start_fetch(client, entry, def, args, None)
          Nil
        }
      }
  }
}

/// Subscribe to live `AsyncResult` transitions for `(def, args)`.
///
/// Immediately emits the current state or starts a stale-while-revalidate fetch.
/// Returns an `unsubscribe` cleanup thunk.
pub fn subscribe(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_change: fn(AsyncResult(a, e)) -> Nil,
) -> fn() -> Nil {
  let entry = get_or_create_entry(client, def, args)

  let sub_id = ffi.next_uid()
  let erased_cb = fn(raw_res) { on_change(coerce_result(raw_res)) }
  ffi.map_set(entry.subscribers, sub_id, erased_cb)

  case ffi.get_ref(entry.in_flight) {
    Some(_) ->
      run_guarded(fn() {
        on_change(coerce_result(ffi.get_ref(entry.state).result))
      })
    None ->
      case is_entry_fresh(client, entry, def.stale_ms) {
        True ->
          run_guarded(fn() {
            on_change(coerce_result(ffi.get_ref(entry.state).result))
          })
        False -> {
          let _ = start_fetch(client, entry, def, args, None)
          Nil
        }
      }
  }

  fn() {
    case ffi.map_delete(entry.subscribers, sub_id) {
      True -> maybe_cancel_if_unused(entry)
      False -> Nil
    }
  }
}

// --- Optimistic Updates & Rollback ---

/// Optimistically write `value` into the cache for `(def, args)`, notifying subscribers,
/// and return an `OptimisticSnapshot` that can undo the write via `rollback`.
pub fn set_data(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  value: a,
) -> OptimisticSnapshot {
  let updated_at = client.now()
  let entry = get_or_create_entry(client, def, args)
  let previous = ffi.get_ref(entry.state)
  let write_token = ffi.next_uid()
  let next =
    EntryState(
      Success(ffi.unsafe_coerce(value), False, updated_at),
      False,
      None,
      write_token,
    )
  ffi.set_ref(entry.state, next)
  notify_subscribers(entry, next)
  OptimisticSnapshot(client, entry, write_token, previous)
}

/// Optimistically transform the current cached value (`Option(a)`) for `(def, args)`,
/// returning an `OptimisticSnapshot` for rollback on mutation error.
pub fn update_data(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  updater: fn(Option(a)) -> a,
) -> OptimisticSnapshot {
  let current = value(peek(client, def, args))
  set_data(client, def, args, updater(current))
}

/// Restore the preceding state if this optimistic write still owns the live entry.
pub fn rollback(snapshot: OptimisticSnapshot) -> Nil {
  let entry = snapshot.entry
  case
    is_live(snapshot.client, entry)
    && ffi.get_ref(entry.state).write_token == snapshot.write_token
  {
    False -> Nil
    True -> {
      ffi.set_ref(entry.state, snapshot.previous)
      notify_subscribers(entry, snapshot.previous)
      case
        ffi.get_ref(entry.state).write_token == snapshot.previous.write_token
      {
        True -> decode_if_registered(snapshot.client, entry)
        False -> Nil
      }
    }
  }
}

/// Remove a single cached entry and cancel any in-flight request for it.
pub fn remove_data(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  let key = cache_key(def, args)
  case ffi.map_get(client.entries, key) {
    None -> Nil
    Some(entry) -> {
      let _ = ffi.map_delete(client.entries, key)
      let cancel = detach_in_flight(entry)
      let next = EntryState(Initial, False, None, ffi.next_uid())
      ffi.set_ref(entry.state, next)
      cancel()
      notify_subscribers(entry, next)
      ffi.map_clear(entry.subscribers)
    }
  }
}

/// Cancel all in-flight fetches and clear every entry from the cache.
pub fn clear(client: QueryClient) -> Nil {
  let entries = ffi.map_values(client.entries)
  let cancels =
    list.map(entries, fn(entry) {
      ffi.map_clear(entry.subscribers)
      detach_in_flight(entry)
    })
  ffi.map_clear(client.entries)
  list.each(cancels, fn(cancel) { cancel() })
}

/// Alias of `clear` for tearing down a `QueryClient`.
pub fn dispose(client: QueryClient) -> Nil {
  clear(client)
}

// --- Invalidation (Key, Entry, Query, Prefix, Tag) ---

/// Invalidate a single entry by its exact cache key string.
pub fn invalidate_key(client: QueryClient, key: String) -> Nil {
  case ffi.map_get(client.entries, key) {
    None -> Nil
    Some(entry) -> invalidate_cache_entry(client, entry)
  }
}

/// Invalidate a specific `(def, args)` entry.
pub fn invalidate_entry(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  invalidate_key(client, cache_key(def, args))
}

/// Invalidate all cached entries belonging to `def.name`.
pub fn invalidate_query(client: QueryClient, def: QueryDef(args, a, e)) -> Nil {
  invalidate_matching(client, fn(entry) { entry.name == def.name })
}

/// Invalidate every cached entry whose cache key starts with `prefix`.
pub fn invalidate_prefix(client: QueryClient, prefix: String) -> Nil {
  invalidate_matching(client, fn(entry) {
    string.starts_with(entry.key, prefix)
  })
}

/// Invalidate every cached entry tagged with `tag`.
pub fn invalidate_tag(client: QueryClient, tag: String) -> Nil {
  invalidate_matching(client, fn(entry) {
    list.contains(ffi.get_ref(entry.tags), tag)
  })
}

/// Invalidate a batch of keys, prefixes, or tags (used by `MountOptions.on_invalidate`).
///
/// Matches exact canonical keys, query names, canonical key prefixes ending in `*`
/// (e.g. `"q:users:*"`), and tags (`"tag:<name>"` or a bare tag).
pub fn invalidate_keys(client: QueryClient, keys: List(String)) -> Nil {
  invalidate_matching(client, fn(entry) {
    list.any(keys, fn(token) { matches_invalidation(entry, token) })
  })
}

fn matches_invalidation(entry: CacheEntry, token: String) -> Bool {
  case token {
    "tag:" <> tag -> list.contains(ffi.get_ref(entry.tags), tag)
    _ ->
      entry.key == token
      || entry.name == token
      || list.contains(ffi.get_ref(entry.tags), token)
      || {
        string.ends_with(token, "*")
        && string.starts_with(entry.key, string.drop_end(token, 1))
      }
  }
}

fn invalidate_matching(
  client: QueryClient,
  matches: fn(CacheEntry) -> Bool,
) -> Nil {
  // Each live identity occurs once in the map. Select all matches before any callback runs.
  let matched = list.filter(ffi.map_values(client.entries), matches)
  list.each(matched, fn(entry) { invalidate_cache_entry(client, entry) })
}

// --- SSR Dehydration & Hydration ---

/// Serialize non-redacted `Success` entries with registered codecs into a v2 snapshot.
pub fn dehydrate(client: QueryClient) -> String {
  let rows =
    list.filter_map(ffi.map_values(client.entries), fn(entry) {
      case ffi.get_ref(entry.redacted), ffi.get_ref(entry.state).result {
        False, Success(value: value, updated_at: updated_at, ..) ->
          case ffi.map_get(client.codecs, entry.name) {
            Some(codec) ->
              case codec.redacted {
                True -> Error("Query is redacted")
                False ->
                  case ffi.try_call(fn() { codec.encode(value) }) {
                    Ok(Ok(wire)) ->
                      Ok(#(entry.name, entry.subkey, wire, updated_at))
                    Ok(Error(err)) -> Error(err)
                    Error(err) -> Error(err)
                  }
              }
            None -> Error("No query codec")
          }
        True, _ | False, Initial | False, Loading | False, Failure(..) ->
          Error("Query is not serializable")
      }
    })
  case ffi.encode_query_snapshot(rows) {
    Ok(json) -> json
    Error(_) -> "{\"v\":2,\"rows\":[]}"
  }
}

/// Dehydrate the cache and escape `<`, U+2028, and U+2029 for safe inline `<script>` embedding.
pub fn dehydrate_for_script(client: QueryClient) -> String {
  ffi.escape_json_for_script(dehydrate(client))
}

/// Restore a dehydrated JSON snapshot into `client`, updating existing or creating new cache
/// entries and notifying any already-attached subscribers.
pub fn hydrate(client: QueryClient, raw_json: String) -> Result(Nil, String) {
  use rows <- result.try(ffi.decode_query_snapshot(raw_json))
  let entries =
    list.map(rows, fn(row) {
      let #(name, subkey, wire, updated_at) = row
      let entry = find_or_create_entry(client, name, subkey)
      case ffi.map_get(client.codecs, name) {
        Some(codec) if codec.redacted -> ffi.set_ref(entry.redacted, True)
        Some(_) | None -> Nil
      }
      let state = ffi.get_ref(entry.state)
      ffi.set_ref(
        entry.state,
        EntryState(
          ..state,
          pending_wire: Some(#(wire, updated_at)),
          write_token: ffi.next_uid(),
        ),
      )
      entry
    })
  list.each(entries, fn(entry) { decode_if_registered(client, entry) })
  Ok(Nil)
}

// --- Command & Subscription Integration Helpers ---

/// Build a cancellable `Command(msg)` that fetches `(def, args)` through `client`.
pub fn fetch_command(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  to_msg: fn(Result(a, e)) -> msg,
) -> Command(msg) {
  command.task_cancellable("query:" <> cache_key(def, args), fn(resolve, _fail) {
    fetch_with(client, def, args, fn(res) { resolve(Some(to_msg(res))) }, fn() {
      resolve(None)
    })
  })
}

/// Build a command with typed fetch failures and an explicit cancellation outcome.
pub fn fallible_fetch_command(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> command.Unmatched(a, FetchError(e)) {
  command.fallible_task("query:" <> cache_key(def, args), fn(resolve, _fail) {
    fetch_with(
      client,
      def,
      args,
      fn(res) { resolve(result.map_error(res, FetchFailed)) },
      fn() { resolve(Error(FetchCancelled)) },
    )
  })
}

/// Build a silent fire-and-forget `Command` that prefetches `(def, args)` into `client`.
pub fn prefetch_command(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Command(msg) {
  command.noop_task("query:prefetch:" <> cache_key(def, args), fn() {
    prefetch(client, def, args)
  })
}

/// Build a silent `Command` that invalidates `keys` on `client`.
pub fn invalidate_command(
  client: QueryClient,
  keys: List(String),
) -> Command(msg) {
  command.noop_task("query:invalidate", fn() { invalidate_keys(client, keys) })
}

/// Build a keyed `Subscription(msg)` watching `(def, args)` on `client`.
///
/// Re-renders with the same cache key keep the underlying cache subscription alive
/// while still delivering messages through the latest `to_msg` mapper.
pub fn watch_subscription(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  to_msg: fn(AsyncResult(a, e)) -> msg,
) -> Subscription(msg) {
  let key = cache_key(def, args)
  subscription.make("query:" <> key, key, fn(dispatch) {
    subscribe(client, def, args, dispatch)
  })
  |> subscription.map(to_msg)
}

/// Alias of `watch_subscription`.
pub fn subscription(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  to_msg: fn(AsyncResult(a, e)) -> msg,
) -> Subscription(msg) {
  watch_subscription(client, def, args, to_msg)
}

/// Wire `MountOptions.on_invalidate` so `command.invalidate` / `command.with_invalidate`
/// automatically invalidate matching entries on `client`.
pub fn attach_to_mount_options(
  opts: MountOptions,
  client: QueryClient,
) -> MountOptions {
  let prev = opts.on_invalidate
  MountOptions(
    ..opts,
    on_invalidate: Some(fn(keys) {
      invalidate_keys(client, keys)
      case prev {
        Some(cb) -> cb(keys)
        None -> Nil
      }
    }),
  )
}

// --- Internal Cache Engine ---

fn noop() -> Nil {
  Nil
}

fn coerce_result(raw: AsyncResult(Erased, Erased)) -> AsyncResult(a, e) {
  ffi.unsafe_coerce(raw)
}

fn get_or_create_entry(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> CacheEntry {
  let entry = find_or_create_entry(client, def.name, def.key_fn(args))
  case def.redacted {
    True -> ffi.set_ref(entry.redacted, True)
    False -> Nil
  }
  ffi.set_ref(entry.tags, def.tags)
  ffi.set_ref(
    entry.refetch,
    Some(fn() { start_fetch(client, entry, def, args, None) }),
  )
  entry
}

fn find_or_create_entry(
  client: QueryClient,
  name: String,
  subkey: String,
) -> CacheEntry {
  let key = storage_key(name, subkey)
  case ffi.map_get(client.entries, key) {
    Some(entry) -> entry
    None -> {
      let initial_redacted = case ffi.map_get(client.codecs, name) {
        Some(codec) -> codec.redacted
        None -> False
      }
      let entry =
        CacheEntry(
          id: ffi.next_uid(),
          key: key,
          name: name,
          subkey: subkey,
          redacted: ffi.new_ref(initial_redacted),
          tags: ffi.new_ref([]),
          state: ffi.new_ref(EntryState(Initial, False, None, ffi.next_uid())),
          in_flight: ffi.new_ref(None),
          subscribers: ffi.map_new(),
          refetch: ffi.new_ref(None),
        )
      ffi.map_set(client.entries, key, entry)
      entry
    }
  }
}

fn is_live(client: QueryClient, entry: CacheEntry) -> Bool {
  case ffi.map_get(client.entries, entry.key) {
    Some(current) -> current.id == entry.id
    None -> False
  }
}

fn decode_if_registered(client: QueryClient, entry: CacheEntry) -> Nil {
  case ffi.get_ref(entry.state).pending_wire {
    None -> Nil
    Some(_) ->
      case is_live(client, entry), ffi.map_get(client.codecs, entry.name) {
        True, Some(codec) -> decode_pending(client, entry, codec)
        True, None | False, _ -> Nil
      }
  }
}

fn decode_pending(
  client: QueryClient,
  entry: CacheEntry,
  codec: ErasedCodec,
) -> Nil {
  let state = ffi.get_ref(entry.state)
  case state.pending_wire {
    None -> Nil
    Some(#(wire, updated_at)) -> {
      let token = ffi.next_uid()
      let cleared = EntryState(..state, pending_wire: None, write_token: token)
      ffi.set_ref(entry.state, cleared)
      case ffi.try_call(fn() { codec.decode(wire) }) {
        Ok(Error(_)) | Error(_) -> Nil
        Ok(Ok(decoded)) ->
          case
            is_live(client, entry)
            && ffi.get_ref(entry.state).write_token == token
          {
            False -> Nil
            True -> {
              let waiting = option.is_some(ffi.get_ref(entry.in_flight))
              let next =
                EntryState(
                  ..cleared,
                  result: Success(decoded, waiting, updated_at),
                  invalidated: False,
                )
              ffi.set_ref(entry.state, next)
              notify_subscribers(entry, next)
            }
          }
      }
    }
  }
}

fn fresh_value(
  client: QueryClient,
  entry: CacheEntry,
  stale_ms: Int,
) -> Option(Erased) {
  let state = ffi.get_ref(entry.state)
  case state.result {
    Success(value: value, updated_at: timestamp, ..) ->
      case
        !state.invalidated
        && stale_ms > 0
        && client.now() - timestamp < stale_ms
      {
        True -> Some(value)
        False -> None
      }
    Initial | Loading | Failure(..) -> None
  }
}

fn is_entry_fresh(
  client: QueryClient,
  entry: CacheEntry,
  stale_ms: Int,
) -> Bool {
  option.is_some(fresh_value(client, entry, stale_ms))
}

fn fetch_with(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
  on_cancel: fn() -> Nil,
) -> fn() -> Nil {
  let entry = get_or_create_entry(client, def, args)
  case ffi.get_ref(entry.in_flight) {
    Some(run) -> attach_waiter(entry, run, new_waiter(on_done, on_cancel))
    None ->
      case fresh_value(client, entry, def.stale_ms) {
        Some(value) -> {
          on_done(Ok(ffi.unsafe_coerce(value)))
          noop
        }
        None ->
          start_or_join(
            client,
            entry,
            def,
            args,
            new_waiter(on_done, on_cancel),
          )
      }
  }
}

fn start_or_join(
  client: QueryClient,
  entry: CacheEntry,
  def: QueryDef(args, a, e),
  args: args,
  waiter: Waiter,
) -> fn() -> Nil {
  case is_live(client, entry), ffi.get_ref(entry.in_flight) {
    False, _ -> {
      waiter.cancel()
      noop
    }
    True, Some(run) -> attach_waiter(entry, run, waiter)
    True, None -> {
      start_fetch(client, entry, def, args, Some(waiter))
      case ffi.get_ref(entry.in_flight) {
        Some(run) if run.id == waiter.id -> fn() {
          detach_waiter(entry, run, waiter.id)
        }
        Some(_) | None -> noop
      }
    }
  }
}

fn to_waiting_state(
  current: AsyncResult(Erased, Erased),
  drop_previous: Bool,
) -> AsyncResult(Erased, Erased) {
  case current {
    Initial | Loading -> Loading
    Success(value: v, updated_at: ts, ..) ->
      case drop_previous {
        True -> Loading
        False -> Success(value: v, waiting: True, updated_at: ts)
      }
    Failure(error: err, previous: prev, ..) ->
      case drop_previous {
        True -> Loading
        False -> Failure(error: err, waiting: True, previous: prev)
      }
  }
}

fn to_idle_state(
  current: AsyncResult(Erased, Erased),
) -> AsyncResult(Erased, Erased) {
  case current {
    Loading -> Initial
    Success(value: v, updated_at: ts, ..) ->
      Success(value: v, waiting: False, updated_at: ts)
    Failure(error: err, previous: prev, ..) ->
      Failure(error: err, waiting: False, previous: prev)
    Initial -> Initial
  }
}

fn start_fetch(
  client: QueryClient,
  entry: CacheEntry,
  def: QueryDef(args, a, e),
  args: args,
  initial_waiter: Option(Waiter),
) -> Nil {
  let #(id, waiters) = case initial_waiter {
    None -> #(ffi.next_uid(), [])
    Some(waiter) -> #(waiter.id, [waiter])
  }
  let run = InFlight(id, ffi.new_ref(Starting), ffi.new_ref(waiters))
  ffi.set_ref(entry.in_flight, Some(run))
  let previous = ffi.get_ref(entry.state)
  let waiting =
    EntryState(
      ..previous,
      result: to_waiting_state(previous.result, def.drop_previous),
      write_token: ffi.next_uid(),
    )
  ffi.set_ref(entry.state, waiting)
  notify_subscribers(entry, waiting)

  case is_active(entry, run) {
    False -> Nil
    True ->
      case
        ffi.try_call(fn() {
          def.fetch(args, fn(outcome) {
            case is_active(entry, run) {
              False -> Nil
              True ->
                settle_fetch(client, entry, run, def.drop_previous, outcome)
            }
          })
        })
      {
        Ok(cancel) ->
          case ffi.get_ref(run.status) {
            Starting -> ffi.set_ref(run.status, Running(cancel))
            Cancelled -> run_guarded(cancel)
            Settled | Running(_) -> Nil
          }
        Error(_) ->
          case is_active(entry, run) {
            True -> cancel_in_flight_notify(entry)
            False -> Nil
          }
      }
  }
}

fn settle_fetch(
  client: QueryClient,
  entry: CacheEntry,
  run: InFlight,
  drop_previous: Bool,
  outcome: Result(a, e),
) -> Nil {
  let updated_at = case outcome {
    Ok(_) -> client.now()
    Error(_) -> 0
  }
  case is_active(entry, run) {
    False -> Nil
    True -> {
      let previous = ffi.get_ref(entry.state)
      let #(settled, invalidated) = case outcome {
        Ok(value) -> #(
          Success(ffi.unsafe_coerce(value), False, updated_at),
          False,
        )
        Error(error) -> #(
          Failure(ffi.unsafe_coerce(error), False, case drop_previous {
            True -> None
            False -> value(previous.result)
          }),
          previous.invalidated,
        )
      }
      let waiters = take_waiters(entry, run, Settled)
      let next = EntryState(settled, invalidated, None, ffi.next_uid())
      ffi.set_ref(entry.state, next)
      notify_subscribers(entry, next)
      let erased: Result(Erased, Erased) = ffi.unsafe_coerce(outcome)
      list.each(list.reverse(waiters), fn(waiter) {
        run_guarded(fn() { waiter.settle(erased) })
      })
    }
  }
}

fn is_active(entry: CacheEntry, run: InFlight) -> Bool {
  case ffi.get_ref(entry.in_flight) {
    Some(active) -> active.id == run.id
    None -> False
  }
}

fn new_waiter(
  on_done: fn(Result(a, e)) -> Nil,
  on_cancel: fn() -> Nil,
) -> Waiter {
  Waiter(
    ffi.next_uid(),
    fn(outcome) { on_done(ffi.unsafe_coerce(outcome)) },
    on_cancel,
  )
}

fn attach_waiter(
  entry: CacheEntry,
  run: InFlight,
  waiter: Waiter,
) -> fn() -> Nil {
  ffi.set_ref(run.waiters, [waiter, ..ffi.get_ref(run.waiters)])
  fn() { detach_waiter(entry, run, waiter.id) }
}

fn detach_waiter(entry: CacheEntry, run: InFlight, id: Int) -> Nil {
  let waiters = ffi.get_ref(run.waiters)
  case list.find(waiters, fn(waiter) { waiter.id == id }) {
    Error(Nil) -> Nil
    Ok(waiter) -> {
      ffi.set_ref(
        run.waiters,
        list.filter(waiters, fn(other) { other.id != id }),
      )
      run_guarded(fn() { maybe_cancel_if_unused(entry) })
      run_guarded(waiter.cancel)
    }
  }
}

fn maybe_cancel_if_unused(entry: CacheEntry) -> Nil {
  case ffi.get_ref(entry.in_flight), ffi.map_size(entry.subscribers) {
    Some(run), 0 ->
      case ffi.get_ref(run.waiters) {
        [] -> cancel_in_flight(entry)
        [_, ..] -> Nil
      }
    Some(_), _ | None, _ -> Nil
  }
}

fn take_waiters(
  entry: CacheEntry,
  run: InFlight,
  status: RunStatus,
) -> List(Waiter) {
  let waiters = ffi.get_ref(run.waiters)
  ffi.set_ref(entry.in_flight, None)
  ffi.set_ref(run.status, status)
  ffi.set_ref(run.waiters, [])
  waiters
}

fn detach_in_flight(entry: CacheEntry) -> fn() -> Nil {
  case ffi.get_ref(entry.in_flight) {
    None -> noop
    Some(run) -> {
      let status = ffi.get_ref(run.status)
      let waiters = take_waiters(entry, run, Cancelled)
      let state = ffi.get_ref(entry.state)
      ffi.set_ref(
        entry.state,
        EntryState(
          ..state,
          result: to_idle_state(state.result),
          write_token: ffi.next_uid(),
        ),
      )
      fn() {
        case status {
          Running(cancel) -> run_guarded(cancel)
          Starting | Cancelled | Settled -> Nil
        }
        list.each(list.reverse(waiters), fn(waiter) {
          run_guarded(waiter.cancel)
        })
      }
    }
  }
}

fn cancel_in_flight(entry: CacheEntry) -> Nil {
  let cancel = detach_in_flight(entry)
  cancel()
}

fn cancel_in_flight_notify(entry: CacheEntry) -> Nil {
  let cancel = detach_in_flight(entry)
  let idle_state = ffi.get_ref(entry.state)
  cancel()
  notify_subscribers(entry, idle_state)
}

fn invalidate_cache_entry(client: QueryClient, entry: CacheEntry) -> Nil {
  case is_live(client, entry) {
    False -> Nil
    True -> {
      let state = ffi.get_ref(entry.state)
      ffi.set_ref(
        entry.state,
        EntryState(
          ..state,
          invalidated: True,
          pending_wire: None,
          write_token: ffi.next_uid(),
        ),
      )
      let cancel = detach_in_flight(entry)
      let token = ffi.get_ref(entry.state).write_token
      cancel()
      case
        is_live(client, entry)
        && ffi.get_ref(entry.state).write_token == token
        && ffi.map_size(entry.subscribers) > 0,
        ffi.get_ref(entry.refetch)
      {
        True, Some(refetch) -> refetch()
        True, None | False, _ -> Nil
      }
    }
  }
}

fn notify_subscribers(entry: CacheEntry, state: EntryState) -> Nil {
  list.each(ffi.map_entries(entry.subscribers), fn(pair) {
    case
      ffi.get_ref(entry.state).write_token == state.write_token
      && ffi.map_has(entry.subscribers, pair.0)
    {
      True -> run_guarded(fn() { pair.1(state.result) })
      False -> Nil
    }
  })
}

fn run_guarded(callback: fn() -> Nil) -> Nil {
  let _ = ffi.try_call(callback)
  Nil
}
