import gleam/string

/// Element namespace distinguishing HTML and SVG validation and serialization rules.
pub type Namespace {
  Html
  Svg
}

/// Validate an HTML or SVG element tag name.
///
/// Rejects empty strings, leading non-ASCII letters, whitespace, control characters,
/// HTML delimiters, colons, and Unicode non-characters.
pub fn valid_tag_name(namespace: Namespace, name: String) -> Bool {
  case string.to_utf_codepoints(name) {
    [] -> False
    [first, ..rest] -> {
      let first_cp = string.utf_codepoint_to_int(first)
      case is_ascii_alpha(first_cp) {
        False -> False
        True ->
          case namespace {
            Html -> valid_html_tag_rest(rest)
            Svg -> valid_svg_tag_rest(rest)
          }
      }
    }
  }
}

/// Validate an HTML or SVG attribute name.
///
/// Rejects empty strings, ASCII/C1 control characters, whitespace, HTML delimiters
/// (`"`, `'`, `<`, `>`, `/`, `=`, `` ` ``), and Unicode non-characters. Supports
/// namespaced SVG attributes such as `xlink:href` and `xml:lang`.
pub fn valid_attribute_name(namespace: Namespace, name: String) -> Bool {
  case ascii_lowercase(name) == "data-eui" {
    True -> False
    False ->
      case string.to_utf_codepoints(name) {
        [] -> False
        codepoints ->
          case namespace {
            Html -> valid_html_attr_codepoints(codepoints, True, False)
            Svg -> valid_svg_attr_codepoints(codepoints, True, False, False)
          }
      }
  }
}

/// Validate a CSS inline style property name (standard properties or `--*` custom properties).
///
/// Rejects empty strings, whitespace, control characters, quotes, `;`, `:`, and delimiters.
pub fn valid_style_name(name: String) -> Bool {
  case string.starts_with(name, "--") {
    True ->
      case string.to_utf_codepoints(string.drop_start(name, 2)) {
        [] -> False
        rest -> valid_custom_style_rest(rest)
      }
    False ->
      case string.to_utf_codepoints(name) {
        [] -> False
        [first, ..rest] -> {
          let cp = string.utf_codepoint_to_int(first)
          case is_ascii_alpha(cp) {
            True -> valid_standard_style_rest(rest)
            False ->
              case cp == 45 {
                // Vendor-prefixed CSS property like `-webkit-transform`
                True ->
                  case rest {
                    [] -> False
                    [second, ..tail] ->
                      is_ascii_alpha(string.utf_codepoint_to_int(second))
                      && valid_standard_style_rest(tail)
                  }
                False -> False
              }
          }
        }
      }
  }
}

/// Validate a complete `data-*` attribute name.
///
/// Requires a non-empty valid suffix after `data-` and rejects the framework-reserved
/// `data-eui` attribute ASCII case-insensitively.
pub fn valid_data_attribute(name: String) -> Bool {
  let lower = ascii_lowercase(name)
  string.starts_with(lower, "data-")
  && string.length(name) > 5
  && lower != "data-eui"
  && valid_attribute_name(Html, name)
}

/// Classify whether an attribute name carries a URL that must be checked against
/// blocked schemes (`javascript:`, `vbscript:`) using ASCII case-folding.
pub fn url_attribute(namespace: Namespace, name: String) -> Bool {
  let size = string.code_unit_size(name)
  case size < 2 || size > 10 {
    True -> False
    False -> {
      let lower = ascii_lowercase(name)
      case namespace {
        Html ->
          case lower {
            "href" | "src" | "action" | "formaction" | "xlink:href" | "data" ->
              True
            _ -> False
          }
        Svg ->
          case lower {
            "href"
            | "src"
            | "action"
            | "formaction"
            | "xlink:href"
            | "data"
            | "to"
            | "from"
            | "by"
            | "values" -> True
            _ -> False
          }
      }
    }
  }
}

// --- Internal Codepoint & ASCII Helpers ---

fn is_ascii_alpha(cp: Int) -> Bool {
  { cp >= 65 && cp <= 90 } || { cp >= 97 && cp <= 122 }
}

fn is_ascii_digit(cp: Int) -> Bool {
  cp >= 48 && cp <= 57
}

fn is_non_character(cp: Int) -> Bool {
  { cp >= 0xfdd0 && cp <= 0xfdef }
  || {
    let low = cp % 0x10000
    low == 0xfffe || low == 0xffff
  }
}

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

fn valid_html_tag_rest(codepoints: List(UtfCodepoint)) -> Bool {
  case codepoints {
    [] -> True
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      let ok =
        is_ascii_alpha(cp)
        || is_ascii_digit(cp)
        || cp == 45
        || cp == 46
        || cp == 95
        || is_pcen_unicode(cp)
      case ok {
        True -> valid_html_tag_rest(rest)
        False -> False
      }
    }
  }
}

fn valid_svg_tag_rest(codepoints: List(UtfCodepoint)) -> Bool {
  case codepoints {
    [] -> True
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      let ok = is_ascii_alpha(cp) || is_ascii_digit(cp) || cp == 45
      case ok {
        True -> valid_svg_tag_rest(rest)
        False -> False
      }
    }
  }
}

fn is_forbidden_attr_cp(cp: Int) -> Bool {
  cp <= 0x20
  || cp == 0x22
  || cp == 0x27
  || cp == 0x2f
  || cp == 0x3c
  || cp == 0x3d
  || cp == 0x3e
  || cp == 0x60
  || { cp >= 0x7f && cp <= 0x9f }
  || cp == 0x2028
  || cp == 0x2029
  || is_non_character(cp)
}

fn valid_html_attr_codepoints(
  codepoints: List(UtfCodepoint),
  is_first: Bool,
  prev_was_colon: Bool,
) -> Bool {
  case codepoints {
    [] -> !prev_was_colon
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      case is_forbidden_attr_cp(cp) {
        True -> False
        False ->
          case cp == 58 {
            True ->
              case is_first || prev_was_colon {
                True -> False
                False -> valid_html_attr_codepoints(rest, False, True)
              }
            False -> valid_html_attr_codepoints(rest, False, False)
          }
      }
    }
  }
}

fn valid_svg_attr_codepoints(
  codepoints: List(UtfCodepoint),
  expect_segment_start: Bool,
  seen_colon: Bool,
  prev_was_colon: Bool,
) -> Bool {
  case codepoints {
    [] -> !prev_was_colon
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      case is_forbidden_attr_cp(cp) {
        True -> False
        False ->
          case cp == 58 {
            True ->
              case expect_segment_start || seen_colon {
                True -> False
                False -> valid_svg_attr_codepoints(rest, True, True, True)
              }
            False ->
              case expect_segment_start {
                True ->
                  case is_ascii_alpha(cp) || cp == 95 {
                    True ->
                      valid_svg_attr_codepoints(rest, False, seen_colon, False)
                    False -> False
                  }
                False ->
                  valid_svg_attr_codepoints(rest, False, seen_colon, False)
              }
          }
      }
    }
  }
}

fn valid_standard_style_rest(codepoints: List(UtfCodepoint)) -> Bool {
  case codepoints {
    [] -> True
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      case is_ascii_alpha(cp) || is_ascii_digit(cp) || cp == 45 {
        True -> valid_standard_style_rest(rest)
        False -> False
      }
    }
  }
}

fn valid_custom_style_rest(codepoints: List(UtfCodepoint)) -> Bool {
  case codepoints {
    [] -> True
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      let forbidden =
        cp <= 0x20
        || cp == 0x22
        || cp == 0x27
        || cp == 0x28
        || cp == 0x29
        || cp == 0x2f
        || cp == 0x3a
        || cp == 0x3b
        || cp == 0x3c
        || cp == 0x3e
        || cp == 0x5c
        || cp == 0x7b
        || cp == 0x7d
        || { cp >= 0x7f && cp <= 0x9f }
        || cp == 0x2028
        || cp == 0x2029
        || is_non_character(cp)
      case forbidden {
        True -> False
        False -> valid_custom_style_rest(rest)
      }
    }
  }
}

fn ascii_lowercase(input: String) -> String {
  let codepoints = string.to_utf_codepoints(input)
  case has_ascii_uppercase(codepoints) {
    False -> input
    True ->
      codepoints
      |> fold_ascii_lower([])
      |> string.from_utf_codepoints
  }
}

fn has_ascii_uppercase(codepoints: List(UtfCodepoint)) -> Bool {
  case codepoints {
    [] -> False
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      case cp >= 65 && cp <= 90 {
        True -> True
        False -> has_ascii_uppercase(rest)
      }
    }
  }
}

fn fold_ascii_lower(
  codepoints: List(UtfCodepoint),
  acc_rev: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  case codepoints {
    [] -> reverse_codepoints(acc_rev, [])
    [first, ..rest] -> {
      let cp = string.utf_codepoint_to_int(first)
      let mapped = case cp >= 65 && cp <= 90 {
        True ->
          case string.utf_codepoint(cp + 32) {
            Ok(lower_cp) -> lower_cp
            Error(Nil) -> first
          }
        False -> first
      }
      fold_ascii_lower(rest, [mapped, ..acc_rev])
    }
  }
}

fn reverse_codepoints(
  items: List(UtfCodepoint),
  acc: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  case items {
    [] -> acc
    [first, ..rest] -> reverse_codepoints(rest, [first, ..acc])
  }
}
