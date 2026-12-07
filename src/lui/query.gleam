@target(erlang)
import gleam/bit_array
@target(erlang)
import gleam/dict.{type Dict}
import gleam/dynamic.{type Dynamic}
@target(erlang)
import gleam/dynamic/decode
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
@target(erlang)
import gleam/set.{type Set}
@target(javascript)
import gleam/string
import lui/codec.{type Codec, type CodecDiagnostic, type CodecPhase}
import lui/command.{type Command}
import lui/component
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type MutSet, type Ref}
@target(erlang)
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/internal/query_settlement
@target(javascript)
import lui/renderer.{type MountOptions}
import lui/step.{type ReadKey}
import lui/subscription.{type Subscription}
import lui/view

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

/// Declarative definition for a keyed cached query with an opaque runtime identity
/// preserved by modifiers (`with_stale_ms`, `with_drop_previous`, `with_redacted`, `with_tags`).
pub opaque type QueryDef(args, a, e) {
  QueryDef(
    id: Int,
    sub_key: subscription.SubKey(AsyncResult(a, e)),
    name: String,
    key_fn: fn(args) -> String,
    fetch: fn(args, fn(Result(a, e)) -> Nil) -> fn() -> Nil,
    stale_ms: Int,
    drop_previous: Bool,
    redacted: Bool,
    tags: List(String),
  )
}

pub opaque type ClientOptions {
  ClientOptions(
    now: fn() -> Int,
    on_diagnostic: Option(fn(CodecDiagnostic) -> Nil),
  )
}

/// A cache selection that can be read without starting a fetch.
pub opaque type QueryBinding(props, model, a, e) {
  QueryBinding(
    select_client: fn(model, props) -> QueryClient,
    select_entry_key: fn(model, props) -> String,
  )
}

@target(javascript)
/// Opaque rollback handle returned by `set_data` and `update_data`.
pub opaque type OptimisticSnapshot {
  OptimisticSnapshot(
    client: QueryClient,
    entry: CacheEntry,
    write_token: Int,
    previous: EntryState,
    previous_wire: Option(StagedWire),
  )
}

type ErasedCodec {
  ErasedCodec(
    encode: fn(Erased) -> Result(Json, String),
    decode: fn(Dynamic) -> Result(Erased, String),
  )
}

type OwnedCodec {
  OwnedCodec(def_id: Int, codec: ErasedCodec)
}

type NameOwner {
  SingleOwner(def_id: Int)
  AmbiguousOwner
}

@target(javascript)
type FetchTerminal =
  Result(Erased, Erased)

@target(javascript)
type FetchWaiter =
  #(fn(FetchTerminal) -> Nil, fn() -> Nil)

@target(javascript)
type StagedWire {
  StagedWire(
    key: String,
    name: String,
    subkey: String,
    value: Dynamic,
    updated_at: Int,
    ordinal: Int,
    token: Int,
  )
}

@target(javascript)
type EntryState {
  EntryState(
    result: AsyncResult(Erased, Erased),
    invalidated: Bool,
    write_token: Int,
  )
}

@target(javascript)
type CacheEntry {
  CacheEntry(
    id: Int,
    entry_key: String,
    def_id: Int,
    key: String,
    name: String,
    subkey: String,
    tags: Ref(List(String)),
    state: Ref(EntryState),
    settlement: query_settlement.Slot(FetchTerminal),
    subscribers: MutMap(Int, fn(AsyncResult(Erased, Erased)) -> Nil),
    refetch: Ref(Option(fn() -> Nil)),
  )
}

@target(javascript)
/// Keyed query cache with in-flight deduplication, stale-while-revalidate,
/// key/prefix/tag invalidation, optimistic updates with rollback, and SSR dehydration.
pub opaque type QueryClient {
  QueryClient(
    id: Int,
    entries: MutMap(String, CacheEntry),
    pending_wire: MutMap(String, StagedWire),
    name_owners: MutMap(String, NameOwner),
    codecs: MutMap(String, OwnedCodec),
    redacted_names: MutSet(String),
    options: ClientOptions,
    next_revision: Ref(Int),
    floor_revision: Ref(Int),
    key_revisions: MutMap(String, Int),
    key_observers: MutMap(String, MutMap(Int, fn() -> Nil)),
  )
}

@target(erlang)
type SnapshotEntry {
  SnapshotEntry(
    def_id: Int,
    name: String,
    subkey: String,
    value: Erased,
    updated_at: Int,
  )
}

@target(erlang)
type WireRow {
  WireRow(
    key: String,
    name: String,
    subkey: String,
    value: Dynamic,
    updated_at: Int,
  )
}

@target(erlang)
type PendingWire {
  PendingWire(row: WireRow, ordinal: Int, order: Int)
}

@target(erlang)
/// Immutable request-local query snapshot.
pub opaque type QueryClient {
  QueryClient(
    id: Int,
    entries: Dict(String, SnapshotEntry),
    entry_keys: Set(String),
    newest_first: List(String),
    pending_wire: Dict(String, PendingWire),
    next_wire_order: Int,
    name_owners: Dict(String, NameOwner),
    codecs: Dict(String, OwnedCodec),
    redacted_names: Set(String),
    options: ClientOptions,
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
    Success(waiting:, ..) | Failure(waiting:, ..) -> waiting
  }
}

/// Extract the latest available value (`Success.value` or `Failure.previous`).
pub fn value(result: AsyncResult(a, e)) -> Option(a) {
  case result {
    Success(value:, ..) -> Some(value)
    Failure(previous:, ..) -> previous
    Initial | Loading -> None
  }
}

/// Extract the error if the result is `Failure`.
pub fn error(result: AsyncResult(a, e)) -> Option(e) {
  case result {
    Failure(error:, ..) -> Some(error)
    Initial | Loading | Success(..) -> None
  }
}

/// Return the available value or `default`.
pub fn get_or_else(result: AsyncResult(a, e), default: a) -> a {
  option.unwrap(value(result), or: default)
}

/// Transform the success/previous value inside an `AsyncResult`.
pub fn map(
  result: AsyncResult(a, e),
  transform: fn(a) -> b,
) -> AsyncResult(b, e) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Success(value:, waiting:, updated_at:) ->
      Success(value: transform(value), waiting:, updated_at:)
    Failure(error:, waiting:, previous:) ->
      Failure(error:, waiting:, previous: option.map(previous, with: transform))
  }
}

/// Transform the error value inside an `AsyncResult`.
pub fn map_error(
  result: AsyncResult(a, e1),
  transform: fn(e1) -> e2,
) -> AsyncResult(a, e2) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Success(value:, waiting:, updated_at:) ->
      Success(value:, waiting:, updated_at:)
    Failure(error:, waiting:, previous:) ->
      Failure(error: transform(error), waiting:, previous:)
  }
}

/// Chain a function returning an `AsyncResult` over a `Success`.
pub fn flat_map(
  result: AsyncResult(a, e),
  transform: fn(a) -> AsyncResult(b, e),
) -> AsyncResult(b, e) {
  case result {
    Initial -> Initial
    Loading -> Loading
    Failure(error:, waiting:, ..) -> Failure(error:, waiting:, previous: None)
    Success(value:, waiting: previous_waiting, ..) ->
      case transform(value) {
        Success(value:, waiting:, updated_at:) ->
          Success(value:, waiting: previous_waiting || waiting, updated_at:)
        Failure(error:, waiting:, previous:) ->
          Failure(error:, waiting: previous_waiting || waiting, previous:)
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
  reversed_values: List(a),
  any_waiting: Bool,
  latest_timestamp: Int,
  saw_loading: Bool,
) -> AsyncResult(List(a), e) {
  case remaining {
    [] ->
      case saw_loading {
        True -> Loading
        False ->
          Success(
            value: list.reverse(reversed_values),
            waiting: any_waiting,
            updated_at: latest_timestamp,
          )
      }
    [Failure(error:, waiting:, ..), ..] ->
      Failure(error:, waiting: waiting || any_waiting, previous: None)
    [Initial, ..rest] ->
      case has_failure(rest) {
        Some(failure) -> failure
        None ->
          case saw_loading || has_loading(rest) {
            True -> Loading
            False -> Initial
          }
      }
    [Loading, ..rest] ->
      case has_failure(rest) {
        Some(failure) -> failure
        None -> Loading
      }
    [Success(value:, waiting:, updated_at:), ..rest] ->
      combine_results(
        rest,
        [value, ..reversed_values],
        any_waiting || waiting,
        int.max(updated_at, latest_timestamp),
        saw_loading,
      )
  }
}

fn has_failure(
  items: List(AsyncResult(a, e)),
) -> Option(AsyncResult(List(a), e)) {
  case items {
    [] -> None
    [Failure(error:, waiting:, ..), ..] ->
      Some(Failure(error:, waiting:, previous: None))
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
  let id = ffi.next_uid()
  QueryDef(
    id: id,
    sub_key: subscription.sub_key("query:" <> name),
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

fn def_entry_key(def_id: Int, wire_key: String) -> String {
  "#" <> int.to_string(def_id) <> ":" <> wire_key
}

@target(javascript)
fn escape_key_segment(segment: String) -> String {
  segment
  |> string.replace(each: "%", with: "%25")
  |> string.replace(each: ":", with: "%3A")
  |> string.replace(each: "*", with: "%2A")
}

@target(erlang)
fn escape_key_segment(segment: String) -> String {
  let bytes = bit_array.from_string(segment)
  case has_key_escape_byte(bytes) {
    False -> segment
    True ->
      case
        escape_key_bytes(bytes, [])
        |> list.reverse
        |> bit_array.concat
        |> bit_array.to_string
      {
        Ok(escaped) -> escaped
        Error(_) -> segment
      }
  }
}

@target(erlang)
fn has_key_escape_byte(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b == 37 || b == 58 || b == 42 -> True
    <<_b:8, rest:bits>> -> has_key_escape_byte(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_key_bytes(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<37:8, rest:bits>> -> escape_key_bytes(rest, [<<"%25":utf8>>, ..acc])
    <<58:8, rest:bits>> -> escape_key_bytes(rest, [<<"%3A":utf8>>, ..acc])
    <<42:8, rest:bits>> -> escape_key_bytes(rest, [<<"%2A":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_key_bytes(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

// --- QueryClient Lifecycle ---

pub fn default_client_options() -> ClientOptions {
  ClientOptions(now: ffi.now_ms, on_diagnostic: None)
}

pub fn with_clock(options: ClientOptions, now: fn() -> Int) -> ClientOptions {
  ClientOptions(..options, now: now)
}

pub fn with_codec_diagnostic(
  options: ClientOptions,
  on_diagnostic: fn(CodecDiagnostic) -> Nil,
) -> ClientOptions {
  ClientOptions(..options, on_diagnostic: Some(on_diagnostic))
}

pub fn new_client() -> QueryClient {
  new_client_with_options(default_client_options())
}

@target(javascript)
pub fn new_client_with_options(options: ClientOptions) -> QueryClient {
  QueryClient(
    id: ffi.next_uid(),
    entries: ffi.map_new(),
    pending_wire: ffi.map_new(),
    name_owners: ffi.map_new(),
    codecs: ffi.map_new(),
    redacted_names: ffi.set_new(),
    options: options,
    next_revision: ffi.new_ref(0),
    floor_revision: ffi.new_ref(0),
    key_revisions: ffi.map_new(),
    key_observers: ffi.map_new(),
  )
}

@target(javascript)
/// Read-only singleton key for injecting a client through component trees.
pub fn client_key() -> ReadKey(QueryClient) {
  ffi.query_client_key_once(fn() { step.read_key("lui/query:client") })
}

@target(javascript)
/// Register the JSON codec for `def`, also decoding matching pending hydrated rows
/// when `def` is the unambiguous owner of `def.name` on `client`.
pub fn register_codec(
  client: QueryClient,
  def: QueryDef(args, a, e),
  value_codec: Codec(a),
) -> Nil {
  remember_redaction(client, def)
  record_name_owner(client, def.name, def.id)
  case
    ffi.set_has(client.redacted_names, def.name)
    || is_ambiguous_name(client, def.name)
  {
    True -> Nil
    False -> {
      let erased_codec =
        ErasedCodec(
          encode: fn(raw) { codec.to_json(value_codec, ffi.unsafe_coerce(raw)) },
          decode: fn(raw) {
            result.map(codec.from_dynamic(value_codec, raw), ffi.unsafe_coerce)
          },
        )
      ffi.map_set(client.codecs, def.name, OwnedCodec(def.id, erased_codec))
      let matching =
        list.filter(ffi.map_values(client.pending_wire), fn(wire) {
          wire.name == def.name
        })
      list.each(matching, fn(wire) { decode_staged_wire(client, wire, False) })
    }
  }
}

/// Read the current cached `AsyncResult` without triggering a network fetch.
pub fn peek(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> AsyncResult(a, e) {
  peek_entry_key(client, def_entry_key(def.id, cache_key(def, args)))
}

@target(javascript)
fn peek_entry_key(client: QueryClient, entry_key: String) -> AsyncResult(a, e) {
  case ffi.map_get(client.entries, entry_key) {
    None -> Initial
    Some(entry) -> coerce_result(ffi.get_ref(entry.state).result)
  }
}

// --- Declarative Bindings ---

pub fn binding(
  client: QueryClient,
  def: QueryDef(args, a, e),
  select_args: fn(model, props) -> args,
) -> QueryBinding(props, model, a, e) {
  binding_from(fn(_, _) { client }, def, select_args)
}

pub fn binding_from(
  select_client: fn(model, props) -> QueryClient,
  def: QueryDef(args, a, e),
  select_args: fn(model, props) -> args,
) -> QueryBinding(props, model, a, e) {
  QueryBinding(select_client, fn(model, props) {
    def_entry_key(def.id, cache_key(def, select_args(model, props)))
  })
}

pub fn read(
  binding: QueryBinding(props, model, a, e),
  model: model,
  props: props,
) -> AsyncResult(a, e) {
  let client = binding.select_client(model, props)
  peek_entry_key(client, binding.select_entry_key(model, props))
}

@target(javascript)
pub fn observe(
  logic: component.Logic(props, model, msg, event),
  binding: QueryBinding(props, model, a, e),
) -> component.Logic(props, model, msg, event) {
  component.with_observer(logic, fn(model, props) {
    let client = binding.select_client(model, props)
    let entry_key = binding.select_entry_key(model, props)
    component.Observer(
      key: live_key(client, entry_key),
      revision: current_key_revision(client, entry_key),
      current_revision: fn() { current_key_revision(client, entry_key) },
      subscribe: fn(notify) {
        subscribe_key_observer(client, entry_key, notify)
      },
    )
  })
}

@target(javascript)
pub fn with_view(
  logic: component.Logic(props, model, msg, event),
  binding: QueryBinding(props, model, a, e),
  view: fn(view.ViewContext(msg), model, props, AsyncResult(a, e)) ->
    view.Node(msg),
) -> component.Component(props, model, msg, event) {
  logic
  |> observe(binding)
  |> component.with_view(fn(context, model, props) {
    view(context, model, props, read(binding, model, props))
  })
}

fn live_key(client: QueryClient, entry_key: String) -> String {
  "query:" <> int.to_string(client.id) <> ":" <> entry_key
}

@target(javascript)
/// Check whether the cache contains this exact canonical key (either live or pending hydration).
pub fn has_key(client: QueryClient, key: String) -> Bool {
  ffi.map_has(client.pending_wire, key)
  || list.any(ffi.map_values(client.entries), fn(entry) { entry.key == key })
}

@target(javascript)
/// Return the number of entries currently stored in the cache.
pub fn size(client: QueryClient) -> Int {
  let live_entries = ffi.map_values(client.entries)
  let pending_only =
    list.fold(ffi.map_values(client.pending_wire), 0, fn(count, wire) {
      case list.any(live_entries, fn(entry) { entry.key == wire.key }) {
        True -> count
        False -> count + 1
      }
    })
  ffi.map_size(client.entries) + pending_only
}

@target(javascript)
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

@target(javascript)
/// Force an immediate refetch for `(def, args)`, cancelling any superseded in-flight fetch.
pub fn refetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
) -> fn() -> Nil {
  let entry = get_or_create_entry(client, def, args)
  cancel_in_flight(client, entry, False)
  start_or_join(client, entry, def, args, Some(fetch_waiter(on_done, noop)))
}

@target(javascript)
/// Warm the cache for `(def, args)` if stale and not already in flight.
pub fn prefetch(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  let entry = get_or_create_entry(client, def, args)
  case query_settlement.current(entry.settlement) {
    Some(_) -> Nil
    None ->
      case is_entry_fresh(client, entry, def.stale_ms) {
        True -> Nil
        False -> {
          let _ = start_or_join(client, entry, def, args, None)
          Nil
        }
      }
  }
}

@target(javascript)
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

  let subscriber_id = ffi.next_uid()
  let subscriber = fn(raw_result) { on_change(coerce_result(raw_result)) }
  ffi.map_set(entry.subscribers, subscriber_id, subscriber)

  case query_settlement.current(entry.settlement) {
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
          let _ = start_or_join(client, entry, def, args, None)
          Nil
        }
      }
  }

  fn() {
    case ffi.map_delete(entry.subscribers, subscriber_id) {
      True -> maybe_cancel_if_unused(client, entry)
      False -> Nil
    }
  }
}

// --- Optimistic Updates & Rollback ---

@target(javascript)
/// Optimistically write `value` into the cache for `(def, args)`, notifying subscribers,
/// and return an `OptimisticSnapshot` that can undo the write via `rollback`.
pub fn set_data(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  value: a,
) -> OptimisticSnapshot {
  remember_redaction(client, def)
  let updated_at = client.options.now()
  let entry = get_or_create_entry(client, def, args)
  let previous_wire = ffi.map_get(client.pending_wire, entry.key)
  let _ = ffi.map_delete(client.pending_wire, entry.key)
  let previous = ffi.get_ref(entry.state)
  let write_token = ffi.next_uid()
  let next =
    EntryState(
      Success(ffi.unsafe_coerce(value), False, updated_at),
      False,
      write_token,
    )
  publish_entry(client, entry, next)
  OptimisticSnapshot(client, entry, write_token, previous, previous_wire)
}

@target(javascript)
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

@target(javascript)
/// Restore the preceding state if this optimistic write still owns the live entry.
pub fn rollback(snapshot: OptimisticSnapshot) -> Nil {
  let entry = snapshot.entry
  case
    is_live(snapshot.client, entry)
    && ffi.get_ref(entry.state).write_token == snapshot.write_token
  {
    False -> Nil
    True -> {
      let client = snapshot.client
      publish_entry(client, entry, snapshot.previous)
      case
        ffi.get_ref(entry.state).write_token == snapshot.previous.write_token
        && !ffi.set_has(client.redacted_names, entry.name)
        && !is_ambiguous_name(client, entry.name),
        snapshot.previous_wire
      {
        True, Some(wire) -> {
          ffi.map_set(client.pending_wire, wire.key, wire)
          decode_staged_wire(client, wire, False)
        }
        _, _ -> Nil
      }
    }
  }
}

@target(javascript)
/// Remove a single cached entry and cancel any in-flight request for it.
pub fn remove_data(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  remember_redaction(client, def)
  let wire_key = cache_key(def, args)
  let _ = ffi.map_delete(client.pending_wire, wire_key)
  let entry_key = def_entry_key(def.id, wire_key)
  case ffi.map_get(client.entries, entry_key) {
    None -> Nil
    Some(entry) -> {
      let _ = ffi.map_delete(client.entries, entry_key)
      let cancel = query_settlement.detach(entry.settlement)
      let next = EntryState(Initial, False, ffi.next_uid())
      publish_entry(client, entry, next)
      ffi.map_clear(entry.subscribers)
      reclaim_key_revision_if_unused(client, entry.entry_key)
      cancel()
    }
  }
}

@target(javascript)
/// Cancel all in-flight fetches and clear every entry from the cache.
pub fn clear(client: QueryClient) -> Nil {
  let entries = ffi.map_values(client.entries)
  ffi.map_clear(client.entries)
  ffi.map_clear(client.pending_wire)
  let removals =
    list.map(entries, fn(entry) {
      ffi.map_clear(entry.subscribers)
      let cancel = query_settlement.detach(entry.settlement)
      #(entry.entry_key, bump_key_revision(client, entry.entry_key), cancel)
    })
  list.each(removals, fn(removal) {
    notify_key_observers(client, removal.0, removal.1)
    reclaim_key_revision_if_unused(client, removal.0)
    removal.2()
  })
}

@target(javascript)
/// Alias of `clear` for tearing down a `QueryClient`.
pub fn dispose(client: QueryClient) -> Nil {
  clear(client)
}

// --- Invalidation (Key, Entry, Query, Prefix, Tag) ---

@target(javascript)
/// Invalidate all entries matching this exact canonical cache key string.
pub fn invalidate_key(client: QueryClient, key: String) -> Nil {
  let _ = ffi.map_delete(client.pending_wire, key)
  invalidate_matching(client, fn(entry) { entry.key == key })
}

@target(javascript)
/// Invalidate a specific `(def, args)` entry.
pub fn invalidate_entry(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Nil {
  let wire_key = cache_key(def, args)
  let _ = ffi.map_delete(client.pending_wire, wire_key)
  case ffi.map_get(client.entries, def_entry_key(def.id, wire_key)) {
    None -> Nil
    Some(entry) -> invalidate_cache_entry(client, entry)
  }
}

@target(javascript)
/// Invalidate all cached entries belonging to `def`.
pub fn invalidate_query(client: QueryClient, def: QueryDef(args, a, e)) -> Nil {
  delete_pending_wire_matching(client, fn(wire) { wire.name == def.name })
  invalidate_matching(client, fn(entry) { entry.def_id == def.id })
}

@target(javascript)
/// Invalidate every cached entry whose canonical cache key starts with `prefix`.
pub fn invalidate_prefix(client: QueryClient, prefix: String) -> Nil {
  delete_pending_wire_matching(client, fn(wire) {
    string.starts_with(wire.key, prefix)
  })
  invalidate_matching(client, fn(entry) {
    string.starts_with(entry.key, prefix)
  })
}

@target(javascript)
/// Invalidate every cached entry tagged with `tag`.
pub fn invalidate_tag(client: QueryClient, tag: String) -> Nil {
  invalidate_matching(client, fn(entry) {
    list.contains(ffi.get_ref(entry.tags), tag)
  })
}

@target(javascript)
/// Invalidate a batch of keys, prefixes, or tags (used by `MountOptions.on_invalidate`).
///
/// Matches exact canonical keys, query names, canonical key prefixes ending in `*`
/// (e.g. `"q:users:*"`), and tags (`"tag:<name>"` or a bare tag).
pub fn invalidate_keys(client: QueryClient, keys: List(String)) -> Nil {
  delete_pending_wire_matching(client, fn(wire) {
    list.any(keys, fn(token) { matches_wire_invalidation(wire, token) })
  })
  invalidate_matching(client, fn(entry) {
    list.any(keys, fn(token) { matches_invalidation(entry, token) })
  })
}

@target(javascript)
fn matches_wire_invalidation(wire: StagedWire, token: String) -> Bool {
  case token {
    "tag:" <> _ -> False
    _ ->
      wire.key == token
      || wire.name == token
      || {
        string.ends_with(token, "*")
        && string.starts_with(wire.key, string.drop_end(token, 1))
      }
  }
}

@target(javascript)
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

@target(javascript)
fn invalidate_matching(
  client: QueryClient,
  matches: fn(CacheEntry) -> Bool,
) -> Nil {
  // Each live identity occurs once in the map. Select all matches before any callback runs.
  let matched = list.filter(ffi.map_values(client.entries), matches)
  list.each(matched, fn(entry) { invalidate_cache_entry(client, entry) })
}

// --- SSR Dehydration & Hydration ---

@target(javascript)
/// Serialize non-redacted `Success` entries with unambiguously registered codecs into a v2 snapshot.
pub fn dehydrate(client: QueryClient) -> String {
  let staged_rows =
    list.index_fold(
      ffi.map_values(client.entries),
      [],
      fn(rows, entry, ordinal) {
        case
          ffi.set_has(client.redacted_names, entry.name),
          ffi.get_ref(entry.state).result
        {
          False, Success(value: value, updated_at: updated_at, ..) -> {
            let encoded = case is_ambiguous_name(client, entry.name) {
              True -> Error("ambiguous codec")
              False ->
                case ffi.map_get(client.codecs, entry.name) {
                  Some(OwnedCodec(owner_id, value_codec))
                    if owner_id == entry.def_id
                  -> value_codec.encode(value)
                  Some(_) -> Error("ambiguous codec")
                  None -> Error("missing codec")
                }
            }
            case
              ffi.set_has(client.redacted_names, entry.name)
              || is_ambiguous_name(client, entry.name),
              encoded
            {
              False, Ok(wire) -> [
                #(entry.name, entry.subkey, ffi.unsafe_coerce(wire), updated_at),
                ..rows
              ]
              False, Error(message) -> {
                diagnose(client, ordinal, codec.Encode, message)
                rows
              }
              True, _ -> rows
            }
          }
          True, _ | False, Initial | False, Loading | False, Failure(..) -> rows
        }
      },
    )
  // Final filter AFTER all encoder/diagnostic callbacks complete so late redactions
  // or ambiguity detections always exclude earlier staged rows without re-encoding.
  let final_rows =
    staged_rows
    |> list.reverse
    |> list.filter(fn(row) {
      !ffi.set_has(client.redacted_names, row.0)
      && !is_ambiguous_name(client, row.0)
    })
  case ffi.encode_query_snapshot(final_rows) {
    Ok(encoded) -> encoded
    Error(_) -> "{\"v\":2,\"rows\":[]}"
  }
}

/// Dehydrate the cache and escape `<`, U+2028, and U+2029 for safe inline `<script>` embedding.
pub fn dehydrate_for_script(client: QueryClient) -> String {
  ffi.escape_json_for_script(dehydrate(client))
}

@target(javascript)
/// Restore a dehydrated JSON snapshot into `client`, updating existing or creating new cache
/// entries and notifying any already-attached subscribers.
pub fn hydrate(client: QueryClient, raw_json: String) -> Result(Nil, String) {
  use rows <- result.try(result.replace_error(
    ffi.decode_query_snapshot(raw_json),
    "invalid JSON",
  ))
  // Stage all rows before calling codecs or diagnostics, which may re-enter the cache.
  let staged =
    list.index_fold(rows, [], fn(acc, row, ordinal) {
      let #(name, subkey, wire, updated_at) = row
      case
        ffi.set_has(client.redacted_names, name)
        || is_ambiguous_name(client, name)
      {
        True -> acc
        False -> {
          let key = storage_key(name, subkey)
          let wire_row =
            StagedWire(
              key: key,
              name: name,
              subkey: subkey,
              value: ffi.unsafe_coerce(wire),
              updated_at: updated_at,
              ordinal: ordinal,
              token: ffi.next_uid(),
            )
          ffi.map_set(client.pending_wire, key, wire_row)
          [wire_row, ..acc]
        }
      }
    })
  list.each(list.reverse(staged), fn(wire_row) {
    decode_staged_wire(client, wire_row, True)
  })
  Ok(Nil)
}

// --- Command & Subscription Integration Helpers ---

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
/// Build a silent `Command` that invalidates `keys` on `client`.
pub fn invalidate_command(
  client: QueryClient,
  keys: List(String),
) -> Command(msg) {
  command.noop_task("query:invalidate", fn() { invalidate_keys(client, keys) })
}

@target(javascript)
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
  let key = live_key(client, def_entry_key(def.id, cache_key(def, args)))
  subscription.make_keyed_as(def.sub_key, key, key, fn(dispatch) {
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

@target(javascript)
/// Wire `MountOptions.on_invalidate` so `command.invalidate` / `command.with_invalidate`
/// automatically invalidate matching entries on `client`.
pub fn attach_to_mount_options(
  options: MountOptions,
  client: QueryClient,
) -> MountOptions {
  renderer.add_on_invalidate(options, fn(keys) { invalidate_keys(client, keys) })
}

// --- Internal Cache Engine ---

fn noop() -> Nil {
  Nil
}

@target(javascript)
fn coerce_result(raw: AsyncResult(Erased, Erased)) -> AsyncResult(a, e) {
  ffi.unsafe_coerce(raw)
}

@target(javascript)
fn get_or_create_entry(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> CacheEntry {
  remember_redaction(client, def)
  record_name_owner(client, def.name, def.id)
  let entry = find_or_create_entry(client, def.id, def.name, def.key_fn(args))
  ffi.set_ref(entry.tags, def.tags)
  ffi.set_ref(
    entry.refetch,
    Some(fn() {
      let _ = start_or_join(client, entry, def, args, None)
      Nil
    }),
  )
  entry
}

@target(javascript)
fn find_or_create_entry(
  client: QueryClient,
  def_id: Int,
  name: String,
  subkey: String,
) -> CacheEntry {
  let key = storage_key(name, subkey)
  let entry_key = def_entry_key(def_id, key)
  case ffi.map_get(client.entries, entry_key) {
    Some(entry) -> entry
    None -> {
      let entry =
        CacheEntry(
          id: ffi.next_uid(),
          entry_key: entry_key,
          def_id: def_id,
          key: key,
          name: name,
          subkey: subkey,
          tags: ffi.new_ref([]),
          state: ffi.new_ref(EntryState(Initial, False, ffi.next_uid())),
          settlement: query_settlement.new_slot(),
          subscribers: ffi.map_new(),
          refetch: ffi.new_ref(None),
        )
      ffi.map_set(client.entries, entry_key, entry)
      entry
    }
  }
}

@target(javascript)
fn is_live(client: QueryClient, entry: CacheEntry) -> Bool {
  case ffi.map_get(client.entries, entry.entry_key) {
    Some(current) -> current.id == entry.id
    None -> False
  }
}

@target(javascript)
fn is_ambiguous_name(client: QueryClient, name: String) -> Bool {
  case ffi.map_get(client.name_owners, name) {
    Some(AmbiguousOwner) -> True
    Some(SingleOwner(_)) | None -> False
  }
}

@target(javascript)
fn record_name_owner(client: QueryClient, name: String, def_id: Int) -> Nil {
  case ffi.map_get(client.name_owners, name) {
    None -> ffi.map_set(client.name_owners, name, SingleOwner(def_id))
    Some(SingleOwner(existing_id)) if existing_id == def_id -> Nil
    Some(SingleOwner(_)) -> {
      ffi.map_set(client.name_owners, name, AmbiguousOwner)
      let _ = ffi.map_delete(client.codecs, name)
      delete_pending_wire_matching(client, fn(wire) { wire.name == name })
    }
    Some(AmbiguousOwner) -> Nil
  }
}

@target(javascript)
fn delete_pending_wire_matching(
  client: QueryClient,
  matches: fn(StagedWire) -> Bool,
) -> Nil {
  list.each(ffi.map_values(client.pending_wire), fn(wire) {
    case matches(wire) {
      True -> {
        let _ = ffi.map_delete(client.pending_wire, wire.key)
        Nil
      }
      False -> Nil
    }
  })
}

@target(javascript)
fn remember_redaction(client: QueryClient, def: QueryDef(args, a, e)) -> Nil {
  case def.redacted && !ffi.set_has(client.redacted_names, def.name) {
    False -> Nil
    True -> {
      ffi.set_add(client.redacted_names, def.name)
      let _ = ffi.map_delete(client.codecs, def.name)
      delete_pending_wire_matching(client, fn(wire) { wire.name == def.name })
    }
  }
}

@target(javascript)
fn decode_staged_wire(
  client: QueryClient,
  wire: StagedWire,
  report_missing: Bool,
) -> Nil {
  case
    !ffi.set_has(client.redacted_names, wire.name),
    ffi.map_get(client.pending_wire, wire.key)
  {
    True, Some(current) if current.token == wire.token ->
      case is_ambiguous_name(client, wire.name) {
        True -> {
          let _ = ffi.map_delete(client.pending_wire, wire.key)
          case report_missing {
            True ->
              diagnose(client, wire.ordinal, codec.Decode, "ambiguous codec")
            False -> Nil
          }
        }
        False ->
          case ffi.map_get(client.codecs, wire.name) {
            Some(OwnedCodec(owner_id, value_codec)) -> {
              let _ = ffi.map_delete(client.pending_wire, wire.key)
              let entry =
                find_or_create_entry(client, owner_id, wire.name, wire.subkey)
              let state = ffi.get_ref(entry.state)
              let token = ffi.next_uid()
              let cleared = EntryState(..state, write_token: token)
              ffi.set_ref(entry.state, cleared)
              let decoded = value_codec.decode(wire.value)
              case
                ffi.set_has(client.redacted_names, entry.name)
                || is_ambiguous_name(client, entry.name),
                decoded
              {
                True, _ -> Nil
                False, Error(message) ->
                  diagnose(client, wire.ordinal, codec.Decode, message)
                False, Ok(value) ->
                  case
                    is_live(client, entry)
                    && ffi.get_ref(entry.state).write_token == token
                  {
                    False -> Nil
                    True -> {
                      let waiting =
                        option.is_some(query_settlement.current(
                          entry.settlement,
                        ))
                      let next =
                        EntryState(
                          ..cleared,
                          result: Success(value, waiting, wire.updated_at),
                          invalidated: False,
                        )
                      publish_entry(client, entry, next)
                    }
                  }
              }
            }
            None if report_missing ->
              diagnose(client, wire.ordinal, codec.Decode, "missing codec")
            None -> Nil
          }
      }
    _, _ -> Nil
  }
}

fn diagnose(
  client: QueryClient,
  ordinal: Int,
  phase: CodecPhase,
  message: String,
) -> Nil {
  case client.options.on_diagnostic {
    None -> Nil
    Some(report) ->
      run_guarded(fn() {
        report(codec.CodecDiagnostic(
          "query[" <> int.to_string(ordinal) <> "]",
          phase,
          message,
        ))
      })
  }
}

@target(javascript)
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
        && client.options.now() - timestamp < stale_ms
      {
        True -> Some(value)
        False -> None
      }
    Initial | Loading | Failure(..) -> None
  }
}

@target(javascript)
fn is_entry_fresh(
  client: QueryClient,
  entry: CacheEntry,
  stale_ms: Int,
) -> Bool {
  option.is_some(fresh_value(client, entry, stale_ms))
}

@target(javascript)
fn fetch_with(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  on_done: fn(Result(a, e)) -> Nil,
  on_cancel: fn() -> Nil,
) -> fn() -> Nil {
  let entry = get_or_create_entry(client, def, args)
  case query_settlement.current(entry.settlement) {
    Some(run) ->
      join_fetch(client, entry, run, fetch_waiter(on_done, on_cancel))
    None ->
      case fresh_value(client, entry, def.stale_ms) {
        Some(value) ->
          query_settlement.warm(Ok(ffi.unsafe_coerce(value)), on_done)
        None ->
          start_or_join(
            client,
            entry,
            def,
            args,
            Some(fetch_waiter(on_done, on_cancel)),
          )
      }
  }
}

@target(javascript)
fn fetch_waiter(
  on_done: fn(Result(a, e)) -> Nil,
  on_cancel: fn() -> Nil,
) -> FetchWaiter {
  #(fn(outcome) { on_done(ffi.unsafe_coerce(outcome)) }, on_cancel)
}

@target(javascript)
fn start_or_join(
  client: QueryClient,
  entry: CacheEntry,
  def: QueryDef(args, a, e),
  args: args,
  waiter: Option(FetchWaiter),
) -> fn() -> Nil {
  case
    is_live(client, entry),
    query_settlement.current(entry.settlement),
    waiter
  {
    False, _, Some(#(_, on_cancel)) -> {
      run_guarded(on_cancel)
      noop
    }
    False, _, None | True, Some(_), None -> noop
    True, Some(run), Some(waiter) -> join_fetch(client, entry, run, waiter)
    True, None, waiter -> start_fetch(client, entry, def, args, waiter)
  }
}

@target(javascript)
fn join_fetch(
  client: QueryClient,
  entry: CacheEntry,
  run: query_settlement.Run(FetchTerminal),
  waiter: FetchWaiter,
) -> fn() -> Nil {
  let #(on_done, on_cancel) = waiter
  query_settlement.join(entry.settlement, run, on_done, on_cancel, fn() {
    maybe_cancel_if_unused(client, entry)
    run_guarded(on_cancel)
  })
}

@target(javascript)
fn to_waiting_state(
  current: AsyncResult(Erased, Erased),
  drop_previous: Bool,
) -> AsyncResult(Erased, Erased) {
  case current {
    Initial | Loading -> Loading
    Success(value:, updated_at:, ..) ->
      case drop_previous {
        True -> Loading
        False -> Success(value:, waiting: True, updated_at:)
      }
    Failure(error:, previous:, ..) ->
      case drop_previous {
        True -> Loading
        False -> Failure(error:, waiting: True, previous:)
      }
  }
}

@target(javascript)
fn to_idle_state(
  current: AsyncResult(Erased, Erased),
) -> AsyncResult(Erased, Erased) {
  case current {
    Loading -> Initial
    Success(value:, updated_at:, ..) ->
      Success(value:, waiting: False, updated_at:)
    Failure(error:, previous:, ..) -> Failure(error:, waiting: False, previous:)
    Initial -> Initial
  }
}

@target(javascript)
fn start_fetch(
  client: QueryClient,
  entry: CacheEntry,
  def: QueryDef(args, a, e),
  args: args,
  initial_waiter: Option(FetchWaiter),
) -> fn() -> Nil {
  let run = query_settlement.begin(entry.settlement)
  let unsubscribe = case initial_waiter {
    Some(waiter) -> join_fetch(client, entry, run, waiter)
    None -> noop
  }
  let previous = ffi.get_ref(entry.state)
  let waiting =
    EntryState(
      ..previous,
      result: to_waiting_state(previous.result, def.drop_previous),
      write_token: ffi.next_uid(),
    )
  publish_entry(client, entry, waiting)
  query_settlement.launch(
    entry.settlement,
    run,
    fn(resolve) {
      def.fetch(args, fn(outcome) { resolve(ffi.unsafe_coerce(outcome)) })
    },
    fn(outcome) { settle_fetch(client, entry, run, def.drop_previous, outcome) },
    fn() { cancel_in_flight(client, entry, True) },
  )
  unsubscribe
}

@target(javascript)
fn settle_fetch(
  client: QueryClient,
  entry: CacheEntry,
  run: query_settlement.Run(FetchTerminal),
  drop_previous: Bool,
  outcome: FetchTerminal,
) -> Nil {
  let timestamp = case outcome {
    Ok(_) -> client.options.now()
    Error(_) -> 0
  }
  query_settlement.finish(entry.settlement, run, outcome, fn() {
    let previous = ffi.get_ref(entry.state)
    let #(settled, invalidated) = case outcome {
      Ok(value) -> #(Success(value, False, timestamp), False)
      Error(error) -> #(
        Failure(error, False, case drop_previous {
          True -> None
          False -> value(previous.result)
        }),
        previous.invalidated,
      )
    }
    let _ = ffi.map_delete(client.pending_wire, entry.key)
    publish_entry(
      client,
      entry,
      EntryState(settled, invalidated, ffi.next_uid()),
    )
  })
}

@target(javascript)
fn maybe_cancel_if_unused(client: QueryClient, entry: CacheEntry) -> Nil {
  case
    query_settlement.current(entry.settlement),
    ffi.map_size(entry.subscribers)
  {
    Some(run), 0 ->
      case query_settlement.has_waiters(run) {
        True -> Nil
        False -> cancel_in_flight(client, entry, False)
      }
    Some(_), _ | None, _ -> Nil
  }
}

@target(javascript)
fn cancel_in_flight(
  client: QueryClient,
  entry: CacheEntry,
  notify_subscribers: Bool,
) -> Nil {
  case query_settlement.current(entry.settlement) {
    None -> Nil
    Some(_) -> {
      let cancel = query_settlement.detach(entry.settlement)
      let state = ffi.get_ref(entry.state)
      let idle =
        EntryState(
          ..state,
          result: to_idle_state(state.result),
          write_token: ffi.next_uid(),
        )
      case notify_subscribers {
        True -> publish_entry(client, entry, idle)
        False -> {
          ffi.set_ref(entry.state, idle)
          let revision = bump_key_revision(client, entry.entry_key)
          notify_key_observers(client, entry.entry_key, revision)
        }
      }
      cancel()
    }
  }
}

@target(javascript)
fn invalidate_cache_entry(client: QueryClient, entry: CacheEntry) -> Nil {
  case is_live(client, entry) {
    False -> Nil
    True -> {
      let state = ffi.get_ref(entry.state)
      let invalidated = case query_settlement.current(entry.settlement) {
        Some(_) -> to_idle_state(state.result)
        None -> state.result
      }
      let cancel = query_settlement.detach(entry.settlement)
      ffi.set_ref(entry.state, EntryState(invalidated, True, ffi.next_uid()))
      let revision = bump_key_revision(client, entry.entry_key)
      cancel()
      notify_key_observers(client, entry.entry_key, revision)
      case
        is_live(client, entry)
        && current_key_revision(client, entry.entry_key) == revision
        && ffi.map_size(entry.subscribers) > 0,
        ffi.get_ref(entry.refetch)
      {
        True, Some(refetch) -> refetch()
        True, None | False, _ -> Nil
      }
    }
  }
}

@target(javascript)
fn publish_entry(
  client: QueryClient,
  entry: CacheEntry,
  state: EntryState,
) -> Nil {
  ffi.set_ref(entry.state, state)
  let revision = bump_key_revision(client, entry.entry_key)
  list.each(ffi.map_entries(entry.subscribers), fn(pair) {
    case
      current_key_revision(client, entry.entry_key) == revision
      && ffi.map_has(entry.subscribers, pair.0)
    {
      True -> run_guarded(fn() { pair.1(state.result) })
      False -> Nil
    }
  })
  notify_key_observers(client, entry.entry_key, revision)
}

@target(javascript)
fn current_key_revision(client: QueryClient, entry_key: String) -> Int {
  option.unwrap(
    ffi.map_get(client.key_revisions, entry_key),
    ffi.get_ref(client.floor_revision),
  )
}

@target(javascript)
fn bump_key_revision(client: QueryClient, entry_key: String) -> Int {
  let revision = ffi.get_ref(client.next_revision) + 1
  ffi.set_ref(client.next_revision, revision)
  ffi.map_set(client.key_revisions, entry_key, revision)
  revision
}

@target(javascript)
fn reclaim_key_revision_if_unused(
  client: QueryClient,
  entry_key: String,
) -> Nil {
  case
    !ffi.map_has(client.entries, entry_key)
    && !ffi.map_has(client.key_observers, entry_key)
    && ffi.map_has(client.key_revisions, entry_key)
  {
    False -> Nil
    True -> {
      let floor = ffi.get_ref(client.next_revision) + 1
      ffi.set_ref(client.next_revision, floor)
      ffi.set_ref(client.floor_revision, floor)
      let _ = ffi.map_delete(client.key_revisions, entry_key)
      Nil
    }
  }
}

@target(javascript)
fn subscribe_key_observer(
  client: QueryClient,
  entry_key: String,
  notify: fn() -> Nil,
) -> fn() -> Nil {
  let observers = case ffi.map_get(client.key_observers, entry_key) {
    Some(observers) -> observers
    None -> {
      let observers = ffi.map_new()
      ffi.map_set(client.key_observers, entry_key, observers)
      observers
    }
  }
  let id = ffi.next_uid()
  ffi.map_set(observers, id, notify)
  fn() {
    case ffi.map_delete(observers, id) && ffi.map_size(observers) == 0 {
      True -> {
        let _ = ffi.map_delete(client.key_observers, entry_key)
        reclaim_key_revision_if_unused(client, entry_key)
      }
      False -> Nil
    }
  }
}

@target(javascript)
fn notify_key_observers(
  client: QueryClient,
  entry_key: String,
  revision: Int,
) -> Nil {
  case ffi.map_get(client.key_observers, entry_key) {
    None -> Nil
    Some(observers) ->
      list.each(ffi.map_entries(observers), fn(pair) {
        case
          current_key_revision(client, entry_key) == revision
          && ffi.map_has(observers, pair.0)
        {
          True -> run_guarded(pair.1)
          False -> Nil
        }
      })
  }
}

fn run_guarded(callback: fn() -> Nil) -> Nil {
  let _ = ffi.try_call(callback)
  Nil
}

// --- Immutable BEAM snapshots ---

@target(erlang)
pub fn new_client_with_options(options: ClientOptions) -> QueryClient {
  QueryClient(
    id: ffi.next_uid(),
    entries: dict.new(),
    entry_keys: set.new(),
    newest_first: [],
    pending_wire: dict.new(),
    next_wire_order: 0,
    name_owners: dict.new(),
    codecs: dict.new(),
    redacted_names: set.new(),
    options: options,
  )
}

@target(erlang)
/// Read-only singleton key for injecting a client through component trees.
pub fn client_key() -> ReadKey(QueryClient) {
  step.reserved_read_key("lui/query:client", "lui/query:client")
}

@target(erlang)
fn peek_entry_key(client: QueryClient, entry_key: String) -> AsyncResult(a, e) {
  case dict.get(client.entries, entry_key) {
    Error(Nil) -> Initial
    Ok(entry) ->
      Success(ffi.unsafe_coerce(entry.value), False, entry.updated_at)
  }
}

@target(erlang)
/// No live observer is needed for immutable request snapshots.
pub fn observe(
  logic: component.Logic(props, model, msg, event),
  _binding: QueryBinding(props, model, a, e),
) -> component.Logic(props, model, msg, event) {
  logic
}

@target(erlang)
pub fn with_view(
  logic: component.Logic(props, model, msg, event),
  binding: QueryBinding(props, model, a, e),
  view: fn(view.ViewContext(msg), model, props, AsyncResult(a, e)) ->
    view.Node(msg),
) -> component.Component(props, model, msg, event) {
  component.with_view(logic, fn(context, model, props) {
    view(context, model, props, read(binding, model, props))
  })
}

@target(erlang)
/// Check for a live entry or a pending wire row with this canonical key.
pub fn has_key(client: QueryClient, key: String) -> Bool {
  set.contains(client.entry_keys, key) || dict.has_key(client.pending_wire, key)
}

@target(erlang)
/// Count cached entries and pending rows that don't overlap a live entry.
pub fn size(client: QueryClient) -> Int {
  dict.fold(client.pending_wire, dict.size(client.entries), fn(count, key, _) {
    case set.contains(client.entry_keys, key) {
      True -> count
      False -> count + 1
    }
  })
}

@target(erlang)
/// Register a codec on a new snapshot and decode any matching staged rows.
pub fn with_registered_codec(
  client: QueryClient,
  def: QueryDef(args, a, e),
  value_codec: Codec(a),
) -> QueryClient {
  let client = remember_snapshot_definition(client, def)
  case excludes_wire(client, def.name) {
    True -> client
    False -> {
      let erased_codec =
        ErasedCodec(
          encode: fn(raw) { codec.to_json(value_codec, ffi.unsafe_coerce(raw)) },
          decode: fn(raw) {
            result.map(codec.from_dynamic(value_codec, raw), ffi.unsafe_coerce)
          },
        )
      let owner = OwnedCodec(def.id, erased_codec)
      let client =
        QueryClient(
          ..client,
          codecs: dict.insert(client.codecs, def.name, owner),
        )
      client.pending_wire
      |> dict.fold([], fn(rows, _, wire) {
        case wire.row.name == def.name {
          True -> [wire, ..rows]
          False -> rows
        }
      })
      |> list.sort(fn(left, right) { int.compare(left.order, right.order) })
      |> list.fold(client, fn(client, wire) {
        let client =
          QueryClient(
            ..client,
            pending_wire: dict.delete(client.pending_wire, wire.row.key),
          )
        decode_snapshot_row(client, owner, wire.row, wire.ordinal)
      })
    }
  }
}

@target(erlang)
/// Store a settled value in a new snapshot, preserving the entry's insertion order.
pub fn seed(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  value: a,
  updated_at: Int,
) -> Result(QueryClient, String) {
  case valid_timestamp(updated_at) {
    False -> Error("updated_at must be a non-negative safe integer")
    True -> {
      let subkey = def.key_fn(args)
      let key = storage_key(def.name, subkey)
      let client = remember_snapshot_definition(client, def)
      let client =
        QueryClient(
          ..client,
          pending_wire: dict.delete(client.pending_wire, key),
        )
      Ok(put_snapshot_entry(
        client,
        key,
        SnapshotEntry(
          def.id,
          def.name,
          subkey,
          ffi.unsafe_coerce(value),
          updated_at,
        ),
      ))
    }
  }
}

@target(erlang)
/// Restore valid wire rows into a new snapshot. Invalid envelopes change nothing.
pub fn restore_snapshot(
  client: QueryClient,
  raw_json: String,
) -> Result(QueryClient, String) {
  use raw <- result.try(ffi.parse_wire(raw_json))
  let envelope = {
    use version <- decode.field("v", decode.dynamic)
    use rows <- decode.field("rows", decode.list(of: decode.dynamic))
    decode.success(#(version, rows))
  }
  use #(version, rows) <- result.try(result.replace_error(
    decode.run(raw, envelope),
    "invalid JSON",
  ))
  let integer = codec.int()
  case codec.from_dynamic(integer, version) {
    Ok(2) -> {
      use validated <- result.try(validate_snapshot_rows(rows, integer))
      Ok(
        list.index_fold(validated, client, fn(client, row, ordinal) {
          case excludes_wire(client, row.name) {
            True -> client
            False ->
              case dict.get(client.codecs, row.name) {
                Ok(owner) -> decode_snapshot_row(client, owner, row, ordinal)
                Error(Nil) -> {
                  diagnose(client, ordinal, codec.Decode, "missing codec")
                  stage_snapshot_row(client, row, ordinal)
                }
              }
          }
        }),
      )
    }
    Ok(_) | Error(_) -> Error("invalid JSON")
  }
}

@target(erlang)
fn validate_snapshot_rows(
  rows: List(Dynamic),
  integer: Codec(Int),
) -> Result(List(WireRow), String) {
  let array = decode.list(of: decode.dynamic)
  use #(_, reversed) <- result.try(
    list.try_fold(rows, #(set.new(), []), fn(acc, raw) {
      let #(seen, rows) = acc
      case decode.run(raw, array) {
        Ok([name, subkey, value, timestamp]) ->
          case
            decode.run(name, decode.string),
            decode.run(subkey, decode.string),
            codec.from_dynamic(integer, timestamp)
          {
            Ok(name), Ok(subkey), Ok(updated_at) if updated_at >= 0 -> {
              let key = storage_key(name, subkey)
              case set.contains(seen, key) {
                True -> Error("invalid JSON")
                False ->
                  Ok(
                    #(set.insert(seen, key), [
                      WireRow(key, name, subkey, value, updated_at),
                      ..rows
                    ]),
                  )
              }
            }
            _, _, _ -> Error("invalid JSON")
          }
        Ok(_) | Error(_) -> Error("invalid JSON")
      }
    }),
  )
  Ok(list.reverse(reversed))
}

@target(erlang)
fn valid_timestamp(updated_at: Int) -> Bool {
  updated_at >= 0 && ffi.is_safe_int(updated_at)
}

@target(erlang)
fn excludes_wire(client: QueryClient, name: String) -> Bool {
  set.contains(client.redacted_names, name)
  || dict.get(client.name_owners, name) == Ok(AmbiguousOwner)
}

@target(erlang)
fn remember_snapshot_definition(
  client: QueryClient,
  def: QueryDef(args, a, e),
) -> QueryClient {
  let client = case
    def.redacted && !set.contains(client.redacted_names, def.name)
  {
    True ->
      QueryClient(
        ..client,
        redacted_names: set.insert(client.redacted_names, def.name),
      )
      |> forget_wire_name(def.name)
    False -> client
  }
  case dict.get(client.name_owners, def.name) {
    Error(Nil) ->
      QueryClient(
        ..client,
        name_owners: dict.insert(
          client.name_owners,
          def.name,
          SingleOwner(def.id),
        ),
      )
    Ok(SingleOwner(id)) if id != def.id ->
      QueryClient(
        ..client,
        name_owners: dict.insert(client.name_owners, def.name, AmbiguousOwner),
      )
      |> forget_wire_name(def.name)
    Ok(_) -> client
  }
}

@target(erlang)
fn forget_wire_name(client: QueryClient, name: String) -> QueryClient {
  QueryClient(
    ..client,
    codecs: dict.delete(client.codecs, name),
    pending_wire: dict.filter(client.pending_wire, fn(_, wire) {
      wire.row.name != name
    }),
  )
}

@target(erlang)
fn put_snapshot_entry(
  client: QueryClient,
  key: String,
  entry: SnapshotEntry,
) -> QueryClient {
  let entry_key = def_entry_key(entry.def_id, key)
  let #(entry_keys, newest_first) = case
    dict.has_key(client.entries, entry_key)
  {
    True -> #(client.entry_keys, client.newest_first)
    False -> #(set.insert(client.entry_keys, key), [
      entry_key,
      ..client.newest_first
    ])
  }
  QueryClient(
    ..client,
    entries: dict.insert(client.entries, entry_key, entry),
    entry_keys:,
    newest_first:,
  )
}

@target(erlang)
fn stage_snapshot_row(
  client: QueryClient,
  row: WireRow,
  ordinal: Int,
) -> QueryClient {
  let #(order, next_order) = case dict.get(client.pending_wire, row.key) {
    Ok(previous) -> #(previous.order, client.next_wire_order)
    Error(Nil) -> #(client.next_wire_order, client.next_wire_order + 1)
  }
  QueryClient(
    ..client,
    pending_wire: dict.insert(
      client.pending_wire,
      row.key,
      PendingWire(row, ordinal, order),
    ),
    next_wire_order: next_order,
  )
}

@target(erlang)
fn decode_snapshot_row(
  client: QueryClient,
  owner: OwnedCodec,
  row: WireRow,
  ordinal: Int,
) -> QueryClient {
  case owner.codec.decode(row.value) {
    Ok(value) ->
      put_snapshot_entry(
        client,
        row.key,
        SnapshotEntry(owner.def_id, row.name, row.subkey, value, row.updated_at),
      )
    Error(message) -> {
      diagnose(client, ordinal, codec.Decode, message)
      client
    }
  }
}

@target(erlang)
/// Serialize successful values with unambiguous, non-redacted codecs into a v2 snapshot.
pub fn dehydrate(client: QueryClient) -> String {
  let rows =
    client.newest_first
    |> list.reverse
    |> list.index_fold([], fn(rows, key, ordinal) {
      case dict.get(client.entries, key) {
        Error(Nil) -> rows
        Ok(entry) ->
          case
            set.contains(client.redacted_names, entry.name)
            || dict.get(client.name_owners, entry.name) == Ok(AmbiguousOwner)
          {
            True -> rows
            False ->
              case encode_snapshot_entry(client, entry) {
                Ok(row) -> [row, ..rows]
                Error(message) -> {
                  diagnose(client, ordinal, codec.Encode, message)
                  rows
                }
              }
          }
      }
    })
    |> list.reverse
  json.object([#("v", json.int(2)), #("rows", json.preprocessed_array(rows))])
  |> json.to_string
}

@target(erlang)
fn encode_snapshot_entry(
  client: QueryClient,
  entry: SnapshotEntry,
) -> Result(Json, String) {
  use Nil <- result.try(case valid_timestamp(entry.updated_at) {
    True -> Ok(Nil)
    False -> Error("updated_at must be a non-negative safe integer")
  })
  use encoded <- result.try(
    case
      dict.get(client.name_owners, entry.name),
      dict.get(client.codecs, entry.name)
    {
      Ok(AmbiguousOwner), _ -> Error("ambiguous codec")
      _, Ok(OwnedCodec(owner_id, value_codec)) if owner_id == entry.def_id ->
        value_codec.encode(entry.value)
      _, Ok(_) -> Error("ambiguous codec")
      _, Error(Nil) -> Error("missing codec")
    },
  )
  Ok(
    json.preprocessed_array([
      json.string(entry.name),
      json.string(entry.subkey),
      encoded,
      json.int(entry.updated_at),
    ]),
  )
}

@target(erlang)
pub fn fetch_command(
  _client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  _to_msg: fn(Result(a, e)) -> msg,
) -> Command(msg) {
  command.noop_task("query:" <> cache_key(def, args), noop)
}

@target(erlang)
pub fn fallible_fetch_command(
  _client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> command.Unmatched(a, FetchError(e)) {
  command.fallible_task("query:" <> cache_key(def, args), fn(_, _) { noop })
}

@target(erlang)
pub fn prefetch_command(
  _client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
) -> Command(msg) {
  command.noop_task("query:prefetch:" <> cache_key(def, args), noop)
}

@target(erlang)
pub fn invalidate_command(
  _client: QueryClient,
  _keys: List(String),
) -> Command(msg) {
  command.noop_task("query:invalidate", noop)
}

@target(erlang)
pub fn watch_subscription(
  client: QueryClient,
  def: QueryDef(args, a, e),
  args: args,
  to_msg: fn(AsyncResult(a, e)) -> msg,
) -> Subscription(msg) {
  let key = live_key(client, def_entry_key(def.id, cache_key(def, args)))
  subscription.make_keyed_as(def.sub_key, key, key, fn(_) { noop })
  |> subscription.map(to_msg)
}
