//// Pure namespace and canonical component-path leaf helpers shared by `kernel`,
//// `runtime`, `server`, `browser_host`, `dom_adoption`, and testing harnesses.

import gleam/string
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/ffi

@target(javascript)
/// Return `True` when two element namespaces are identical (`Html`/`Html` or `Svg`/`Svg`).
pub fn same_namespace(a: Namespace, b: Namespace) -> Bool {
  ffi.identical(a, b)
}

@target(erlang)
pub fn same_namespace(a: Namespace, b: Namespace) -> Bool {
  a == b
}

/// Resolve the namespace of an element `tag` rendered inside `parent_ns`.
pub fn resolve_element_namespace(
  parent_ns: Namespace,
  tag: String,
) -> Namespace {
  case parent_ns {
    Svg -> Svg
    Html ->
      case tag == "svg" || ffi.is_svg_tag(tag) {
        True -> Svg
        False -> Html
      }
  }
}

/// Resolve the namespace inherited by children of an element `(el_ns, tag)`.
pub fn child_namespace_for(el_ns: Namespace, tag: String) -> Namespace {
  case el_ns {
    Svg ->
      case tag == "foreignObject" {
        True -> Html
        False -> Svg
      }
    Html -> Html
  }
}

/// Return `True` when `(ns, tag)` identifies an HTML custom element (`*-*`).
pub fn is_html_custom_element(ns: Namespace, tag: String) -> Bool {
  case ns {
    Html -> string.contains(tag, "-")
    Svg -> False
  }
}

/// Escape a canonical component-path segment (`\`, `/`, `[`, `]`).
pub fn escape_segment(segment: String) -> String {
  ffi.escape_path_segment(segment)
}

/// Format a canonical component-path child segment (`name[key]`) with escaping.
pub fn child_segment(name: String, key: String) -> String {
  ffi.escape_path_segment(name) <> "[" <> ffi.escape_path_segment(key) <> "]"
}

/// Format the canonical path prefix for a named slot rendered inside `receiver_path`.
pub fn slot_path_prefix(receiver_path: String, slot_name: String) -> String {
  receiver_path <> "/[" <> ffi.escape_path_segment(slot_name) <> "]"
}
