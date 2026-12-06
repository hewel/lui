import gleam/int
import gleam/option.{type Option}
import lui/internal/ffi
import lui/subscription.{type SubKey, type Subscription, type Unsubscribe}
import lui/view.{type EventPayload}

@external(javascript, "../../lui_dom_ffi.mjs", "on_document_event")
fn ffi_on_document_event(
  event: String,
  cb: fn(EventPayload) -> Nil,
) -> Unsubscribe

@external(javascript, "../../lui_dom_ffi.mjs", "on_window_event")
fn ffi_on_window_event(
  event: String,
  cb: fn(EventPayload) -> Nil,
) -> Unsubscribe

@external(javascript, "../../lui_dom_ffi.mjs", "on_animation_frame")
fn ffi_on_animation_frame(cb: fn(Float) -> Nil) -> Unsubscribe

@external(javascript, "../../lui_dom_ffi.mjs", "on_popstate")
fn ffi_on_popstate(cb: fn(String) -> Nil) -> Unsubscribe

@external(javascript, "../../lui_dom_ffi.mjs", "get_pathname")
pub fn get_pathname() -> String

@external(javascript, "../../lui_dom_ffi.mjs", "get_search")
pub fn get_search() -> String

/// Low-level raw `window.history.pushState(null, "", url)` writer.
/// Warning: writes `null` history state and bypasses `lui/router` ownership — do not mix
/// with a live `lui/router.Router` (use `router.push` / `router.browser_push_cmd` instead).
@external(javascript, "../../lui_dom_ffi.mjs", "push_state")
pub fn push_state(url: String) -> Nil

/// Low-level raw `window.history.replaceState(null, "", url)` writer.
/// Warning: writes `null` history state and bypasses `lui/router` ownership — do not mix
/// with a live `lui/router.Router` (use `router.replace` / `router.browser_replace_cmd` instead).
@external(javascript, "../../lui_dom_ffi.mjs", "replace_state")
pub fn replace_state(url: String) -> Nil

fn document_sub_key() -> SubKey(EventPayload) {
  ffi.html_sub_document_key_once(fn() {
    subscription.sub_key("lui/html/subscription:document")
  })
}

fn window_sub_key() -> SubKey(EventPayload) {
  ffi.html_sub_window_key_once(fn() {
    subscription.sub_key("lui/html/subscription:window")
  })
}

fn raf_sub_key() -> SubKey(Float) {
  ffi.html_sub_raf_key_once(fn() {
    subscription.sub_key("lui/html/subscription:raf")
  })
}

fn every_sub_key() -> SubKey(Int) {
  ffi.html_sub_every_key_once(fn() {
    subscription.sub_key("lui/html/subscription:every")
  })
}

fn popstate_sub_key() -> SubKey(String) {
  ffi.html_sub_popstate_key_once(fn() {
    subscription.sub_key("lui/html/subscription:popstate")
  })
}

/// Subscribe to a `document`-level DOM event (e.g. `"keydown"`, `"click"`, `"visibilitychange"`).
/// Updates `handler` in place across renders without detaching or reattaching the DOM listener.
pub fn on_document(
  event: String,
  handler: fn(EventPayload) -> Option(msg),
) -> Subscription(msg) {
  on_document_keyed("dom:document:" <> event, event, handler)
}

/// Subscribe to a `document`-level DOM event with an explicit subscription key.
pub fn on_document_keyed(
  key: String,
  event: String,
  handler: fn(EventPayload) -> Option(msg),
) -> Subscription(msg) {
  subscription.make_keyed_as(document_sub_key(), key, event, fn(dispatch) {
    ffi_on_document_event(event, dispatch)
  })
  |> subscription.map_maybe(handler)
}

/// Subscribe to a `window`-level DOM event (e.g. `"resize"`, `"scroll"`, `"online"`, `"offline"`).
/// Updates `handler` in place across renders without detaching or reattaching the DOM listener.
pub fn on_window(
  event: String,
  handler: fn(EventPayload) -> Option(msg),
) -> Subscription(msg) {
  on_window_keyed("dom:window:" <> event, event, handler)
}

/// Subscribe to a `window`-level DOM event with an explicit subscription key.
pub fn on_window_keyed(
  key: String,
  event: String,
  handler: fn(EventPayload) -> Option(msg),
) -> Subscription(msg) {
  subscription.make_keyed_as(window_sub_key(), key, event, fn(dispatch) {
    ffi_on_window_event(event, dispatch)
  })
  |> subscription.map_maybe(handler)
}

/// Subscribe to `requestAnimationFrame` ticks delivering the high-resolution timestamp (`Float` ms).
pub fn on_animation_frame(to_msg: fn(Float) -> msg) -> Subscription(msg) {
  on_animation_frame_keyed("dom:raf", to_msg)
}

/// Subscribe to `requestAnimationFrame` ticks with an explicit subscription key.
pub fn on_animation_frame_keyed(
  key: String,
  to_msg: fn(Float) -> msg,
) -> Subscription(msg) {
  subscription.make_keyed_as(raf_sub_key(), key, "", fn(dispatch) {
    ffi_on_animation_frame(dispatch)
  })
  |> subscription.map(to_msg)
}

/// Subscribe to a periodic interval timer firing every `interval_ms` milliseconds
/// with the current epoch timestamp (`Int` ms). Changing `interval_ms` restarts the timer;
/// changing only `to_msg` updates in place without resetting the interval phase.
pub fn every(interval_ms: Int, to_msg: fn(Int) -> msg) -> Subscription(msg) {
  every_keyed("dom:every", interval_ms, to_msg)
}

/// Subscribe to a periodic interval timer with an explicit subscription key.
pub fn every_keyed(
  key: String,
  interval_ms: Int,
  to_msg: fn(Int) -> msg,
) -> Subscription(msg) {
  let delay = case interval_ms < 0 {
    True -> 0
    False -> interval_ms
  }
  subscription.make_keyed_as(
    every_sub_key(),
    key,
    int.to_string(delay),
    fn(dispatch) {
      let timer_id = ffi.set_interval(delay, fn() { dispatch(ffi.now_ms()) })
      fn() { ffi.clear_interval(timer_id) }
    },
  )
  |> subscription.map(to_msg)
}

/// Subscribe to browser history `popstate` events delivering the current `pathname <> search`.
/// Note: When using `lui/router`, prefer `router.browser_location_subscription` instead of
/// mixing raw `push_state` / `replace_state` / `on_popstate` with a live router.
pub fn on_popstate(to_msg: fn(String) -> msg) -> Subscription(msg) {
  subscription.make_keyed_as(
    popstate_sub_key(),
    "dom:popstate",
    "",
    fn(dispatch) { ffi_on_popstate(dispatch) },
  )
  |> subscription.map(to_msg)
}
