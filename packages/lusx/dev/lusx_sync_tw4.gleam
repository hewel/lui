import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/io
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

@external(javascript, "./lusx_tool_ffi.mjs", "read_file")
fn read_file(path: String) -> Result(String, String)

@external(javascript, "./lusx_tool_ffi.mjs", "write_file")
fn write_file(path: String, content: String) -> Result(Nil, String)

@external(javascript, "./lusx_tool_ffi.mjs", "file_exists")
fn file_exists(path: String) -> Bool

@external(javascript, "./lusx_tool_ffi.mjs", "cli_args")
fn cli_args() -> List(String)

@external(javascript, "./lusx_tool_ffi.mjs", "exit_code")
fn exit_code(code: Int) -> Nil

@external(javascript, "./lusx_tool_ffi.mjs", "print_err")
fn print_err(msg: String) -> Nil

@external(javascript, "./lusx_tool_ffi.mjs", "sha256_hex")
pub fn sha256_hex(content: String) -> String

const upstream_css_path = "spec/upstream/tailwind-v4-theme.css"

const upstream_meta_path = "spec/upstream/tailwind-v4-theme.meta.json"

const out_tokens_path = "spec/tailwind-tokens.json"

// ---------------------------------------------------------------------------
// Upstream Meta Verification
// ---------------------------------------------------------------------------

pub type UpstreamMeta {
  UpstreamMeta(
    package: String,
    version: String,
    source: String,
    license: String,
    sha256: String,
  )
}

fn upstream_meta_decoder() -> decode.Decoder(UpstreamMeta) {
  use package <- decode.field("package", decode.string)
  use version <- decode.field("version", decode.string)
  use source <- decode.field("source", decode.string)
  use license <- decode.field("license", decode.string)
  use sha256 <- decode.field("sha256", decode.string)
  decode.success(UpstreamMeta(package:, version:, source:, license:, sha256:))
}

fn is_hex_char(c: String) -> Bool {
  case c {
    "0"
    | "1"
    | "2"
    | "3"
    | "4"
    | "5"
    | "6"
    | "7"
    | "8"
    | "9"
    | "a"
    | "b"
    | "c"
    | "d"
    | "e"
    | "f" -> True
    _ -> False
  }
}

fn is_valid_sha256_hex(s: String) -> Bool {
  string.length(s) == 64 && list.all(string.to_graphemes(s), is_hex_char)
}

pub fn verify_upstream_snapshot(
  meta_src: String,
  css_src: String,
) -> Result(UpstreamMeta, String) {
  use meta <- result.try(
    json.parse(meta_src, upstream_meta_decoder())
    |> result.map_error(fn(_) { "Failed to parse tailwind-v4-theme.meta.json" }),
  )
  use _ <- result.try(
    case
      meta.package == "tailwindcss" && meta.version != "" && meta.license != ""
    {
      True -> Ok(Nil)
      False ->
        Error("Invalid package/version/license in tailwind-v4-theme.meta.json")
    },
  )
  use _ <- result.try(case is_valid_sha256_hex(meta.sha256) {
    True -> Ok(Nil)
    False ->
      Error(
        "Invalid sha256 format in tailwind-v4-theme.meta.json: expected 64 lowercase hex chars",
      )
  })
  let actual = sha256_hex(css_src)
  case actual == meta.sha256 {
    True -> Ok(meta)
    False ->
      Error(
        "Upstream theme.css SHA-256 mismatch: expected "
        <> meta.sha256
        <> ", got "
        <> actual,
      )
  }
}

// ---------------------------------------------------------------------------
// Pure Gleam `@theme` CSS Parser
// ---------------------------------------------------------------------------

type CommentState {
  CommentNormal(escaped: Bool)
  CommentString(quote: String, escaped: Bool)
  CommentBody
}

pub fn strip_css_comments(css: String) -> Result(String, String) {
  strip_comments_loop(string.to_graphemes(css), CommentNormal(False), [])
}

fn strip_comments_loop(
  chars: List(String),
  state: CommentState,
  acc: List(String),
) -> Result(String, String) {
  case state, chars {
    CommentNormal(False), [] -> Ok(string.concat(list.reverse(acc)))
    CommentNormal(True), [] -> Error("Trailing unescaped backslash '\\'")
    CommentBody, [] -> Error("Unclosed CSS comment '/*'")
    CommentString(_, _), [] -> Error("Unclosed CSS string literal")

    CommentNormal(True), [ch, ..rest] ->
      strip_comments_loop(rest, CommentNormal(False), [ch, ..acc])
    CommentNormal(False), ["\\", ..rest] ->
      strip_comments_loop(rest, CommentNormal(True), ["\\", ..acc])
    CommentNormal(False), ["/", "*", ..rest] ->
      strip_comments_loop(rest, CommentBody, acc)
    CommentNormal(False), ["\"", ..rest] ->
      strip_comments_loop(rest, CommentString("\"", False), ["\"", ..acc])
    CommentNormal(False), ["'", ..rest] ->
      strip_comments_loop(rest, CommentString("'", False), ["'", ..acc])
    CommentNormal(False), [ch, ..rest] ->
      strip_comments_loop(rest, CommentNormal(False), [ch, ..acc])

    CommentBody, ["*", "/", ..rest] ->
      strip_comments_loop(rest, CommentNormal(False), [" ", ..acc])
    CommentBody, [_, ..rest] -> strip_comments_loop(rest, CommentBody, acc)

    CommentString(q, True), [ch, ..rest] ->
      strip_comments_loop(rest, CommentString(q, False), [ch, ..acc])
    CommentString(q, False), ["\\", ..rest] ->
      strip_comments_loop(rest, CommentString(q, True), ["\\", ..acc])
    CommentString(q, False), [ch, ..rest] if ch == q ->
      strip_comments_loop(rest, CommentNormal(False), [ch, ..acc])
    CommentString(q, False), [ch, ..rest] ->
      strip_comments_loop(rest, CommentString(q, False), [ch, ..acc])
  }
}

fn is_ws(ch: String) -> Bool {
  case ch {
    " " | "\t" | "\n" | "\r" -> True
    _ -> False
  }
}

fn trim_unescaped(raw: String) -> String {
  let chars = string.to_graphemes(string.trim_start(raw))
  let keep = trim_keep_len(chars, None, False, 0, 0)
  string.concat(list.take(chars, keep))
}

fn trim_keep_len(
  chars: List(String),
  quote: Option(String),
  escaped: Bool,
  idx: Int,
  keep: Int,
) -> Int {
  case quote, chars {
    _, [] -> keep
    Some(q), [ch, ..rest] -> {
      let next_idx = idx + 1
      case escaped {
        True -> trim_keep_len(rest, Some(q), False, next_idx, next_idx)
        False ->
          case ch {
            "\\" -> trim_keep_len(rest, Some(q), True, next_idx, next_idx)
            _ if ch == q -> trim_keep_len(rest, None, False, next_idx, next_idx)
            _ -> trim_keep_len(rest, Some(q), False, next_idx, next_idx)
          }
      }
    }
    None, [ch, ..rest] -> {
      let next_idx = idx + 1
      case escaped {
        True -> trim_keep_len(rest, None, False, next_idx, next_idx)
        False ->
          case ch {
            "\\" -> trim_keep_len(rest, None, True, next_idx, next_idx)
            "\"" | "'" ->
              trim_keep_len(rest, Some(ch), False, next_idx, next_idx)
            _ ->
              case is_ws(ch) {
                True -> trim_keep_len(rest, None, False, next_idx, keep)
                False -> trim_keep_len(rest, None, False, next_idx, next_idx)
              }
          }
      }
    }
  }
}

/// Normalize unquoted CSS whitespace to single spaces while preserving
/// quoted strings and backslash-escaped characters (including `\ `) verbatim.
pub fn normalize_css_value(raw: String) -> String {
  normalize_val_loop(string.to_graphemes(raw), None, False, False, [])
  |> trim_unescaped
}

fn normalize_val_loop(
  chars: List(String),
  quote: Option(String),
  escaped: Bool,
  prev_ws: Bool,
  acc: List(String),
) -> String {
  case quote, chars {
    _, [] -> string.concat(list.reverse(acc))
    Some(q), [ch, ..rest] ->
      case escaped {
        True -> normalize_val_loop(rest, Some(q), False, False, [ch, ..acc])
        False ->
          case ch {
            "\\" -> normalize_val_loop(rest, Some(q), True, False, [ch, ..acc])
            _ if ch == q ->
              normalize_val_loop(rest, None, False, False, [ch, ..acc])
            _ -> normalize_val_loop(rest, Some(q), False, False, [ch, ..acc])
          }
      }
    None, [ch, ..rest] ->
      case escaped {
        True -> normalize_val_loop(rest, None, False, False, [ch, ..acc])
        False ->
          case ch {
            "\\" -> normalize_val_loop(rest, None, True, False, [ch, ..acc])
            "\"" | "'" ->
              normalize_val_loop(rest, Some(ch), False, False, [ch, ..acc])
            _ ->
              case is_ws(ch) {
                True ->
                  case prev_ws {
                    True -> normalize_val_loop(rest, None, False, True, acc)
                    False ->
                      normalize_val_loop(rest, None, False, True, [" ", ..acc])
                  }
                False ->
                  normalize_val_loop(rest, None, False, False, [ch, ..acc])
              }
          }
      }
  }
}

fn is_selected_theme_prelude(prelude: String) -> Bool {
  let norm = normalize_css_value(prelude)
  norm == "@theme" || norm == "@theme default"
}

fn is_accepted_theme_var(name: String) -> Bool {
  case
    string.starts_with(name, "--")
    && !string.starts_with(name, "--un-")
    && !string.starts_with(name, "--text-shadow-")
  {
    False -> False
    True ->
      string.starts_with(name, "--color-")
      || string.starts_with(name, "--breakpoint-")
      || string.starts_with(name, "--radius-")
      || string.starts_with(name, "--shadow-")
      || string.starts_with(name, "--text-")
      || string.starts_with(name, "--leading-")
      || string.starts_with(name, "--font-weight-")
      || string.starts_with(name, "--tracking-")
      || string.starts_with(name, "--container-")
      || string.starts_with(name, "--ease-")
      || string.starts_with(name, "--default-transition-")
  }
}

fn split_first_colon(stmt: String) -> Result(#(String, String), String) {
  split_colon_loop(string.to_graphemes(stmt), None, False, 0, [])
}

fn split_colon_loop(
  chars: List(String),
  quote: Option(String),
  escaped: Bool,
  paren_depth: Int,
  left: List(String),
) -> Result(#(String, String), String) {
  case quote, chars {
    _, [] ->
      Error(
        "Malformed declaration missing ':' in @theme: "
        <> string.concat(list.reverse(left)),
      )
    Some(q), [ch, ..rest] ->
      case escaped {
        True ->
          split_colon_loop(rest, Some(q), False, paren_depth, [ch, ..left])
        False ->
          case ch {
            "\\" ->
              split_colon_loop(rest, Some(q), True, paren_depth, [ch, ..left])
            _ if ch == q ->
              split_colon_loop(rest, None, False, paren_depth, [ch, ..left])
            _ ->
              split_colon_loop(rest, Some(q), False, paren_depth, [ch, ..left])
          }
      }
    None, [ch, ..rest] ->
      case escaped {
        True -> split_colon_loop(rest, None, False, paren_depth, [ch, ..left])
        False ->
          case ch {
            "\\" ->
              split_colon_loop(rest, None, True, paren_depth, [ch, ..left])
            "\"" | "'" ->
              split_colon_loop(rest, Some(ch), False, paren_depth, [ch, ..left])
            "(" ->
              split_colon_loop(rest, None, False, paren_depth + 1, [ch, ..left])
            ")" ->
              split_colon_loop(rest, None, False, paren_depth - 1, [ch, ..left])
            ":" if paren_depth == 0 ->
              Ok(#(
                string.concat(list.reverse(left)) |> trim_unescaped,
                string.concat(rest) |> trim_unescaped,
              ))
            _ -> split_colon_loop(rest, None, False, paren_depth, [ch, ..left])
          }
      }
  }
}

fn parse_theme_decl(
  stmt: String,
  vars: Dict(String, String),
) -> Result(Dict(String, String), String) {
  let trimmed = trim_unescaped(stmt)
  case trimmed == "" {
    True -> Ok(vars)
    False -> {
      use #(prop, raw_val) <- result.try(split_first_colon(trimmed))
      case prop == "" || raw_val == "" {
        True ->
          Error("Malformed empty property or value in @theme: " <> trimmed)
        False ->
          case is_accepted_theme_var(prop) {
            True -> Ok(dict.insert(vars, prop, normalize_css_value(raw_val)))
            False -> Ok(vars)
          }
      }
    }
  }
}

type ParseState {
  ParseState(
    brace_depth: Int,
    paren_depth: Int,
    quote: Option(String),
    escaped: Bool,
    in_theme_block: Bool,
    buf: List(String),
    vars: Dict(String, String),
  )
}

pub fn parse_theme_vars(
  raw_css: String,
) -> Result(Dict(String, String), String) {
  use clean <- result.try(strip_css_comments(raw_css))
  let init =
    ParseState(
      brace_depth: 0,
      paren_depth: 0,
      quote: None,
      escaped: False,
      in_theme_block: False,
      buf: [],
      vars: dict.new(),
    )
  use final <- result.try(list.try_fold(
    string.to_graphemes(clean),
    init,
    step_css_char,
  ))
  use _ <- result.try(case final.quote {
    Some(_) -> Error("Unclosed CSS string literal")
    None -> Ok(Nil)
  })
  use _ <- result.try(case final.escaped {
    True -> Error("Trailing unescaped backslash '\\' at end of CSS")
    False -> Ok(Nil)
  })
  use _ <- result.try(case final.paren_depth == 0 {
    True -> Ok(Nil)
    False -> Error("Unbalanced parentheses '(' at end of CSS")
  })
  use _ <- result.try(case final.brace_depth == 0 {
    True -> Ok(Nil)
    False -> Error("Unclosed CSS block '{' at end of CSS")
  })
  let trailing = string.concat(list.reverse(final.buf)) |> string.trim
  case trailing == "" {
    True -> Ok(final.vars)
    False -> Error("Trailing malformed CSS outside blocks: " <> trailing)
  }
}

fn push_buf(state: ParseState, ch: String) -> List(String) {
  case
    state.brace_depth == 0 || { state.in_theme_block && state.brace_depth == 1 }
  {
    True -> [ch, ..state.buf]
    False -> state.buf
  }
}

fn step_css_char(state: ParseState, ch: String) -> Result(ParseState, String) {
  case state.quote {
    Some(q) -> {
      let next_buf = push_buf(state, ch)
      case state.escaped {
        True -> Ok(ParseState(..state, escaped: False, buf: next_buf))
        False ->
          case ch {
            "\\" -> Ok(ParseState(..state, escaped: True, buf: next_buf))
            _ if ch == q -> Ok(ParseState(..state, quote: None, buf: next_buf))
            _ -> Ok(ParseState(..state, buf: next_buf))
          }
      }
    }
    None ->
      case state.escaped {
        True ->
          Ok(ParseState(..state, escaped: False, buf: push_buf(state, ch)))
        False ->
          case ch {
            "\\" ->
              Ok(ParseState(..state, escaped: True, buf: push_buf(state, ch)))
            "\"" | "'" ->
              Ok(ParseState(..state, quote: Some(ch), buf: push_buf(state, ch)))
            "(" ->
              Ok(
                ParseState(
                  ..state,
                  paren_depth: state.paren_depth + 1,
                  buf: push_buf(state, ch),
                ),
              )
            ")" ->
              case state.paren_depth <= 0 {
                True -> Error("Unexpected closing parenthesis ')'")
                False ->
                  Ok(
                    ParseState(
                      ..state,
                      paren_depth: state.paren_depth - 1,
                      buf: push_buf(state, ch),
                    ),
                  )
              }
            "{" ->
              case state.paren_depth != 0 {
                True -> Error("Unexpected '{' inside parentheses")
                False ->
                  case state.brace_depth == 0 {
                    True -> {
                      let prelude = string.concat(list.reverse(state.buf))
                      let selected = is_selected_theme_prelude(prelude)
                      Ok(
                        ParseState(
                          ..state,
                          brace_depth: 1,
                          in_theme_block: selected,
                          buf: [],
                        ),
                      )
                    }
                    False ->
                      Ok(
                        ParseState(
                          ..state,
                          brace_depth: state.brace_depth + 1,
                          buf: [],
                        ),
                      )
                  }
              }
            "}" ->
              case state.paren_depth != 0 {
                True -> Error("Unbalanced parentheses before '}'")
                False ->
                  case state.brace_depth <= 0 {
                    True -> Error("Unexpected closing brace '}'")
                    False ->
                      case state.brace_depth == 1 {
                        True -> {
                          use next_vars <- result.try(
                            case state.in_theme_block {
                              True -> {
                                let rem = string.concat(list.reverse(state.buf))
                                parse_theme_decl(rem, state.vars)
                              }
                              False -> Ok(state.vars)
                            },
                          )
                          Ok(
                            ParseState(
                              ..state,
                              brace_depth: 0,
                              in_theme_block: False,
                              buf: [],
                              vars: next_vars,
                            ),
                          )
                        }
                        False ->
                          Ok(
                            ParseState(
                              ..state,
                              brace_depth: state.brace_depth - 1,
                              buf: [],
                            ),
                          )
                      }
                  }
              }
            ";" ->
              case state.brace_depth == 0 && state.paren_depth == 0 {
                True -> Ok(ParseState(..state, buf: []))
                False ->
                  case
                    state.in_theme_block
                    && state.brace_depth == 1
                    && state.paren_depth == 0
                  {
                    True -> {
                      let stmt = string.concat(list.reverse(state.buf))
                      use next_vars <- result.try(parse_theme_decl(
                        stmt,
                        state.vars,
                      ))
                      Ok(ParseState(..state, buf: [], vars: next_vars))
                    }
                    False -> Ok(ParseState(..state, buf: push_buf(state, ch)))
                  }
              }
            _ -> Ok(ParseState(..state, buf: push_buf(state, ch)))
          }
      }
  }
}

// ---------------------------------------------------------------------------
// Mapping Parsed `@theme` Variables -> `spec/tailwind-tokens.json`
// ---------------------------------------------------------------------------

fn require_var(
  vars: Dict(String, String),
  key: String,
) -> Result(String, String) {
  dict.get(vars, key)
  |> result.map_error(fn(_) { "Missing required Tailwind v4 variable: " <> key })
}

fn json_kv(key: String, val: String, indent: Int) -> String {
  string.repeat(" ", indent)
  <> json.to_string(json.string(key))
  <> ": "
  <> json.to_string(json.string(val))
}

fn json_obj_block(
  key: String,
  entries: List(#(String, String)),
  indent: Int,
) -> String {
  let pad = string.repeat(" ", indent)
  let lines = list.map(entries, fn(e) { json_kv(e.0, e.1, indent + 2) })
  pad
  <> json.to_string(json.string(key))
  <> ": {\n"
  <> string.join(lines, ",\n")
  <> "\n"
  <> pad
  <> "}"
}

pub fn build_tailwind_v4_tokens_json(
  vars: Dict(String, String),
) -> Result(String, String) {
  let palettes = ["slate", "gray", "zinc", "blue", "emerald", "amber", "red"]
  let shades = [
    "50", "100", "200", "300", "400", "500", "600", "700", "800", "900", "950",
  ]

  use white <- result.try(require_var(vars, "--color-white"))
  use black <- result.try(require_var(vars, "--color-black"))

  use palette_blocks <- result.try(
    list.try_map(palettes, fn(pal) {
      use pairs <- result.try(
        list.try_map(shades, fn(sh) {
          use v <- result.try(require_var(vars, "--color-" <> pal <> "-" <> sh))
          Ok(#(sh, v))
        }),
      )
      Ok(json_obj_block(pal, pairs, 6))
    }),
  )

  use bp_sm <- result.try(require_var(vars, "--breakpoint-sm"))
  use bp_md <- result.try(require_var(vars, "--breakpoint-md"))
  use bp_lg <- result.try(require_var(vars, "--breakpoint-lg"))
  use bp_xl <- result.try(require_var(vars, "--breakpoint-xl"))
  use bp_2xl <- result.try(require_var(vars, "--breakpoint-2xl"))

  use r_sm <- result.try(require_var(vars, "--radius-sm"))
  use r_md <- result.try(require_var(vars, "--radius-md"))
  use r_lg <- result.try(require_var(vars, "--radius-lg"))
  use r_xl <- result.try(require_var(vars, "--radius-xl"))
  use r_2xl <- result.try(require_var(vars, "--radius-2xl"))

  use sh_sm <- result.try(require_var(vars, "--shadow-sm"))
  use sh_md <- result.try(require_var(vars, "--shadow-md"))
  use sh_lg <- result.try(require_var(vars, "--shadow-lg"))
  use sh_xl <- result.try(require_var(vars, "--shadow-xl"))

  let text_keys = ["xs", "sm", "base", "lg", "xl", "2xl", "3xl"]
  use text_blocks <- result.try(
    list.try_map(text_keys, fn(k) {
      use sz <- result.try(require_var(vars, "--text-" <> k))
      use lh <- result.try(require_var(vars, "--text-" <> k <> "--line-height"))
      Ok(
        "    "
        <> json.to_string(json.string(k))
        <> ": { \"size\": "
        <> json.to_string(json.string(sz))
        <> ", \"line_height\": "
        <> json.to_string(json.string(lh))
        <> " }",
      )
    }),
  )

  use ld_tight <- result.try(require_var(vars, "--leading-tight"))
  use ld_normal <- result.try(require_var(vars, "--leading-normal"))
  use ld_relaxed <- result.try(require_var(vars, "--leading-relaxed"))

  use fw_normal <- result.try(require_var(vars, "--font-weight-normal"))
  use fw_medium <- result.try(require_var(vars, "--font-weight-medium"))
  use fw_semibold <- result.try(require_var(vars, "--font-weight-semibold"))
  use fw_bold <- result.try(require_var(vars, "--font-weight-bold"))

  use tr_tight <- result.try(require_var(vars, "--tracking-tight"))
  use tr_normal <- result.try(require_var(vars, "--tracking-normal"))
  use tr_wide <- result.try(require_var(vars, "--tracking-wide"))

  use mw_md <- result.try(require_var(vars, "--container-md"))
  use mw_lg <- result.try(require_var(vars, "--container-lg"))
  use mw_xl <- result.try(require_var(vars, "--container-xl"))

  use tr_ease <- result.try(require_var(
    vars,
    "--default-transition-timing-function",
  ))
  use tr_dur <- result.try(require_var(vars, "--default-transition-duration"))

  let keywords_block =
    json_obj_block(
      "keywords",
      [
        #("transparent", "transparent"),
        #("current", "currentColor"),
        #("white", white),
        #("black", black),
      ],
      4,
    )

  let palettes_block =
    "    \"palettes\": {\n" <> string.join(palette_blocks, ",\n") <> "\n    }"

  let colors_block =
    "  \"colors\": {\n" <> keywords_block <> ",\n" <> palettes_block <> "\n  }"

  let breakpoints_block =
    json_obj_block(
      "breakpoints",
      [
        #("sm", bp_sm),
        #("md", bp_md),
        #("lg", bp_lg),
        #("xl", bp_xl),
        #("2xl", bp_2xl),
      ],
      2,
    )

  let radius_block =
    json_obj_block(
      "radius",
      [
        #("none", "0"),
        #("sm", r_sm),
        #("DEFAULT", r_sm),
        #("md", r_md),
        #("lg", r_lg),
        #("xl", r_xl),
        #("2xl", r_2xl),
        #("full", "9999px"),
      ],
      2,
    )

  let shadows_block =
    json_obj_block(
      "shadows",
      [
        #("none", "none"),
        #("sm", sh_sm),
        #("DEFAULT", sh_sm),
        #("md", sh_md),
        #("lg", sh_lg),
        #("xl", sh_xl),
      ],
      2,
    )

  let text_sizes_block =
    "  \"text_sizes\": {\n" <> string.join(text_blocks, ",\n") <> "\n  }"

  let leading_block =
    json_obj_block(
      "leading",
      [
        #("none", "1"),
        #("tight", ld_tight),
        #("normal", ld_normal),
        #("relaxed", ld_relaxed),
      ],
      2,
    )

  let font_weights_block =
    json_obj_block(
      "font_weights",
      [
        #("normal", fw_normal),
        #("medium", fw_medium),
        #("semibold", fw_semibold),
        #("bold", fw_bold),
      ],
      2,
    )

  let tracking_block =
    json_obj_block(
      "tracking",
      [
        #("tight", tr_tight),
        #("normal", tr_normal),
        #("wide", tr_wide),
      ],
      2,
    )

  let max_widths_block =
    json_obj_block(
      "max_widths",
      [
        #("md", mw_md),
        #("lg", mw_lg),
        #("xl", mw_xl),
        #("full", "100%"),
      ],
      2,
    )

  let transitions_block =
    json_obj_block(
      "transitions",
      [
        #("ease", tr_ease),
        #("duration", tr_dur),
        #(
          "default_props",
          "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter",
        ),
        #(
          "color_props",
          "color, background-color, border-color, text-decoration-color, fill, stroke",
        ),
      ],
      2,
    )

  Ok(
    "{\n"
    <> "  \"schema_version\": 1,\n"
    <> "  \"preset\": \"tailwind-v4\",\n"
    <> string.join(
      [
        colors_block,
        breakpoints_block,
        radius_block,
        shadows_block,
        text_sizes_block,
        leading_block,
        font_weights_block,
        tracking_block,
        max_widths_block,
        transitions_block,
      ],
      ",\n",
    )
    <> "\n}\n",
  )
}

// ---------------------------------------------------------------------------
// CLI Entrypoint
// ---------------------------------------------------------------------------

type SyncMode {
  ModeSync
  ModeCheck
  ModeVerifyUpstream
}

fn parse_sync_mode(args: List(String)) -> Result(SyncMode, String) {
  case args {
    [] -> Ok(ModeSync)
    ["--check"] -> Ok(ModeCheck)
    ["--verify-upstream"] -> Ok(ModeVerifyUpstream)
    _ ->
      Error(
        "Usage: gleam run -m lusx_sync_tw4 [-- --check | --verify-upstream]",
      )
  }
}

pub fn main() -> Nil {
  let result = {
    use mode <- result.try(parse_sync_mode(cli_args()))
    use meta_src <- result.try(read_file(upstream_meta_path))
    use css_src <- result.try(read_file(upstream_css_path))
    use meta <- result.try(verify_upstream_snapshot(meta_src, css_src))
    use vars <- result.try(parse_theme_vars(css_src))
    use tokens_json <- result.try(build_tailwind_v4_tokens_json(vars))

    case mode {
      ModeVerifyUpstream -> {
        io.println(
          "[lusx_sync_tw4] verified "
          <> meta.package
          <> "@"
          <> meta.version
          <> " ("
          <> meta.sha256
          <> ")",
        )
        Ok(Nil)
      }
      ModeCheck -> {
        case file_exists(out_tokens_path), read_file(out_tokens_path) {
          True, Ok(existing) if existing == tokens_json -> {
            io.println(
              "[lusx_sync_tw4] tailwind-tokens.json matches "
              <> meta.package
              <> "@"
              <> meta.version,
            )
            Ok(Nil)
          }
          _, _ ->
            Error(
              "tailwind-tokens.json drift detected against "
              <> meta.package
              <> "@"
              <> meta.version
              <> ". Run `pnpm --filter lusx run sync:tw4`.",
            )
        }
      }
      ModeSync -> {
        use _ <- result.try(write_file(out_tokens_path, tokens_json))
        io.println(
          "[lusx_sync_tw4] synced "
          <> out_tokens_path
          <> " from "
          <> meta.package
          <> "@"
          <> meta.version,
        )
        Ok(Nil)
      }
    }
  }

  case result {
    Ok(Nil) -> Nil
    Error(msg) -> {
      print_err("[lusx_sync_tw4] ERROR: " <> msg)
      exit_code(1)
    }
  }
}
