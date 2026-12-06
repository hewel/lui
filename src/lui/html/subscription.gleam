import gleam/int
import gleam/option.{type Option, None, Some}
import lui/internal/ffi
import lui/subscription.{type Subscription, type Unsubscribe}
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

@external(javascript, "../../lui_dom_ffi.mjs", "push_state")
pub fn push_state(url: String) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "replace_state")
pub fn replace_state(url: String) -> Nil

/// Subscribe to a `document`-level DOM event (e.g. `"keydown"`, `"click"`, `"visibilitychange"`).
/// Uses `subscription.direct` so `handler` updates in place across renders without
/// detaching or reattaching the underlying DOM listener.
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
  subscription.direct(key, event, handler, fn(get_handler, dispatch) {
    ffi_on_document_event(event, fn(payload) {
      case get_handler()(payload) {
        Some(msg) -> dispatch(msg)
        None -> Nil
      }
    })
  })
}

/// Subscribe to a `window`-level DOM event (e.g. `"resize"`, `"scroll"`, `"online"`, `"offline"`).
/// Uses `subscription.direct` so `handler` updates in place across renders without
/// detaching or reattaching the underlying DOM listener.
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
  subscription.direct(key, event, handler, fn(get_handler, dispatch) {
    ffi_on_window_event(event, fn(payload) {
      case get_handler()(payload) {
        Some(msg) -> dispatch(msg)
        None -> Nil
      }
    })
  })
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
  subscription.direct(key, "", to_msg, fn(get_to_msg, dispatch) {
    ffi_on_animation_frame(fn(timestamp) { dispatch(get_to_msg()(timestamp)) })
  })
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
  subscription.direct(
    key,
    int.to_string(delay),
    to_msg,
    fn(get_to_msg, dispatch) {
      let timer_id =
        ffi.set_interval(delay, fn() { dispatch(get_to_msg()(ffi.now_ms())) })
      fn() { ffi.clear_interval(timer_id) }
    },
  )
}

/// Subscribe to browser history `popstate` events delivering the current `pathname <> search`.
pub fn on_popstate(to_msg: fn(String) -> msg) -> Subscription(msg) {
  subscription.direct("dom:popstate", "", to_msg, fn(get_to_msg, dispatch) {
    ffi_on_popstate(fn(url) { dispatch(get_to_msg()(url)) })
  })
}
