@target(erlang)
import gleam/bit_array
@target(erlang)
import gleam/int
@target(erlang)
import gleam/string
@target(erlang)
import lui/internal/ffi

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

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "valid_tag_name_js")
fn valid_tag_name_js(svg: Bool, name: String) -> Bool

@target(erlang)
fn valid_tag_name_js(svg: Bool, name: String) -> Bool {
  case bit_array.from_string(name) {
    <<first:8, rest:bits>> ->
      case is_ascii_alpha(first) {
        False -> False
        True ->
          case svg {
            True -> valid_svg_tag_rest(rest)
            False -> valid_html_tag_rest(rest)
          }
      }
    _ -> False
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "valid_attribute_name_js")
fn valid_attribute_name_js(svg: Bool, name: String) -> Bool

@target(erlang)
fn valid_attribute_name_js(svg: Bool, name: String) -> Bool {
  let bytes = bit_array.from_string(name)
  case bytes {
    <<>> -> False
    _ ->
      case ffi.ascii_lower(name) == "data-eui" {
        True -> False
        False ->
          case svg {
            False -> valid_html_attr_loop(bytes, True, False)
            True -> valid_svg_attr_loop(bytes, True, False)
          }
      }
  }
}

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "url_attribute_js")
fn url_attribute_js(svg: Bool, name: String) -> Bool

@target(erlang)
fn url_attribute_js(svg: Bool, name: String) -> Bool {
  case ffi.ascii_lower(name) {
    "src" | "href" | "data" | "action" | "formaction" | "xlink:href" -> True
    "to" | "by" | "from" | "values" -> svg
    _ -> False
  }
}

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

@target(javascript)
/// Validate a CSS inline style property name (standard properties or `--*` custom properties).
///
/// Rejects empty strings, whitespace, control characters, quotes, `;`, `:`, and delimiters.
@external(javascript, "../../lui_ffi.mjs", "valid_style_name_js")
pub fn valid_style_name(name: String) -> Bool

@target(erlang)
pub fn valid_style_name(name: String) -> Bool {
  case bit_array.from_string(name) {
    <<45:8, 45:8, first:8, rest:bits>> ->
      valid_custom_style(<<first:8, rest:bits>>)
    <<45:8, 45:8>> -> False
    <<45:8, first:8, rest:bits>> ->
      is_ascii_alpha(first) && valid_std_style_rest(rest)
    <<first:8, rest:bits>> ->
      is_ascii_alpha(first) && valid_std_style_rest(rest)
    _ -> False
  }
}

@target(javascript)
/// Validate a complete `data-*` attribute name.
///
/// Requires a non-empty valid suffix after `data-` and rejects the framework-reserved
/// `data-eui` attribute ASCII case-insensitively.
@external(javascript, "../../lui_ffi.mjs", "valid_data_attribute_js")
pub fn valid_data_attribute(name: String) -> Bool

@target(erlang)
pub fn valid_data_attribute(name: String) -> Bool {
  case bit_array.from_string(name) {
    <<b0:8, b1:8, b2:8, b3:8, 45:8, _first:8, _rest:bits>> ->
      int.bitwise_or(b0, 32) == 100
      && int.bitwise_or(b1, 32) == 97
      && int.bitwise_or(b2, 32) == 116
      && int.bitwise_or(b3, 32) == 97
      && valid_attribute_name_js(False, name)
    _ -> False
  }
}

/// Classify whether an attribute name carries a URL that must be checked against
/// blocked schemes (`javascript:`, `vbscript:`) using ASCII case-folding.
pub fn url_attribute(namespace: Namespace, name: String) -> Bool {
  url_attribute_js(is_svg(namespace), name)
}

// --- Erlang Validation Helpers ---

@target(erlang)
fn is_ascii_alpha(c: Int) -> Bool {
  { c >= 97 && c <= 122 } || { c >= 65 && c <= 90 }
}

@target(erlang)
fn is_ascii_digit(c: Int) -> Bool {
  c >= 48 && c <= 57
}

@target(erlang)
fn is_non_character(cp: Int) -> Bool {
  { cp >= 0xfdd0 && cp <= 0xfdef } || int.bitwise_and(cp, 0xffff) >= 0xfffe
}

@target(erlang)
fn is_pcen_unicode(cp: Int) -> Bool {
  cp == 0xb7
  || { cp >= 0xc0 && cp <= 0xd6 }
  || { cp >= 0xd8 && cp <= 0xf6 }
  || { cp >= 0xf8 && cp <= 0x37d }
  || { cp >= 0x37f && cp <= 0x1fff }
  || cp == 0x200c
  || cp == 0x200d
  || cp == 0x203f
  || cp == 0x2040
  || { cp >= 0x2070 && cp <= 0x218f }
  || { cp >= 0x2c00 && cp <= 0x2fef }
  || { cp >= 0x3001 && cp <= 0xd7ff }
  || { cp >= 0xf900 && cp <= 0xfdcf }
  || { cp >= 0xfdf0 && cp <= 0xfffd }
  || { cp >= 0x10000 && cp <= 0xeffff && !is_non_character(cp) }
}

@target(erlang)
fn is_forbidden_attr_ascii(c: Int) -> Bool {
  c <= 0x20
  || c == 0x22
  || c == 0x27
  || c == 0x2f
  || c == 0x3c
  || c == 0x3d
  || c == 0x3e
  || c == 0x60
  || c == 0x7f
}

@target(erlang)
fn is_forbidden_attr_non_ascii(cp: Int) -> Bool {
  cp <= 0x9f || cp == 0x2028 || cp == 0x2029 || is_non_character(cp)
}

@target(erlang)
fn valid_svg_tag_rest(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<b:8, rest:bits>> ->
      case is_ascii_alpha(b) || is_ascii_digit(b) || b == 45 {
        True -> valid_svg_tag_rest(rest)
        False -> False
      }
    _ -> False
  }
}

@target(erlang)
fn valid_html_tag_rest(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<b:8, rest:bits>> if b < 0x80 ->
      case
        is_ascii_alpha(b) || is_ascii_digit(b) || b == 45 || b == 46 || b == 95
      {
        True -> valid_html_tag_rest(rest)
        False -> False
      }
    <<cp:utf8_codepoint, rest:bits>> ->
      case is_pcen_unicode(string.utf_codepoint_to_int(cp)) {
        True -> valid_html_tag_rest(rest)
        False -> False
      }
    _ -> False
  }
}

@target(erlang)
fn valid_html_attr_loop(
  bytes: BitArray,
  at_start: Bool,
  prev_was_colon: Bool,
) -> Bool {
  case bytes {
    <<>> -> !prev_was_colon
    <<b:8, rest:bits>> if b < 0x80 ->
      case { b >= 97 && b <= 122 } || b == 45 {
        True -> valid_html_attr_loop(rest, False, False)
        False ->
          case is_forbidden_attr_ascii(b) {
            True -> False
            False ->
              case b == 58 {
                True ->
                  case at_start || prev_was_colon {
                    True -> False
                    False -> valid_html_attr_loop(rest, False, True)
                  }
                False -> valid_html_attr_loop(rest, False, False)
              }
          }
      }
    <<cp:utf8_codepoint, rest:bits>> ->
      case is_forbidden_attr_non_ascii(string.utf_codepoint_to_int(cp)) {
        True -> False
        False -> valid_html_attr_loop(rest, False, False)
      }
    _ -> False
  }
}

@target(erlang)
fn valid_svg_attr_loop(
  bytes: BitArray,
  expect_segment_start: Bool,
  seen_colon: Bool,
) -> Bool {
  case bytes {
    <<>> -> !expect_segment_start
    <<b:8, rest:bits>> if b < 0x80 ->
      case is_forbidden_attr_ascii(b) {
        True -> False
        False ->
          case b == 58 {
            True ->
              case expect_segment_start || seen_colon {
                True -> False
                False -> valid_svg_attr_loop(rest, True, True)
              }
            False ->
              case expect_segment_start {
                True ->
                  case is_ascii_alpha(b) || b == 95 {
                    True -> valid_svg_attr_loop(rest, False, seen_colon)
                    False -> False
                  }
                False -> valid_svg_attr_loop(rest, False, seen_colon)
              }
          }
      }
    <<cp:utf8_codepoint, rest:bits>> ->
      case expect_segment_start {
        True -> False
        False ->
          case is_forbidden_attr_non_ascii(string.utf_codepoint_to_int(cp)) {
            True -> False
            False -> valid_svg_attr_loop(rest, False, seen_colon)
          }
      }
    _ -> False
  }
}

@target(erlang)
fn valid_std_style_rest(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<b:8, rest:bits>> ->
      case is_ascii_alpha(b) || is_ascii_digit(b) || b == 45 {
        True -> valid_std_style_rest(rest)
        False -> False
      }
    _ -> False
  }
}

@target(erlang)
fn valid_custom_style(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<c:8, rest:bits>> if c < 0x80 ->
      case
        c <= 0x20
        || c == 0x22
        || c == 0x27
        || c == 0x28
        || c == 0x29
        || c == 0x2f
        || c == 0x3a
        || c == 0x3b
        || c == 0x3c
        || c == 0x3e
        || c == 0x5c
        || c == 0x7b
        || c == 0x7d
        || c == 0x7f
      {
        True -> False
        False -> valid_custom_style(rest)
      }
    <<cp:utf8_codepoint, rest:bits>> -> {
      let code = string.utf_codepoint_to_int(cp)
      case
        code <= 0x9f
        || code == 0x2028
        || code == 0x2029
        || is_non_character(code)
      {
        True -> False
        False -> valid_custom_style(rest)
      }
    }
    _ -> False
  }
}
