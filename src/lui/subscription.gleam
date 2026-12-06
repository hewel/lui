import gleam/float
import gleam/int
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

/// Keyed live subscription managed by the component runtime.
///
/// The `resolve` function is stored separately from `start`/`attach` so `map`
/// composes without stale closures when a subscription stays alive across re-renders.
pub opaque type Subscription(msg) {
  None
  Batch(List(Subscription(msg)))
  Sub(
    key: String,
    deps_key: String,
    start: fn(fn(Erased) -> Nil) -> Unsubscribe,
    resolve: fn(Erased) -> Option(msg),
  )
  DirectSub(
    key: String,
    deps_key: String,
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

/// Combine `key` and `deps_key` into the canonical runtime diff key.
pub fn full_key(key: String, deps_key: String) -> String {
  case deps_key {
    "" -> key
    _ -> key <> "\u{0000}" <> deps_key
  }
}

/// Create a keyed live subscription. While `full_key(key, deps_key)` stays unchanged
/// across renders, the runtime keeps the subscription running without restarting it.
pub fn make(
  key: String,
  deps_key: String,
  start: fn(fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  Sub(
    key: key,
    deps_key: deps_key,
    start: fn(emit_erased) {
      start(fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    },
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
  )
}

/// Create a synchronous direct host subscription whose `state` updates in place
/// on every render while `full_key(key, deps_key)` remains unchanged.
/// The `attach` callback receives `get_state: fn() -> state` so handlers always
/// read the latest render's state without detaching/reattaching DOM listeners.
pub fn direct(
  key: String,
  deps_key: String,
  state: state,
  attach: fn(fn() -> state, fn(msg) -> Nil) -> Unsubscribe,
) -> Subscription(msg) {
  DirectSub(
    key: key,
    deps_key: deps_key,
    state: ffi.unsafe_coerce(state),
    attach: fn(get_state_erased, emit_erased) {
      attach(fn() { ffi.unsafe_coerce(get_state_erased()) }, fn(m) {
        emit_erased(ffi.unsafe_coerce(m))
      })
    },
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
  )
}

/// Transform messages emitted by a subscription without restarting it on re-render.
pub fn map(sub: Subscription(a), f: fn(a) -> b) -> Subscription(b) {
  case sub {
    None -> None
    Batch(items) -> Batch(list.map(items, fn(s) { map(s, f) }))
    Sub(key, deps_key, start, resolve) ->
      Sub(key: key, deps_key: deps_key, start: start, resolve: fn(raw) {
        option.map(resolve(raw), f)
      })
    DirectSub(key, deps_key, state, attach, resolve) ->
      DirectSub(
        key: key,
        deps_key: deps_key,
        state: state,
        attach: attach,
        resolve: fn(raw) { option.map(resolve(raw), f) },
      )
  }
}

/// Keep the subscription active for side effects while ignoring all emitted messages.
pub fn as_noop(sub: Subscription(a)) -> Subscription(b) {
  case sub {
    None -> None
    Batch(items) -> Batch(list.map(items, as_noop))
    Sub(key, deps_key, start, _resolve) ->
      Sub(key: key, deps_key: deps_key, start: start, resolve: fn(_) { OptNone })
    DirectSub(key, deps_key, state, attach, _resolve) ->
      DirectSub(
        key: key,
        deps_key: deps_key,
        state: state,
        attach: attach,
        resolve: fn(_) { OptNone },
      )
  }
}

@internal
pub fn entry_full_key(s: Subscription(msg)) -> Option(String) {
  case s {
    Sub(key, deps_key, _, _) -> Some(full_key(key, deps_key))
    DirectSub(key, deps_key, _, _, _) -> Some(full_key(key, deps_key))
    _ -> OptNone
  }
}

@internal
pub fn is_direct(s: Subscription(msg)) -> Bool {
  case s {
    DirectSub(_, _, _, _, _) -> True
    _ -> False
  }
}

@internal
pub fn dispatch_update(
  spec: Subscription(msg),
  on_sub: fn(fn(Erased) -> Option(msg)) -> Nil,
  on_direct: fn(Erased, fn(Erased) -> Option(msg)) -> Nil,
) -> Nil {
  case spec {
    Sub(_, _, _, resolve) -> on_sub(resolve)
    DirectSub(_, _, next_state, _, resolve) -> on_direct(next_state, resolve)
    _ -> Nil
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
    Sub(_, _, start, resolve) -> on_sub(start, resolve)
    DirectSub(_, _, initial_state, attach, resolve) ->
      on_direct(initial_state, attach, resolve)
    _ -> Nil
  }
}
