@target(erlang)
import gleam/bit_array
@target(javascript)
import gleam/float
import gleam/int
@target(erlang)
import gleam/json
import gleam/list
import gleam/option.{type Option, None as OptNone, Some}
import gleam/string
import lui/internal/ffi.{type Erased}

/// Cleanup function called when a subscription is torn down.
pub type Unsubscribe =
  fn() -> Nil

/// Typed dependency values for deterministic subscription keying (`key_of`).
pub type Dep {
  StrDep(String)
  IntDep(Int)
  FloatDep(Float)
  BoolDep(Bool)
  NullDep
}

/// Typed identity key for a persistent subscription whose emitted raw value type
/// stays fixed across renders (enabling stale-closure-free `map` without restarts).
pub opaque type SubKey(raw) {
  SubKey(id: Int, name: String)
}

/// Typed identity key for a `direct` host subscription whose `state` and emitted
/// raw value types stay fixed across renders (enabling in-place `state` & `map` updates).
pub opaque type DirectKey(state, raw) {
  DirectKey(id: Int, name: String)
}

@internal
pub type SubFamily {
  UnmappedSub
  KeyedSub(Int)
  EphemeralSub(Int)
}

/// Allocate a fresh typed `SubKey(raw)` with a human-readable `name`.
pub fn sub_key(name: String) -> SubKey(raw) {
  SubKey(id: ffi.next_uid(), name: name)
}

@target(erlang)
/// Internal reserved framework singleton `SubKey` (negative IDs are disjoint from `next_uid() >= 1`).
@internal
pub fn reserved_sub_key(reserved_id: Int, name: String) -> SubKey(raw) {
  SubKey(id: reserved_id, name: name)
}

/// Allocate a fresh typed `DirectKey(state, raw)` with a human-readable `name`.
pub fn direct_key(name: String) -> DirectKey(state, raw) {
  DirectKey(id: ffi.next_uid(), name: name)
}

/// Keyed live subscription managed by the component runtime.
///
/// The `resolve` function is stored separately from `start`/`attach` so `map`
/// composes without stale closures when a subscription stays alive across re-renders
/// under the same typed resource family.
pub opaque type Subscription(msg) {
  None
  Batch(List(Subscription(msg)))
  Sub(
    key: String,
    deps_key: String,
    family: SubFamily,
    start: fn(fn(Erased) -> Nil) -> Unsubscribe,
    resolve: fn(Erased) -> Option(msg),
  )
  DirectSub(
    key: String,
    deps_key: String,
    family: SubFamily,
    state: Erased,
    attach: fn(fn() -> Erased, fn(Erased) -> Nil) -> Unsubscribe,
    resolve: fn(Erased) -> Option(msg),
  )
}

/// No active subscriptions.
pub fn none() -> Subscription(msg) {
  None
}

/// Combine multiple subscriptions, flattening `None` and nested `Batch`es.
pub fn batch(subs: List(Subscription(msg))) -> Subscription(msg) {
  let flat = list.flat_map(subs, flatten)
  case flat {
    [] -> None
    [single] -> single
    many -> Batch(many)
  }
}

/// Flatten a `Subscription` tree into a list of leaf subscriptions (omitting `None`).
pub fn flatten(sub: Subscription(msg)) -> List(Subscription(msg)) {
  case sub {
    None -> []
    Batch(items) -> list.flat_map(items, flatten)
    other -> [other]
  }
}

@target(javascript)
/// Encode a deterministic subscription key from `name` and typed `deps`,
/// escaping `:` -> `::` in `name` and distinguishing `"1"` / `1` / `null` / `"-0"`.
pub fn key_of(name: String, deps: List(Dep)) -> String {
  let escaped_name = string.replace(in: name, each: ":", with: "::")
  case deps {
    [] -> escaped_name
    _ -> {
      let encoded =
        deps
        |> list.map(encode_dep)
        |> string.join(",")
      escaped_name <> ":" <> encoded
    }
  }
}

@target(erlang)
pub fn key_of(name: String, deps: List(Dep)) -> String {
  let escaped_name = escape_colon_bytes(name)
  case deps {
    [] -> escaped_name
    _ -> {
      let encoded =
        deps
        |> list.map(encode_dep)
        |> string.join(",")
      escaped_name <> ":" <> encoded
    }
  }
}

@target(erlang)
fn escape_colon_bytes(name: String) -> String {
  let bytes = bit_array.from_string(name)
  case has_colon_byte(bytes) {
    False -> name
    True ->
      case
        escape_colon_loop(bytes, [])
        |> list.reverse
        |> bit_array.concat
        |> bit_array.to_string
      {
        Ok(s) -> s
        Error(_) -> name
      }
  }
}

@target(erlang)
fn has_colon_byte(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<58:8, _rest:bits>> -> True
    <<_b:8, rest:bits>> -> has_colon_byte(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_colon_loop(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<58:8, rest:bits>> -> escape_colon_loop(rest, [<<"::":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_colon_loop(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

@target(javascript)
fn encode_dep(dep: Dep) -> String {
  case dep {
    StrDep(s) ->
      case ffi.json_stringify(ffi.unsafe_coerce(s)) {
        Ok(quoted) -> quoted
        Error(_) -> "\"" <> s <> "\""
      }
    IntDep(i) -> int.to_string(i)
    FloatDep(f) ->
      case ffi.is_negative_zero(f) {
        True -> "-0"
        False -> float.to_string(f)
      }
    BoolDep(True) -> "true"
    BoolDep(False) -> "false"
    NullDep -> "null"
  }
}

@target(erlang)
fn encode_dep(dep: Dep) -> String {
  case dep {
    StrDep(s) -> json.to_string(json.string(s))
    IntDep(i) -> int.to_string(i)
    FloatDep(f) ->
      case ffi.is_negative_zero(f) {
        True -> "-0"
        False -> ffi.format_js_float(f)
      }
    BoolDep(True) -> "true"
    BoolDep(False) -> "false"
    NullDep -> "null"
  }
}

/// Combine `key` and `deps_key` into the canonical runtime diff key.
pub fn full_key(key: String, deps_key: String) -> String {
  case deps_key {
    "" -> key
    _ -> key <> "\u{0000}" <> deps_key
  }
}

/// Create a keyed live subscription. While `full_key(key, deps_key)` stays unchanged
/// across renders, the runtime keeps the subscription running without restarting it.
///
/// Use `make_keyed` with a persistent `SubKey` when piping into `map` / `map_maybe`
/// so message mapping updates in place without tearing down the subscription.
pub fn make(
  key: String,
  deps_key: String,
  start: fn(fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  Sub(
    key: key,
    deps_key: deps_key,
    family: UnmappedSub,
    start: fn(emit_erased) {
      start(fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    },
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
  )
}

/// Create a typed-key live subscription that stays alive across `map` / `map_maybe`
/// closure changes with zero restarts.
pub fn make_keyed(
  key: SubKey(msg),
  deps_key: String,
  start: fn(fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  make_keyed_as(key, key.name, deps_key, start)
}

/// Create a typed-key live subscription under an explicit string `instance_key`,
/// sharing the typed source-message contract of `key`.
pub fn make_keyed_as(
  key: SubKey(msg),
  instance_key: String,
  deps_key: String,
  start: fn(fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  Sub(
    key: instance_key,
    deps_key: deps_key,
    family: KeyedSub(key.id),
    start: fn(emit_erased) {
      start(fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    },
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
  )
}

/// Create a synchronous direct host subscription whose typed `state` updates in place
/// on every render while `key` and `deps_key` remain unchanged.
/// The `attach` callback receives `get_state: fn() -> state` so handlers always
/// read the latest render's state without detaching/reattaching DOM listeners.
pub fn direct(
  key: DirectKey(state, msg),
  deps_key: String,
  state: state,
  attach: fn(fn() -> state, fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  direct_as(key, key.name, deps_key, state, attach)
}

/// Create a typed direct host subscription under an explicit string `instance_key`,
/// sharing the typed `(state, msg)` contract of `key`.
pub fn direct_as(
  key: DirectKey(state, msg),
  instance_key: String,
  deps_key: String,
  state: state,
  attach: fn(fn() -> state, fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  DirectSub(
    key: instance_key,
    deps_key: deps_key,
    family: KeyedSub(key.id),
    state: ffi.unsafe_coerce(state),
    attach: fn(get_state_erased, emit_erased) {
      attach(fn() { ffi.unsafe_coerce(get_state_erased()) }, fn(m) {
        emit_erased(ffi.unsafe_coerce(m))
      })
    },
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
  )
}

fn mapped_family(family: SubFamily) -> SubFamily {
  case family {
    UnmappedSub -> EphemeralSub(ffi.next_uid())
    KeyedSub(id) -> KeyedSub(id)
    EphemeralSub(id) -> EphemeralSub(id)
  }
}

/// Transform messages emitted by a subscription.
/// Subscriptions created via `make_keyed` / `direct` update their mapper in place
/// without restarting; unkeyed `make` subscriptions restart safely on re-render.
pub fn map(sub: Subscription(a), f: fn(a) -> b) -> Subscription(b) {
  case sub {
    None -> None
    Batch(items) -> Batch(list.map(items, fn(s) { map(s, f) }))
    Sub(key, deps_key, family, start, resolve) ->
      Sub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        start: start,
        resolve: fn(raw) { option.map(resolve(raw), f) },
      )
    DirectSub(key, deps_key, family, state, attach, resolve) ->
      DirectSub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        state: state,
        attach: attach,
        resolve: fn(raw) { option.map(resolve(raw), f) },
      )
  }
}

/// Filter-map messages emitted by a subscription (`None` ignores an emission).
pub fn map_maybe(
  sub: Subscription(a),
  f: fn(a) -> Option(b),
) -> Subscription(b) {
  case sub {
    None -> None
    Batch(items) -> Batch(list.map(items, fn(s) { map_maybe(s, f) }))
    Sub(key, deps_key, family, start, resolve) ->
      Sub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        start: start,
        resolve: fn(raw) { option.then(resolve(raw), f) },
      )
    DirectSub(key, deps_key, family, state, attach, resolve) ->
      DirectSub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        state: state,
        attach: attach,
        resolve: fn(raw) { option.then(resolve(raw), f) },
      )
  }
}

/// Keep the subscription active for side effects while ignoring all emitted messages.
pub fn as_noop(sub: Subscription(a)) -> Subscription(b) {
  case sub {
    None -> None
    Batch(items) -> Batch(list.map(items, as_noop))
    Sub(key, deps_key, family, start, _resolve) ->
      Sub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        start: start,
        resolve: fn(_) { OptNone },
      )
    DirectSub(key, deps_key, family, state, attach, _resolve) ->
      DirectSub(
        key: key,
        deps_key: deps_key,
        family: mapped_family(family),
        state: state,
        attach: attach,
        resolve: fn(_) { OptNone },
      )
  }
}

@internal
pub fn entry_full_key(s: Subscription(msg)) -> Option(String) {
  case s {
    Sub(key, deps_key, _, _, _) -> Some(full_key(key, deps_key))
    DirectSub(key, deps_key, _, _, _, _) -> Some(full_key(key, deps_key))
    None | Batch(_) -> OptNone
  }
}

@internal
pub fn entry_family(s: Subscription(msg)) -> SubFamily {
  case s {
    Sub(_, _, family, _, _) -> family
    DirectSub(_, _, family, _, _, _) -> family
    None | Batch(_) -> EphemeralSub(0)
  }
}

@internal
pub fn is_direct(s: Subscription(msg)) -> Bool {
  case s {
    DirectSub(_, _, _, _, _, _) -> True
    None | Batch(_) | Sub(_, _, _, _, _) -> False
  }
}

@internal
pub fn dispatch_update(
  spec: Subscription(msg),
  on_sub: fn(fn(Erased) -> Option(msg)) -> Nil,
  on_direct: fn(Erased, fn(Erased) -> Option(msg)) -> Nil,
) -> Nil {
  case spec {
    Sub(_, _, _, _, resolve) -> on_sub(resolve)
    DirectSub(_, _, _, next_state, _, resolve) -> on_direct(next_state, resolve)
    None | Batch(_) -> Nil
  }
}

@internal
pub fn dispatch_start(
  spec: Subscription(msg),
  on_sub: fn(fn(fn(Erased) -> Nil) -> Unsubscribe, fn(Erased) -> Option(msg)) ->
    Nil,
  on_direct: fn(
    Erased,
    fn(fn() -> Erased, fn(Erased) -> Nil) -> Unsubscribe,
    fn(Erased) -> Option(msg),
  ) -> Nil,
) -> Nil {
  case spec {
    Sub(_, _, _, start, resolve) -> on_sub(start, resolve)
    DirectSub(_, _, _, initial_state, attach, resolve) ->
      on_direct(initial_state, attach, resolve)
    None | Batch(_) -> Nil
  }
}
