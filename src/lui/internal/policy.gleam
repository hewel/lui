//// Single host-neutral policy source for direct events, HTML boolean attributes,
//// controlled properties, namespace-aware URL sanitization, HTML/script escaping,
//// and head attribute sanitization.

import lui/internal/attribute.{type Namespace}
import lui/internal/ffi

/// Return `True` for the 12 non-bubbling / element-local events attached directly
/// on the target element rather than delegated on the root container.
@external(javascript, "../../lui_ffi.mjs", "is_direct_event")
pub fn is_direct_event(name: String) -> Bool

/// Return `True` for the 23 standard HTML boolean presence attributes
/// (ASCII case-insensitive).
@external(javascript, "../../lui_ffi.mjs", "is_html_boolean_attr")
pub fn is_html_boolean_attr(name: String) -> Bool

/// Return `True` for the 5 controlled HTML properties tracked by hosts
/// (`value`, `checked`, `selected`, `open`, `popoverOpen`).
@external(javascript, "../../lui_ffi.mjs", "is_controlled_prop")
pub fn is_controlled_prop(name: String) -> Bool

/// Return `True` when `(ns, name)` is a URL-bearing attribute in `ns` whose
/// `value` carries a blocked scheme (`javascript:`, `vbscript:`).
pub fn blocked_url_attr(ns: Namespace, name: String, value: String) -> Bool {
  attribute.url_attribute(ns, name) && ffi.is_blocked_url(value)
}

/// Escape HTML text node content (`&`, `<`, `>`).
@external(javascript, "../../lui_ffi.mjs", "escape_html_text")
pub fn escape_text(raw: String) -> String

/// Escape HTML attribute value content (`&`, `"`, `<`, `>`).
@external(javascript, "../../lui_ffi.mjs", "escape_html_attr")
pub fn escape_attr(raw: String) -> String

/// Return `True` when `(name, value)` is safe to emit on a managed `<link>` tag.
///
/// Rejects `rel`, `href`, `data-eui`, and `on*` event-handler attributes
/// ASCII case-insensitively, invalid HTML attribute names, and blocked HTML URLs.
@external(javascript, "../../lui_ffi.mjs", "allow_head_link_attr")
pub fn allow_head_link_attr(name: String, value: String) -> Bool

/// Return `True` when `name` is a valid `data-*` attribute permitted on `<html>` or `<body>`.
pub fn allow_head_data_attr(name: String) -> Bool {
  attribute.valid_data_attribute(name)
}

/// Escape JSON text for safe inline embedding inside `<script>` tags
/// (`<`, U+2028, U+2029).
@external(javascript, "../../lui_ffi.mjs", "escape_json_for_script")
pub fn escape_script_json(json_str: String) -> String
