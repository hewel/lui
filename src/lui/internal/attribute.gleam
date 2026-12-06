/// Element namespace distinguishing HTML and SVG validation and serialization rules.
pub type Namespace {
  Html
  Svg
}

fn is_svg(ns: Namespace) -> Bool {
  case ns {
    Html -> False
    Svg -> True
  }
}

@external(javascript, "../../lui_ffi.mjs", "valid_tag_name_js")
fn valid_tag_name_js(svg: Bool, name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "valid_attribute_name_js")
fn valid_attribute_name_js(svg: Bool, name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "url_attribute_js")
fn url_attribute_js(svg: Bool, name: String) -> Bool

/// Validate an HTML or SVG element tag name.
///
/// Rejects empty strings, leading non-ASCII letters, whitespace, control characters,
/// HTML delimiters, colons, and Unicode non-characters.
pub fn valid_tag_name(namespace: Namespace, name: String) -> Bool {
  valid_tag_name_js(is_svg(namespace), name)
}

/// Validate an HTML or SVG attribute name.
///
/// Rejects empty strings, ASCII/C1 control characters, whitespace, HTML delimiters
/// (`"`, `'`, `<`, `>`, `/`, `=`, `` ` ``), and Unicode non-characters. Supports
/// namespaced SVG attributes such as `xlink:href` and `xml:lang`.
pub fn valid_attribute_name(namespace: Namespace, name: String) -> Bool {
  valid_attribute_name_js(is_svg(namespace), name)
}

/// Validate a CSS inline style property name (standard properties or `--*` custom properties).
///
/// Rejects empty strings, whitespace, control characters, quotes, `;`, `:`, and delimiters.
@external(javascript, "../../lui_ffi.mjs", "valid_style_name_js")
pub fn valid_style_name(name: String) -> Bool

/// Validate a complete `data-*` attribute name.
///
/// Requires a non-empty valid suffix after `data-` and rejects the framework-reserved
/// `data-eui` attribute ASCII case-insensitively.
@external(javascript, "../../lui_ffi.mjs", "valid_data_attribute_js")
pub fn valid_data_attribute(name: String) -> Bool

/// Classify whether an attribute name carries a URL that must be checked against
/// blocked schemes (`javascript:`, `vbscript:`) using ASCII case-folding.
pub fn url_attribute(namespace: Namespace, name: String) -> Bool {
  url_attribute_js(is_svg(namespace), name)
}
