import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/command.{type Command}
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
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

/// Opaque rollback handle returned by `set_data` and `update_data`.
pub opaque type OptimisticSnapshot {
  OptimisticSnapshot(rollback_fn: fn() -> Nil)
}

type ErasedCodec {
  ErasedCodec(
    encode: fn(Erased) -> Result(Erased, String),
    decode: fn(Erased) -> Result(Erased, String),
  )
}

type Waiter {
  Waiter(id: Int, callback: fn(Result(Erased, Erased)) -> Nil)
}

type InFlight {
  InFlight(run_id: Int, cancel: Ref(fn() -> Nil), waiters: Ref(List(Waiter)))
}

type CacheEntry {
  CacheEntry(
    key: String,
    query_name: Ref(String),
    redacted: Ref(Bool),
    tags: Ref(List(String)),
    result: Ref(AsyncResult(Erased, Erased)),
    invalidated: Ref(Bool),
    needs_decode: Ref(Bool),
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
    _ -> False
  }
}

pub fn is_loading(result: AsyncResult(a, e)) -> Bool {
  case result {
    Loading -> True
    _ -> False
  }
}

pub fn is_success(result: AsyncResult(a, e)) -> Bool {
  case result {
    Success(..) -> True
    _ -> False
  }
}

pub fn is_failure(result: AsyncResult(a, e)) -> Bool {
  case result {
    Failure(..) -> True
    _ -> False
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
    _ -> None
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
        other -> other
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
    [_, ..rest] -> has_failure(rest)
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
  let sub = def.key_fn(args)
  case sub {
    "" -> def.name
    _ ->
      case
        sub == def.name
        || string.starts_with(sub, def.name <> ":")
        || string.starts_with(sub, def.name <> "/")
      {
        True -> sub
        False -> def.name <> ":" <> sub
      }
  }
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
      decode: fn(raw) {
        case codec.decode(raw) {
          Ok(v) -> Ok(ffi.unsafe_coerce(v))
          Error(msg) -> Error(msg)
        }
      },
    )
  ffi.map_set(client.codecs, def.name, erased_codec)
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
    Some(entry) -> {
      sync_entry_metadata(client, entry, def, args)
      ensure_decoded(client, entry, def.name)
      coerce_result(ffi.get_ref(entry.result))
    }
  }
}

/// Read the cached `AsyncResult` by raw key string (`Initial` if absent).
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
  let key = cache_key(def, args)
  let entry = get_or_create_entry(client, key, def, args)
  ensure_decoded(client, entry, def.name)

  case ffi.get_ref(entry.in_flight) {
    Some(inflight) -> attach_waiter(entry, inflight, on_done)
    None ->
      case is_entry_fresh(client, entry, def.stale_ms) {
        True ->
          case ffi.get_ref(entry.result) {
            Success(value: raw_val, ..) -> {
              on_done(Ok(ffi.unsafe_coerce(raw_val)))
              noop
            }
            _ -> start_fetch(client, entry, def, args, Some(on_done))
          }
        False -> start_fetch(client, entry, def, args, Some(on_done))
      }
  }
}

/// Force an immediate refetch for `(def, args)`, cancelling any superseded in-flight fetch.
pub fn refetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
) -> fn() -> Nil {
  let key = cache_key(def, args)
  let entry = get_or_create_entry(client, key, def, args)
  cancel_in_flight(entry, False)
  start_fetch(client, entry, def, args, Some(on_done))
}

/// Warm the cache for `(def, args)` if stale and not already in flight.
pub fn prefetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  let key = cache_key(def, args)
  let entry = get_or_create_entry(client, key, def, args)
  ensure_decoded(client, entry, def.name)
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
  let key = cache_key(def, args)
  let entry = get_or_create_entry(client, key, def, args)
  ensure_decoded(client, entry, def.name)

  let sub_id = ffi.next_uid()
  let erased_cb = fn(raw_res) { on_change(coerce_result(raw_res)) }
  ffi.map_set(entry.subscribers, sub_id, erased_cb)

  case ffi.get_ref(entry.in_flight) {
    Some(_) -> on_change(coerce_result(ffi.get_ref(entry.result)))
    None ->
      case is_entry_fresh(client, entry, def.stale_ms) {
        True -> on_change(coerce_result(ffi.get_ref(entry.result)))
        False -> {
          let _ = start_fetch(client, entry, def, args, None)
          Nil
        }
      }
  }

  fn() {
    let _ = ffi.map_delete(entry.subscribers, sub_id)
    Nil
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
  let key = cache_key(def, args)
  let entry = get_or_create_entry(client, key, def, args)
  ensure_decoded(client, entry, def.name)

  let prev_result = ffi.get_ref(entry.result)
  let prev_invalidated = ffi.get_ref(entry.invalidated)
  let next =
    Success(
      value: ffi.unsafe_coerce(value),
      waiting: False,
      updated_at: client.now(),
    )
  ffi.set_ref(entry.result, next)
  ffi.set_ref(entry.invalidated, False)
  ffi.set_ref(entry.needs_decode, False)
  notify_subscribers(entry, next)

  let rolled_back = ffi.new_ref(False)
  OptimisticSnapshot(rollback_fn: fn() {
    case ffi.get_ref(rolled_back) {
      True -> Nil
      False -> {
        ffi.set_ref(rolled_back, True)
        ffi.set_ref(entry.result, prev_result)
        ffi.set_ref(entry.invalidated, prev_invalidated)
        notify_subscribers(entry, prev_result)
      }
    }
  })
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

/// Restore the cache entry to its state prior to the corresponding `set_data`/`update_data` call.
pub fn rollback(snapshot: OptimisticSnapshot) -> Nil {
  snapshot.rollback_fn()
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
      cancel_in_flight(entry, False)
      let _ = ffi.map_delete(client.entries, key)
      notify_subscribers(entry, Initial)
    }
  }
}

/// Cancel all in-flight fetches and clear every entry from the cache.
pub fn clear(client: QueryClient) -> Nil {
  let entries = ffi.map_values(client.entries)
  list.each(entries, fn(entry) { cancel_in_flight(entry, False) })
  ffi.map_clear(client.entries)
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
    Some(entry) -> invalidate_cache_entry(entry)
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
  let entries = ffi.map_values(client.entries)
  list.each(entries, fn(entry) {
    case ffi.get_ref(entry.query_name) == def.name {
      True -> invalidate_cache_entry(entry)
      False -> Nil
    }
  })
}

/// Invalidate every cached entry whose cache key starts with `prefix`.
pub fn invalidate_prefix(client: QueryClient, prefix: String) -> Nil {
  let entries = ffi.map_values(client.entries)
  list.each(entries, fn(entry) {
    case string.starts_with(entry.key, prefix) {
      True -> invalidate_cache_entry(entry)
      False -> Nil
    }
  })
}

/// Invalidate every cached entry tagged with `tag`.
pub fn invalidate_tag(client: QueryClient, tag: String) -> Nil {
  let entries = ffi.map_values(client.entries)
  list.each(entries, fn(entry) {
    case list.contains(ffi.get_ref(entry.tags), any: tag) {
      True -> invalidate_cache_entry(entry)
      False -> Nil
    }
  })
}

/// Invalidate a batch of keys, prefixes, or tags (used by `MountOptions.on_invalidate`).
///
/// Matches exact keys, entries whose `query_name` equals a token, key prefixes ending in `*`
/// (e.g. `"users:*"`), or entries containing a matching tag (or `"tag:<name>"`).
pub fn invalidate_keys(client: QueryClient, keys: List(String)) -> Nil {
  let entries = ffi.map_values(client.entries)
  list.each(keys, fn(token) {
    case string.starts_with(token, "tag:") {
      True -> {
        let tag = string.drop_start(from: token, up_to: 4)
        invalidate_tag(client, tag)
      }
      False ->
        case string.ends_with(token, "*") {
          True -> {
            let prefix = string.drop_end(from: token, up_to: 1)
            invalidate_prefix(client, prefix)
          }
          False ->
            list.each(entries, fn(entry) {
              let matches =
                entry.key == token
                || ffi.get_ref(entry.query_name) == token
                || list.contains(ffi.get_ref(entry.tags), any: token)
              case matches {
                True -> invalidate_cache_entry(entry)
                False -> Nil
              }
            })
        }
    }
  })
}

// --- SSR Dehydration & Hydration ---

/// Serialize all non-redacted `Success` cache entries into a JSON snapshot string.
///
/// Entries belonging to queries with `redacted: True`, as well as `Initial`, `Loading`,
/// and `Failure` entries, are strictly omitted.
pub fn dehydrate(client: QueryClient) -> String {
  let rows: Vec(Erased) = ffi.vec_new()
  let entries = ffi.map_entries(client.entries)
  list.each(entries, fn(pair) {
    let #(key, entry) = pair
    case ffi.get_ref(entry.redacted) {
      True -> Nil
      False ->
        case ffi.get_ref(entry.result) {
          Success(value: raw_val, updated_at: ts, ..) -> {
            let encoded = encode_for_dehydrate(client, entry, raw_val)
            case encoded {
              Error(_) -> Nil
              Ok(json_val) -> {
                let row: Vec(Erased) = ffi.vec_new()
                ffi.vec_push(row, ffi.unsafe_coerce(key))
                ffi.vec_push(row, json_val)
                ffi.vec_push(row, ffi.unsafe_coerce(ts))
                ffi.vec_push(rows, ffi.unsafe_coerce(row))
              }
            }
          }
          _ -> Nil
        }
    }
  })
  case ffi.json_stringify(ffi.unsafe_coerce(rows)) {
    Ok(raw) -> raw
    Error(_) -> "[]"
  }
}

/// Dehydrate the cache and escape `<`, U+2028, and U+2029 for safe inline `<script>` embedding.
pub fn dehydrate_for_script(client: QueryClient) -> String {
  ffi.escape_json_for_script(dehydrate(client))
}

/// Restore a dehydrated JSON snapshot into `client`, updating existing or creating new cache
/// entries and notifying any already-attached subscribers.
pub fn hydrate(client: QueryClient, raw_json: String) -> Result(Nil, String) {
  let trimmed = string.trim(raw_json)
  case string.starts_with(trimmed, "[") {
    False -> Error("Expected JSON array snapshot")
    True ->
      case ffi.json_parse(trimmed) {
        Error(err) -> Error(err)
        Ok(parsed) ->
          case ffi.try_call(fn() { hydrate_rows(client, parsed, 0) }) {
            Ok(Ok(Nil)) -> Ok(Nil)
            Ok(Error(err)) -> Error(err)
            Error(err) -> Error(err)
          }
      }
  }
}

fn hydrate_rows(
  client: QueryClient,
  outer_raw: Erased,
  index: Int,
) -> Result(Nil, String) {
  let outer: Vec(Erased) = ffi.unsafe_coerce(outer_raw)
  case ffi.vec_get_opt(outer, index) {
    None -> Ok(Nil)
    Some(row_raw) -> {
      let row: Vec(Erased) = ffi.unsafe_coerce(row_raw)
      case
        ffi.vec_get_opt(row, 0),
        ffi.vec_get_opt(row, 1),
        ffi.vec_get_opt(row, 2)
      {
        Some(key_raw), Some(val_raw), Some(ts_raw) -> {
          let key: String = ffi.unsafe_coerce(key_raw)
          let ts: Int = ffi.unsafe_coerce(ts_raw)
          apply_hydrated_entry(client, key, val_raw, ts)
          hydrate_rows(client, outer_raw, index + 1)
        }
        _, _, _ -> Error("Malformed hydrated query entry")
      }
    }
  }
}

fn apply_hydrated_entry(
  client: QueryClient,
  key: String,
  raw_val: Erased,
  updated_at: Int,
) -> Nil {
  let entry = case ffi.map_get(client.entries, key) {
    Some(existing) -> existing
    None -> {
      let fresh =
        CacheEntry(
          key: key,
          query_name: ffi.new_ref(""),
          redacted: ffi.new_ref(False),
          tags: ffi.new_ref([]),
          result: ffi.new_ref(Initial),
          invalidated: ffi.new_ref(False),
          needs_decode: ffi.new_ref(True),
          in_flight: ffi.new_ref(None),
          subscribers: ffi.map_new(),
          refetch: ffi.new_ref(None),
        )
      ffi.map_set(client.entries, key, fresh)
      fresh
    }
  }
  let qname = ffi.get_ref(entry.query_name)
  let decode_outcome = case qname != "" {
    True ->
      case ffi.map_get(client.codecs, qname) {
        Some(codec) ->
          case codec.decode(raw_val) {
            Ok(v) -> Ok(#(v, False))
            Error(_) -> Error(Nil)
          }
        None -> Ok(#(raw_val, False))
      }
    False -> Ok(#(raw_val, True))
  }
  case decode_outcome {
    Error(Nil) -> Nil
    Ok(#(decoded_val, still_needs_decode)) -> {
      let next =
        Success(value: decoded_val, waiting: False, updated_at: updated_at)
      ffi.set_ref(entry.result, next)
      ffi.set_ref(entry.invalidated, False)
      ffi.set_ref(entry.needs_decode, still_needs_decode)
      notify_subscribers(entry, next)
    }
  }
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
    fetch(client, def, args, fn(res) { resolve(Some(to_msg(res))) })
  })
}

/// Build an `Unmatched(a, e)` command requiring callers to handle both `Ok(a)` and `Error(e)` via `command.match`.
pub fn fallible_fetch_command(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> command.Unmatched(a, e) {
  command.fallible_task("query:" <> cache_key(def, args), fn(resolve, _fail) {
    fetch(client, def, args, resolve)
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
  key: String,
  def: QueryDef(args, a, e),
  args: args,
) -> CacheEntry {
  case ffi.map_get(client.entries, key) {
    Some(existing) -> {
      sync_entry_metadata(client, existing, def, args)
      existing
    }
    None -> {
      let entry =
        CacheEntry(
          key: key,
          query_name: ffi.new_ref(def.name),
          redacted: ffi.new_ref(def.redacted),
          tags: ffi.new_ref(def.tags),
          result: ffi.new_ref(Initial),
          invalidated: ffi.new_ref(False),
          needs_decode: ffi.new_ref(False),
          in_flight: ffi.new_ref(None),
          subscribers: ffi.map_new(),
          refetch: ffi.new_ref(None),
        )
      ffi.set_ref(
        entry.refetch,
        Some(fn() {
          let _ = start_fetch(client, entry, def, args, None)
          Nil
        }),
      )
      ffi.map_set(client.entries, key, entry)
      entry
    }
  }
}

fn sync_entry_metadata(
  client: QueryClient,
  entry: CacheEntry,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  ffi.set_ref(entry.query_name, def.name)
  ffi.set_ref(entry.redacted, def.redacted)
  ffi.set_ref(entry.tags, def.tags)
  ffi.set_ref(
    entry.refetch,
    Some(fn() {
      let _ = start_fetch(client, entry, def, args, None)
      Nil
    }),
  )
}

fn ensure_decoded(
  client: QueryClient,
  entry: CacheEntry,
  query_name: String,
) -> Nil {
  case ffi.get_ref(entry.needs_decode) {
    False -> Nil
    True -> {
      ffi.set_ref(entry.needs_decode, False)
      case ffi.map_get(client.codecs, query_name) {
        None -> Nil
        Some(codec) ->
          case ffi.get_ref(entry.result) {
            Success(value: raw, waiting: w, updated_at: ts) ->
              case codec.decode(raw) {
                Ok(decoded) ->
                  ffi.set_ref(
                    entry.result,
                    Success(value: decoded, waiting: w, updated_at: ts),
                  )
                Error(_) -> ffi.set_ref(entry.result, Initial)
              }
            _ -> Nil
          }
      }
    }
  }
}

fn encode_for_dehydrate(
  client: QueryClient,
  entry: CacheEntry,
  raw_val: Erased,
) -> Result(Erased, String) {
  let qname = ffi.get_ref(entry.query_name)
  case ffi.map_get(client.codecs, qname) {
    None -> Ok(raw_val)
    Some(codec) -> codec.encode(raw_val)
  }
}

fn is_entry_fresh(
  client: QueryClient,
  entry: CacheEntry,
  stale_ms: Int,
) -> Bool {
  case ffi.get_ref(entry.invalidated) {
    True -> False
    False ->
      case ffi.get_ref(entry.result) {
        Success(updated_at: ts, ..) ->
          stale_ms > 0 && { client.now() - ts } < stale_ms
        _ -> False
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
  initial_waiter: Option(fn(Result(a, e)) -> Nil),
) -> fn() -> Nil {
  let run_id = ffi.next_uid()
  let waiter_id = ffi.next_uid()
  let initial_list = case initial_waiter {
    None -> []
    Some(cb) -> [
      Waiter(id: waiter_id, callback: fn(res) { cb(ffi.unsafe_coerce(res)) }),
    ]
  }
  let cancel_ref = ffi.new_ref(noop)
  let waiters_ref = ffi.new_ref(initial_list)
  let inflight =
    InFlight(run_id: run_id, cancel: cancel_ref, waiters: waiters_ref)
  ffi.set_ref(entry.in_flight, Some(inflight))

  let waiting_state =
    to_waiting_state(ffi.get_ref(entry.result), def.drop_previous)
  ffi.set_ref(entry.result, waiting_state)
  notify_subscribers(entry, waiting_state)

  let raw_cancel =
    def.fetch(args, fn(outcome) {
      let is_active = case ffi.get_ref(entry.in_flight) {
        Some(active) -> active.run_id == run_id
        None -> False
      }
      case is_active {
        False -> Nil
        True -> {
          ffi.set_ref(entry.in_flight, None)
          let settled = case outcome {
            Ok(val) -> {
              ffi.set_ref(entry.invalidated, False)
              ffi.set_ref(entry.needs_decode, False)
              Success(
                value: ffi.unsafe_coerce(val),
                waiting: False,
                updated_at: client.now(),
              )
            }
            Error(err) -> {
              let prev = case def.drop_previous {
                True -> None
                False -> value(ffi.get_ref(entry.result))
              }
              Failure(
                error: ffi.unsafe_coerce(err),
                waiting: False,
                previous: prev,
              )
            }
          }
          ffi.set_ref(entry.result, settled)
          notify_subscribers(entry, settled)

          let pending = ffi.get_ref(waiters_ref)
          ffi.set_ref(waiters_ref, [])
          let erased_outcome: Result(Erased, Erased) =
            ffi.unsafe_coerce(outcome)
          list.each(list.reverse(pending), fn(w) { w.callback(erased_outcome) })
        }
      }
    })
  ffi.set_ref(cancel_ref, raw_cancel)

  case initial_waiter {
    None -> fn() { maybe_cancel_if_unused(entry, inflight) }
    Some(_) -> fn() { detach_waiter(entry, inflight, waiter_id) }
  }
}

fn attach_waiter(
  entry: CacheEntry,
  inflight: InFlight,
  on_done: fn(Result(a, e)) -> Nil,
) -> fn() -> Nil {
  let waiter_id = ffi.next_uid()
  let waiter =
    Waiter(id: waiter_id, callback: fn(res) { on_done(ffi.unsafe_coerce(res)) })
  ffi.set_ref(inflight.waiters, [waiter, ..ffi.get_ref(inflight.waiters)])
  fn() { detach_waiter(entry, inflight, waiter_id) }
}

fn detach_waiter(entry: CacheEntry, inflight: InFlight, waiter_id: Int) -> Nil {
  let remaining =
    list.filter(ffi.get_ref(inflight.waiters), fn(w) { w.id != waiter_id })
  ffi.set_ref(inflight.waiters, remaining)
  maybe_cancel_if_unused(entry, inflight)
}

fn maybe_cancel_if_unused(entry: CacheEntry, inflight: InFlight) -> Nil {
  let is_same = case ffi.get_ref(entry.in_flight) {
    Some(active) -> active.run_id == inflight.run_id
    None -> False
  }
  case
    is_same
    && ffi.get_ref(inflight.waiters) == []
    && ffi.map_size(entry.subscribers) == 0
  {
    True -> cancel_in_flight(entry, True)
    False -> Nil
  }
}

fn cancel_in_flight(entry: CacheEntry, notify: Bool) -> Nil {
  case ffi.get_ref(entry.in_flight) {
    None -> Nil
    Some(active) -> {
      ffi.set_ref(entry.in_flight, None)
      ffi.set_ref(active.waiters, [])
      let cancel_fn = ffi.get_ref(active.cancel)
      cancel_fn()
      let idle = to_idle_state(ffi.get_ref(entry.result))
      ffi.set_ref(entry.result, idle)
      case notify {
        True -> notify_subscribers(entry, idle)
        False -> Nil
      }
    }
  }
}

fn invalidate_cache_entry(entry: CacheEntry) -> Nil {
  ffi.set_ref(entry.invalidated, True)
  cancel_in_flight(entry, False)
  case ffi.map_size(entry.subscribers) > 0, ffi.get_ref(entry.refetch) {
    True, Some(refetch_fn) -> refetch_fn()
    _, _ -> Nil
  }
}

fn notify_subscribers(
  entry: CacheEntry,
  next: AsyncResult(Erased, Erased),
) -> Nil {
  let cbs = ffi.map_values(entry.subscribers)
  list.each(cbs, fn(cb) { cb(next) })
}
