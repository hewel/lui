import gleam/option.{type Option, None, Some}
import lui/internal/ffi.{type Erased}

/// Opaque host node handle passed to element mount callbacks.
/// Concrete hosts (e.g. `lui/browser_host`, `lui/testing/test_host`) provide typed conversions.
pub type HostNode =
  ffi.HostNode

/// Cleanup function executed when an element unmounts or its mount is replaced.
pub type Cleanup =
  fn() -> Nil

/// Execution strategy when an element's mount keeps the same `name` across renders.
type MountRunner {
  /// Tears down and re-runs `run` when `args_key` changes; stays alive when unchanged.
  SimpleMount(run: fn(HostNode, fn(Erased) -> Nil) -> Cleanup)
  /// Stays alive across `args_key` changes for the same `name`, receiving new `args_key`
  /// via the returned `on_update` callback (matching `@effect/ui`'s `MountArgs` stream).
  LiveMount(
    start: fn(HostNode, fn(Erased) -> Nil) -> #(fn(String) -> Nil, Cleanup),
  )
}

/// Typed identity key for an element mount whose emitted raw message type stays
/// fixed across renders (enabling stale-closure-free `map` without mount restarts).
pub opaque type MountKey(raw) {
  MountKey(id: Int, name: String)
}

@internal
pub type MountFamily {
  UnmappedMount
  KeyedMount(Int)
  EphemeralMount(Int)
}

/// Allocate a fresh typed `MountKey(raw)` with a human-readable `name`.
pub fn mount_key(name: String) -> MountKey(raw) {
  MountKey(id: ffi.next_uid(), name: name)
}

/// Keyed host-node mount lifecycle attached to an element.
///
/// `resolve` is kept separate from `runner` so `map` never introduces stale closures
/// when a mount persists across re-renders under the same typed `MountKey`.
pub opaque type Mount(msg) {
  Mount(
    name: String,
    args_key: String,
    family: MountFamily,
    before_commit: Bool,
    runner: MountRunner,
    resolve: fn(Erased) -> Option(msg),
    paint: Option(fn(HostNode) -> Nil),
  )
}

/// Create a keyed mount that runs `run(host_node, dispatch)` after DOM commit.
/// Re-runs if `args_key` changes; stays alive if both `name` and `args_key` match.
///
/// Use `make_keyed` with a persistent `MountKey` when piping into `map` so
/// message mappers update in place without restarting the mount.
pub fn make(
  name: String,
  args_key: String,
  run: fn(HostNode, fn(msg) -> Nil) -> Cleanup,
) -> Mount(msg) {
  Mount(
    name: name,
    args_key: args_key,
    family: UnmappedMount,
    before_commit: False,
    runner: SimpleMount(fn(node, emit_erased) {
      run(node, fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    }),
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
    paint: None,
  )
}

/// Create a typed-key mount that stays alive across `map` closure updates while
/// `args_key` stays unchanged.
pub fn make_keyed(
  key: MountKey(msg),
  args_key: String,
  run: fn(HostNode, fn(msg) -> Nil) -> Cleanup,
) -> Mount(msg) {
  Mount(
    name: key.name,
    args_key: args_key,
    family: KeyedMount(key.id),
    before_commit: False,
    runner: SimpleMount(fn(node, emit_erased) {
      run(node, fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    }),
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
    paint: None,
  )
}

/// Create a persistent live mount that keeps its underlying resource alive across
/// `args_key` changes for the same `name`, notifying `on_update(new_args_key)` in place.
pub fn make_live(
  name: String,
  args_key: String,
  start: fn(HostNode, fn(msg) -> Nil) -> #(fn(String) -> Nil, Cleanup),
) -> Mount(msg) {
  Mount(
    name: name,
    args_key: args_key,
    family: UnmappedMount,
    before_commit: False,
    runner: LiveMount(fn(node, emit_erased) {
      start(node, fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    }),
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
    paint: None,
  )
}

/// Create a typed-key live mount that keeps its underlying resource alive across
/// both `args_key` and `map` closure updates.
pub fn make_live_keyed(
  key: MountKey(msg),
  args_key: String,
  start: fn(HostNode, fn(msg) -> Nil) -> #(fn(String) -> Nil, Cleanup),
) -> Mount(msg) {
  Mount(
    name: key.name,
    args_key: args_key,
    family: KeyedMount(key.id),
    before_commit: False,
    runner: LiveMount(fn(node, emit_erased) {
      start(node, fn(m) { emit_erased(ffi.unsafe_coerce(m)) })
    }),
    resolve: fn(raw) { Some(ffi.unsafe_coerce(raw)) },
    paint: None,
  )
}

/// Mark a mount to run inside the flush loop *before* `host.commit()`, folding any
/// synchronous state updates it triggers into the same commit frame.
pub fn before_commit(m: Mount(msg)) -> Mount(msg) {
  Mount(..m, before_commit: True)
}

/// Provide a synchronous inert-host paint hook (used by snapshot/devtools hosts
/// when `host.runs_mounts == False`).
pub fn with_paint(m: Mount(msg), paint: fn(HostNode) -> Nil) -> Mount(msg) {
  Mount(..m, paint: Some(paint))
}

fn mapped_family(family: MountFamily) -> MountFamily {
  case family {
    UnmappedMount -> EphemeralMount(ffi.next_uid())
    KeyedMount(id) -> KeyedMount(id)
    EphemeralMount(id) -> EphemeralMount(id)
  }
}

/// Transform messages emitted by this mount.
/// Mounts created with `make_keyed` / `make_live_keyed` update their mapper in place
/// without restarting; unkeyed mounts restart safely on re-render.
pub fn map(m: Mount(a), f: fn(a) -> b) -> Mount(b) {
  Mount(
    name: m.name,
    args_key: m.args_key,
    family: mapped_family(m.family),
    before_commit: m.before_commit,
    runner: m.runner,
    resolve: fn(raw) { option.map(m.resolve(raw), f) },
    paint: m.paint,
  )
}

/// Run this mount for its imperative host-node lifecycle while ignoring any emitted messages.
pub fn as_noop(m: Mount(a)) -> Mount(b) {
  Mount(
    name: m.name,
    args_key: m.args_key,
    family: mapped_family(m.family),
    before_commit: m.before_commit,
    runner: m.runner,
    resolve: fn(_) { None },
    paint: m.paint,
  )
}

@internal
pub fn mount_name(m: Mount(msg)) -> String {
  m.name
}

@internal
pub fn mount_args_key(m: Mount(msg)) -> String {
  m.args_key
}

@internal
pub fn mount_family(m: Mount(msg)) -> MountFamily {
  m.family
}

@internal
pub fn mount_before_commit(m: Mount(msg)) -> Bool {
  m.before_commit
}

@internal
pub fn mount_is_live(m: Mount(msg)) -> Bool {
  case m.runner {
    LiveMount(_) -> True
    SimpleMount(_) -> False
  }
}

@internal
pub fn mount_paint(m: Mount(msg)) -> Option(fn(HostNode) -> Nil) {
  m.paint
}

@internal
pub fn mount_resolve(m: Mount(msg)) -> fn(Erased) -> Option(msg) {
  m.resolve
}

@internal
pub fn dispatch_runner(
  m: Mount(msg),
  on_simple: fn(fn(HostNode, fn(Erased) -> Nil) -> Cleanup) -> a,
  on_live: fn(fn(HostNode, fn(Erased) -> Nil) -> #(fn(String) -> Nil, Cleanup)) ->
    a,
) -> a {
  case m.runner {
    SimpleMount(run) -> on_simple(run)
    LiveMount(start) -> on_live(start)
  }
}
