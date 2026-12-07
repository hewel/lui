/// Canonical CSS value formatters shared across `s`, `c`, `fold`, and `planner`.
import gleam/float
import gleam/int
import gleam/string

pub fn fmt_float(n: Float) -> String {
  case n == 0.0 {
    True -> "0"
    False -> {
      let raw = float.to_string(n)
      let trimmed = case string.ends_with(raw, ".0") {
        True -> string.drop_end(raw, 2)
        False -> raw
      }
      string.replace(trimmed, ".0e", "e")
    }
  }
}

pub fn fmt_space(n: Int) -> String {
  case n {
    0 -> "0"
    _ -> {
      let #(sign, abs_n) = case n < 0 {
        True -> #("-", -n)
        False -> #("", n)
      }
      let whole = abs_n / 4
      let suffix = case abs_n % 4 {
        0 -> "rem"
        1 -> ".25rem"
        2 -> ".5rem"
        _ -> ".75rem"
      }
      sign <> int.to_string(whole) <> suffix
    }
  }
}

pub fn fmt_px(n: Int) -> String {
  case n {
    0 -> "0"
    _ -> int.to_string(n) <> "px"
  }
}

pub fn fmt_rem(n: Float) -> String {
  case n == 0.0 {
    True -> "0"
    False -> fmt_float(n) <> "rem"
  }
}

pub fn fmt_pct(n: Float) -> String {
  fmt_float(n) <> "%"
}

pub fn fmt_frac(num: Int, den: Int) -> String {
  case den <= 0 {
    True -> "0%"
    False -> {
      let pct = int.to_float(num) *. 100.0 /. int.to_float(den)
      fmt_float(pct) <> "%"
    }
  }
}

pub fn fmt_opacity(n: Int) -> String {
  let clamped = case n < 0 {
    True -> 0
    False ->
      case n > 100 {
        True -> 100
        False -> n
      }
  }
  case clamped {
    0 -> "0"
    100 -> "1"
    _ ->
      case clamped < 10 {
        True -> "0.0" <> int.to_string(clamped)
        False ->
          case clamped % 10 == 0 {
            True -> "0." <> int.to_string(clamped / 10)
            False -> "0." <> int.to_string(clamped)
          }
      }
  }
}

pub fn fmt_grid(n: Int) -> String {
  "repeat(" <> int.to_string(n) <> ", minmax(0, 1fr))"
}

pub fn fmt_span(n: Int) -> String {
  "span " <> int.to_string(n) <> " / span " <> int.to_string(n)
}

pub fn fmt_content(text: String) -> String {
  "\"" <> text <> "\""
}

pub fn fmt_color_alpha(color_css: String, pct: Int) -> String {
  let clamped = case pct < 0 {
    True -> 0
    False ->
      case pct > 100 {
        True -> 100
        False -> pct
      }
  }
  "color-mix(in oklab, "
  <> color_css
  <> " "
  <> int.to_string(clamped)
  <> "%, transparent)"
}

pub fn fmt_oklch(l: Float, ch: Float, h: Float) -> String {
  "oklch(" <> fmt_float(l) <> " " <> fmt_float(ch) <> " " <> fmt_float(h) <> ")"
}

pub fn normalize_var_name(name: String) -> String {
  case name {
    "--" <> _ -> name
    _ -> "--" <> name
  }
}
