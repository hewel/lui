//// Single host-neutral policy source for direct events, HTML boolean attributes,
//// controlled properties, namespace-aware URL sanitization, HTML/script escaping,
//// and head attribute sanitization.

@target(erlang)
import gleam/bit_array
@target(erlang)
import gleam/list
@target(erlang)
import gleam/string
@target(javascript)
import lui/internal/attribute.{type Namespace}
@target(erlang)
import lui/internal/attribute.{type Namespace, Html}
import lui/internal/ffi

@target(javascript)
/// Return `True` for the 12 non-bubbling / element-local events attached directly
/// on the target element rather than delegated on the root container.
@external(javascript, "../../lui_ffi.mjs", "is_direct_event")
pub fn is_direct_event(name: String) -> Bool

@target(erlang)
pub fn is_direct_event(name: String) -> Bool {
  case name {
    "focus"
    | "blur"
    | "scroll"
    | "load"
    | "error"
    | "mouseenter"
    | "mouseleave"
    | "pointerenter"
    | "pointerleave"
    | "toggle"
    | "close"
    | "cancel" -> True
    _ -> False
  }
}

@target(javascript)
/// Return `True` for the 23 standard HTML boolean presence attributes
/// (ASCII case-insensitive).
@external(javascript, "../../lui_ffi.mjs", "is_html_boolean_attr")
pub fn is_html_boolean_attr(name: String) -> Bool

@target(erlang)
pub fn is_html_boolean_attr(name: String) -> Bool {
  case ffi.ascii_lower(name) {
    "disabled"
    | "hidden"
    | "checked"
    | "selected"
    | "readonly"
    | "required"
    | "multiple"
    | "autofocus"
    | "open"
    | "novalidate"
    | "controls"
    | "autoplay"
    | "loop"
    | "muted"
    | "playsinline"
    | "defer"
    | "async"
    | "ismap"
    | "reversed"
    | "inert"
    | "allowfullscreen"
    | "nomodule"
    | "default" -> True
    _ -> False
  }
}

@target(javascript)
/// Return `True` for the 5 controlled HTML properties tracked by hosts
/// (`value`, `checked`, `selected`, `open`, `popoverOpen`).
@external(javascript, "../../lui_ffi.mjs", "is_controlled_prop")
pub fn is_controlled_prop(name: String) -> Bool

@target(erlang)
pub fn is_controlled_prop(name: String) -> Bool {
  case name {
    "value" | "checked" | "selected" | "open" | "popoverOpen" -> True
    _ -> False
  }
}

/// Return `True` when `(ns, name)` is a URL-bearing attribute in `ns` whose
/// `value` carries a blocked scheme (`javascript:`, `vbscript:`).
pub fn blocked_url_attr(ns: Namespace, name: String, value: String) -> Bool {
  attribute.url_attribute(ns, name) && ffi.is_blocked_url(value)
}

@target(javascript)
/// Escape HTML text node content (`&`, `<`, `>`).
@external(javascript, "../../lui_ffi.mjs", "escape_html_text")
pub fn escape_text(raw: String) -> String

@target(erlang)
pub fn escape_text(raw: String) -> String {
  let bytes = bit_array.from_string(raw)
  case has_text_escape_byte(bytes) {
    False -> raw
    True ->
      escape_text_bytes(bytes, [])
      |> list.reverse
      |> bit_array.concat
      |> unwrap_utf8(raw)
  }
}

@target(javascript)
/// Escape HTML attribute value content (`&`, `"`, `<`, `>`).
@external(javascript, "../../lui_ffi.mjs", "escape_html_attr")
pub fn escape_attr(raw: String) -> String

@target(erlang)
pub fn escape_attr(raw: String) -> String {
  let bytes = bit_array.from_string(raw)
  case has_attr_escape_byte(bytes) {
    False -> raw
    True ->
      escape_attr_bytes(bytes, [])
      |> list.reverse
      |> bit_array.concat
      |> unwrap_utf8(raw)
  }
}

@target(javascript)
/// Return `True` when `(name, value)` is safe to emit on a managed `<link>` tag.
///
/// Rejects `rel`, `href`, `data-eui`, and `on*` event-handler attributes
/// ASCII case-insensitively, invalid HTML attribute names, and blocked HTML URLs.
@external(javascript, "../../lui_ffi.mjs", "allow_head_link_attr")
pub fn allow_head_link_attr(name: String, value: String) -> Bool

@target(erlang)
pub fn allow_head_link_attr(name: String, value: String) -> Bool {
  case attribute.valid_attribute_name(Html, name) {
    False -> False
    True -> {
      let lower = ffi.ascii_lower(name)
      case
        lower == "rel"
        || lower == "href"
        || lower == "data-eui"
        || string.starts_with(lower, "on")
      {
        True -> False
        False -> !blocked_url_attr(Html, name, value)
      }
    }
  }
}

/// Return `True` when `name` is a valid `data-*` attribute permitted on `<html>` or `<body>`.
pub fn allow_head_data_attr(name: String) -> Bool {
  attribute.valid_data_attribute(name)
}

@target(javascript)
/// Escape JSON text for safe inline embedding inside `<script>` tags
/// (`<`, U+2028, U+2029).
@external(javascript, "../../lui_ffi.mjs", "escape_json_for_script")
pub fn escape_script_json(json_str: String) -> String

@target(erlang)
pub fn escape_script_json(json_str: String) -> String {
  ffi.escape_json_for_script(json_str)
}

@target(erlang)
fn has_text_escape_byte(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b == 38 || b == 60 || b == 62 -> True
    <<_b:8, rest:bits>> -> has_text_escape_byte(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_text_bytes(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<38:8, rest:bits>> -> escape_text_bytes(rest, [<<"&amp;":utf8>>, ..acc])
    <<60:8, rest:bits>> -> escape_text_bytes(rest, [<<"&lt;":utf8>>, ..acc])
    <<62:8, rest:bits>> -> escape_text_bytes(rest, [<<"&gt;":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_text_bytes(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

@target(erlang)
fn has_attr_escape_byte(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> False
    <<b:8, _rest:bits>> if b == 38 || b == 34 || b == 60 || b == 62 -> True
    <<_b:8, rest:bits>> -> has_attr_escape_byte(rest)
    _ -> False
  }
}

@target(erlang)
fn escape_attr_bytes(bytes: BitArray, acc: List(BitArray)) -> List(BitArray) {
  case bytes {
    <<>> -> acc
    <<38:8, rest:bits>> -> escape_attr_bytes(rest, [<<"&amp;":utf8>>, ..acc])
    <<34:8, rest:bits>> -> escape_attr_bytes(rest, [<<"&quot;":utf8>>, ..acc])
    <<60:8, rest:bits>> -> escape_attr_bytes(rest, [<<"&lt;":utf8>>, ..acc])
    <<62:8, rest:bits>> -> escape_attr_bytes(rest, [<<"&gt;":utf8>>, ..acc])
    <<b:8, rest:bits>> -> escape_attr_bytes(rest, [<<b:8>>, ..acc])
    _ -> acc
  }
}

@target(erlang)
fn unwrap_utf8(bytes: BitArray, fallback: String) -> String {
  case bit_array.to_string(bytes) {
    Ok(s) -> s
    Error(_) -> fallback
  }
}
