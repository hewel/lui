import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/set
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

@external(javascript, "./lusx_tool_ffi.mjs", "format_gleam")
fn format_gleam(source: String) -> Result(String, String)

@external(javascript, "./lusx_tool_ffi.mjs", "print_err")
fn print_err(msg: String) -> Nil

const tokens_path = "spec/tailwind-tokens.json"

const catalog_path = "spec/lusx-catalog.json"

const out_c_path = "src/lusx/c.gleam"

const out_s_path = "src/lusx/s.gleam"

const out_catalog_path = "src/lusx/internal/catalog.gleam"

const out_meta_gleam_path = "src/lusx/internal/meta.gleam"

const out_js_c_path = "js/generated/c.mjs"

const out_js_c_dts_path = "js/generated/c.d.ts"

const out_js_s_path = "js/generated/s.mjs"

const out_js_s_dts_path = "js/generated/s.d.ts"

const out_js_names_path = "js/generated/names.mjs"

// ---------------------------------------------------------------------------
// JSON Spec Types & Decoders
// ---------------------------------------------------------------------------

pub type TextSizeToken {
  TextSizeToken(size: String, line_height: String)
}

pub type TransitionsToken {
  TransitionsToken(
    ease: String,
    duration: String,
    default_props: String,
    color_props: String,
  )
}

pub type ColorsSpec {
  ColorsSpec(
    keywords: Dict(String, String),
    palettes: Dict(String, Dict(String, String)),
  )
}

pub type TokensSpec {
  TokensSpec(
    schema_version: Int,
    preset: String,
    colors: ColorsSpec,
    breakpoints: Dict(String, String),
    radius: Dict(String, String),
    shadows: Dict(String, String),
    text_sizes: Dict(String, TextSizeToken),
    leading: Dict(String, String),
    font_weights: Dict(String, String),
    tracking: Dict(String, String),
    max_widths: Dict(String, String),
    transitions: TransitionsToken,
  )
}

pub type SlotEntry {
  SlotEntry(id: String, shorthand: Bool)
}

pub type AtomSpec {
  AtomSpec(slot: String, prop: String, value: String)
}

pub type TargetSpec {
  TargetSpec(slot: String, prop: String)
}

pub type TargetWithCondSpec {
  TargetWithCondSpec(
    slot: String,
    prop: String,
    conditional_non_zero: Option(String),
  )
}

pub type StaticConstRaw {
  StaticConstRaw(
    name: String,
    atoms: Option(List(AtomSpec)),
    token_group: Option(String),
    token_key: Option(String),
    slots: Option(List(TargetSpec)),
  )
}

pub type ParamSpec {
  ParamSpec(name: String, param_type: String)
}

pub type DynamicSupportSpec {
  DynamicSupportSpec(supported: Bool, reason: Option(String))
}

pub type ParamUtilSpec {
  ParamUtilSpec(
    name: String,
    params: List(ParamSpec),
    fmt: String,
    targets: List(TargetWithCondSpec),
    dynamic: DynamicSupportSpec,
  )
}

pub type VarSetterSpec {
  VarSetterSpec(name: String, var_kind: String, fmt: String)
}

pub type UnsetSpec {
  UnsetSpec(name: String, slots: List(String))
}

pub type ConditionSpec {
  ConditionSpec(
    name: String,
    kind: String,
    category: String,
    selector: Option(String),
    token_key: Option(String),
    tier: Int,
    arity: Int,
    preset: Option(List(String)),
  )
}

pub type CatalogSpec {
  CatalogSpec(
    schema_version: Int,
    catalog_version: Int,
    slot_order: List(SlotEntry),
    static_consts: List(StaticConstRaw),
    param_utils: List(ParamUtilSpec),
    var_setters: List(VarSetterSpec),
    unsets: List(UnsetSpec),
    conditions: List(ConditionSpec),
  )
}

pub type ResolvedStaticConst {
  ResolvedStaticConst(name: String, atoms: List(AtomSpec))
}

pub type ValidatedSpecs {
  ValidatedSpecs(
    tokens: TokensSpec,
    catalog: CatalogSpec,
    static_consts: List(ResolvedStaticConst),
  )
}

pub type GeneratedFile {
  GeneratedFile(path: String, content: String)
}

fn text_size_decoder() -> decode.Decoder(TextSizeToken) {
  use size <- decode.field("size", decode.string)
  use line_height <- decode.field("line_height", decode.string)
  decode.success(TextSizeToken(size:, line_height:))
}

fn transitions_decoder() -> decode.Decoder(TransitionsToken) {
  use ease <- decode.field("ease", decode.string)
  use duration <- decode.field("duration", decode.string)
  use default_props <- decode.field("default_props", decode.string)
  use color_props <- decode.field("color_props", decode.string)
  decode.success(TransitionsToken(
    ease:,
    duration:,
    default_props:,
    color_props:,
  ))
}

fn colors_decoder() -> decode.Decoder(ColorsSpec) {
  use keywords <- decode.field(
    "keywords",
    decode.dict(decode.string, decode.string),
  )
  use palettes <- decode.field(
    "palettes",
    decode.dict(decode.string, decode.dict(decode.string, decode.string)),
  )
  decode.success(ColorsSpec(keywords:, palettes:))
}

fn tokens_decoder() -> decode.Decoder(TokensSpec) {
  use schema_version <- decode.field("schema_version", decode.int)
  use preset <- decode.field("preset", decode.string)
  use colors <- decode.field("colors", colors_decoder())
  use breakpoints <- decode.field(
    "breakpoints",
    decode.dict(decode.string, decode.string),
  )
  use radius <- decode.field(
    "radius",
    decode.dict(decode.string, decode.string),
  )
  use shadows <- decode.field(
    "shadows",
    decode.dict(decode.string, decode.string),
  )
  use text_sizes <- decode.field(
    "text_sizes",
    decode.dict(decode.string, text_size_decoder()),
  )
  use leading <- decode.field(
    "leading",
    decode.dict(decode.string, decode.string),
  )
  use font_weights <- decode.field(
    "font_weights",
    decode.dict(decode.string, decode.string),
  )
  use tracking <- decode.field(
    "tracking",
    decode.dict(decode.string, decode.string),
  )
  use max_widths <- decode.field(
    "max_widths",
    decode.dict(decode.string, decode.string),
  )
  use transitions <- decode.field("transitions", transitions_decoder())
  decode.success(TokensSpec(
    schema_version:,
    preset:,
    colors:,
    breakpoints:,
    radius:,
    shadows:,
    text_sizes:,
    leading:,
    font_weights:,
    tracking:,
    max_widths:,
    transitions:,
  ))
}

fn slot_entry_decoder() -> decode.Decoder(SlotEntry) {
  use id <- decode.field("id", decode.string)
  use shorthand <- decode.field("shorthand", decode.bool)
  decode.success(SlotEntry(id:, shorthand:))
}

fn atom_decoder() -> decode.Decoder(AtomSpec) {
  use slot <- decode.field("slot", decode.string)
  use prop <- decode.field("prop", decode.string)
  use value <- decode.field("value", decode.string)
  decode.success(AtomSpec(slot:, prop:, value:))
}

fn target_decoder() -> decode.Decoder(TargetSpec) {
  use slot <- decode.field("slot", decode.string)
  use prop <- decode.field("prop", decode.string)
  decode.success(TargetSpec(slot:, prop:))
}

fn target_with_cond_decoder() -> decode.Decoder(TargetWithCondSpec) {
  use slot <- decode.field("slot", decode.string)
  use prop <- decode.field("prop", decode.string)
  use conditional_non_zero <- decode.optional_field(
    "conditional_non_zero",
    None,
    decode.optional(decode.string),
  )
  decode.success(TargetWithCondSpec(slot:, prop:, conditional_non_zero:))
}

fn static_const_decoder() -> decode.Decoder(StaticConstRaw) {
  use name <- decode.field("name", decode.string)
  use atoms <- decode.optional_field(
    "atoms",
    None,
    decode.optional(decode.list(atom_decoder())),
  )
  use token_group <- decode.optional_field(
    "token_group",
    None,
    decode.optional(decode.string),
  )
  use token_key <- decode.optional_field(
    "token_key",
    None,
    decode.optional(decode.string),
  )
  use slots <- decode.optional_field(
    "slots",
    None,
    decode.optional(decode.list(target_decoder())),
  )
  decode.success(StaticConstRaw(name:, atoms:, token_group:, token_key:, slots:))
}

fn param_decoder() -> decode.Decoder(ParamSpec) {
  use name <- decode.field("name", decode.string)
  use param_type <- decode.field("type", decode.string)
  decode.success(ParamSpec(name:, param_type:))
}

fn dynamic_support_decoder() -> decode.Decoder(DynamicSupportSpec) {
  use supported <- decode.field("supported", decode.bool)
  use reason <- decode.optional_field(
    "reason",
    None,
    decode.optional(decode.string),
  )
  decode.success(DynamicSupportSpec(supported:, reason:))
}

fn param_util_decoder() -> decode.Decoder(ParamUtilSpec) {
  use name <- decode.field("name", decode.string)
  use params <- decode.field("params", decode.list(param_decoder()))
  use fmt <- decode.field("fmt", decode.string)
  use targets <- decode.field(
    "targets",
    decode.list(target_with_cond_decoder()),
  )
  use dynamic <- decode.field("dynamic", dynamic_support_decoder())
  decode.success(ParamUtilSpec(name:, params:, fmt:, targets:, dynamic:))
}

fn var_setter_decoder() -> decode.Decoder(VarSetterSpec) {
  use name <- decode.field("name", decode.string)
  use var_kind <- decode.field("var_kind", decode.string)
  use fmt <- decode.field("fmt", decode.string)
  decode.success(VarSetterSpec(name:, var_kind:, fmt:))
}

fn unset_decoder() -> decode.Decoder(UnsetSpec) {
  use name <- decode.field("name", decode.string)
  use slots <- decode.field("slots", decode.list(decode.string))
  decode.success(UnsetSpec(name:, slots:))
}

fn condition_decoder() -> decode.Decoder(ConditionSpec) {
  use name <- decode.field("name", decode.string)
  use kind <- decode.field("kind", decode.string)
  use category <- decode.field("category", decode.string)
  use selector <- decode.optional_field(
    "selector",
    None,
    decode.optional(decode.string),
  )
  use token_key <- decode.optional_field(
    "token_key",
    None,
    decode.optional(decode.string),
  )
  use tier <- decode.field("tier", decode.int)
  use arity <- decode.field("arity", decode.int)
  use preset <- decode.optional_field(
    "preset",
    None,
    decode.optional(decode.list(decode.string)),
  )
  decode.success(ConditionSpec(
    name:,
    kind:,
    category:,
    selector:,
    token_key:,
    tier:,
    arity:,
    preset:,
  ))
}

fn catalog_decoder() -> decode.Decoder(CatalogSpec) {
  use schema_version <- decode.field("schema_version", decode.int)
  use catalog_version <- decode.field("catalog_version", decode.int)
  use slot_order <- decode.field(
    "slot_order",
    decode.list(slot_entry_decoder()),
  )
  use static_consts <- decode.field(
    "static_consts",
    decode.list(static_const_decoder()),
  )
  use param_utils <- decode.field(
    "param_utils",
    decode.list(param_util_decoder()),
  )
  use var_setters <- decode.field(
    "var_setters",
    decode.list(var_setter_decoder()),
  )
  use unsets <- decode.field("unsets", decode.list(unset_decoder()))
  use conditions <- decode.field("conditions", decode.list(condition_decoder()))
  decode.success(CatalogSpec(
    schema_version:,
    catalog_version:,
    slot_order:,
    static_consts:,
    param_utils:,
    var_setters:,
    unsets:,
    conditions:,
  ))
}

fn format_json_error(label: String, err: json.DecodeError) -> String {
  case err {
    json.UnexpectedEndOfInput -> label <> ": unexpected end of JSON input"
    json.UnexpectedByte(b) -> label <> ": unexpected byte " <> b
    json.UnexpectedSequence(s) -> label <> ": unexpected sequence " <> s
    json.UnableToDecode(errs) ->
      label
      <> ": decode errors: "
      <> string.join(
        list.map(errs, fn(e) {
          "expected "
          <> e.expected
          <> " found "
          <> e.found
          <> " at ["
          <> string.join(e.path, ".")
          <> "]"
        }),
        "; ",
      )
  }
}

pub fn parse_tokens(src: String) -> Result(TokensSpec, String) {
  json.parse(src, tokens_decoder())
  |> result.map_error(format_json_error(tokens_path, _))
}

pub fn parse_catalog(src: String) -> Result(CatalogSpec, String) {
  json.parse(src, catalog_decoder())
  |> result.map_error(format_json_error(catalog_path, _))
}

// ---------------------------------------------------------------------------
// Spec Validation & Resolution
// ---------------------------------------------------------------------------

pub fn validate_specs(
  tokens: TokensSpec,
  catalog: CatalogSpec,
) -> Result(ValidatedSpecs, String) {
  use _ <- result.try(case tokens.schema_version == 1 {
    True -> Ok(Nil)
    False ->
      Error(
        "Unsupported tailwind-tokens.json schema_version: "
        <> int.to_string(tokens.schema_version),
      )
  })
  use _ <- result.try(case catalog.schema_version == 1 {
    True -> Ok(Nil)
    False ->
      Error(
        "Unsupported lusx-catalog.json schema_version: "
        <> int.to_string(catalog.schema_version),
      )
  })
  use _ <- result.try(case catalog.catalog_version >= 1 {
    True -> Ok(Nil)
    False ->
      Error(
        "Invalid catalog_version: " <> int.to_string(catalog.catalog_version),
      )
  })
  use _ <- result.try(case catalog.slot_order {
    [] -> Error("slot_order must not be empty")
    _ -> Ok(Nil)
  })

  use slot_set <- result.try(
    list.try_fold(catalog.slot_order, set.new(), fn(acc, entry) {
      case entry.id == "" {
        True -> Error("Empty slot id in slot_order")
        False ->
          case set.contains(acc, entry.id) {
            True -> Error("Duplicate slot id in slot_order: " <> entry.id)
            False -> Ok(set.insert(acc, entry.id))
          }
      }
    }),
  )

  let all_names =
    list.flatten([
      list.map(catalog.static_consts, fn(x) { x.name }),
      list.map(catalog.param_utils, fn(x) { x.name }),
      list.map(catalog.var_setters, fn(x) { x.name }),
      list.map(catalog.unsets, fn(x) { x.name }),
      list.map(catalog.conditions, fn(x) { x.name }),
    ])
  use _ <- result.try(
    list.try_fold(all_names, set.new(), fn(acc, name) {
      case name == "" {
        True -> Error("Empty export name in lusx-catalog.json")
        False ->
          case set.contains(acc, name) {
            True ->
              Error("Duplicate export name in lusx-catalog.json: " <> name)
            False -> Ok(set.insert(acc, name))
          }
      }
    }),
  )

  use resolved_statics <- result.try(
    list.try_map(catalog.static_consts, fn(item) {
      resolve_static_const(item, tokens, slot_set)
    }),
  )

  use _ <- result.try(
    list.try_each(catalog.param_utils, fn(u) {
      validate_param_util(u, slot_set)
    }),
  )

  use _ <- result.try(list.try_each(catalog.var_setters, validate_var_setter))

  use _ <- result.try(
    list.try_each(catalog.unsets, fn(u) { validate_unset(u, slot_set) }),
  )

  use _ <- result.try(
    list.try_each(catalog.conditions, fn(c) { validate_condition(c, tokens) }),
  )

  use _ <- result.try(validate_js_exports(
    "s",
    js_s_export_pairs(catalog),
    set.new(),
  ))
  use _ <- result.try(validate_js_exports(
    "c",
    js_c_export_pairs(tokens),
    set.from_list(["var"]),
  ))
  use _ <- result.try(validate_js_exports(
    "var",
    js_var_export_pairs(),
    set.new(),
  ))

  Ok(ValidatedSpecs(tokens:, catalog:, static_consts: resolved_statics))
}

fn ensure_valid_slot(
  slot: String,
  slot_set: set.Set(String),
) -> Result(Nil, String) {
  case set.contains(slot_set, slot) {
    True -> Ok(Nil)
    False -> Error("Dangling slot reference: " <> slot)
  }
}

fn resolve_token_dict(
  group: String,
  key: String,
  tokens: TokensSpec,
) -> Result(String, String) {
  let maybe_dict = case group {
    "radius" -> Ok(tokens.radius)
    "shadows" -> Ok(tokens.shadows)
    "leading" -> Ok(tokens.leading)
    "font_weights" -> Ok(tokens.font_weights)
    "tracking" -> Ok(tokens.tracking)
    "max_widths" -> Ok(tokens.max_widths)
    _ -> Error("Unknown token_group: " <> group)
  }
  use d <- result.try(maybe_dict)
  dict.get(d, key)
  |> result.map_error(fn(_) {
    "Missing token " <> group <> "." <> key <> " in tailwind-tokens.json"
  })
}

fn resolve_static_const(
  item: StaticConstRaw,
  tokens: TokensSpec,
  slot_set: set.Set(String),
) -> Result(ResolvedStaticConst, String) {
  case item.atoms, item.token_group, item.token_key, item.slots {
    Some(atoms), None, None, None -> {
      use _ <- result.try(case atoms {
        [] -> Error("static_const " <> item.name <> " has empty atoms")
        _ -> Ok(Nil)
      })
      use _ <- result.try(
        list.try_each(atoms, fn(a) { ensure_valid_slot(a.slot, slot_set) }),
      )
      Ok(ResolvedStaticConst(name: item.name, atoms:))
    }
    None, Some("text_sizes"), Some(key), None -> {
      use ts <- result.try(
        dict.get(tokens.text_sizes, key)
        |> result.map_error(fn(_) {
          "Missing text_sizes." <> key <> " for " <> item.name
        }),
      )
      use _ <- result.try(ensure_valid_slot("font_size", slot_set))
      use _ <- result.try(ensure_valid_slot("line_height", slot_set))
      Ok(
        ResolvedStaticConst(name: item.name, atoms: [
          AtomSpec("font_size", "font-size", ts.size),
          AtomSpec("line_height", "line-height", ts.line_height),
        ]),
      )
    }
    None, Some("transitions"), Some(key), None -> {
      use props <- result.try(case key {
        "default_props" -> Ok(tokens.transitions.default_props)
        "color_props" -> Ok(tokens.transitions.color_props)
        _ ->
          Error(
            "Invalid transitions token_key for " <> item.name <> ": " <> key,
          )
      })
      use _ <- result.try(ensure_valid_slot("trans_prop", slot_set))
      use _ <- result.try(ensure_valid_slot("trans_ease", slot_set))
      use _ <- result.try(ensure_valid_slot("trans_dur", slot_set))
      Ok(
        ResolvedStaticConst(name: item.name, atoms: [
          AtomSpec("trans_prop", "transition-property", props),
          AtomSpec(
            "trans_ease",
            "transition-timing-function",
            tokens.transitions.ease,
          ),
          AtomSpec(
            "trans_dur",
            "transition-duration",
            tokens.transitions.duration,
          ),
        ]),
      )
    }
    None, Some(group), Some(key), Some(slots) -> {
      use _ <- result.try(case slots {
        [] -> Error("static_const " <> item.name <> " has empty slots")
        _ -> Ok(Nil)
      })
      use value <- result.try(resolve_token_dict(group, key, tokens))
      use _ <- result.try(
        list.try_each(slots, fn(sl) { ensure_valid_slot(sl.slot, slot_set) }),
      )
      let atoms = list.map(slots, fn(sl) { AtomSpec(sl.slot, sl.prop, value) })
      Ok(ResolvedStaticConst(name: item.name, atoms:))
    }
    _, _, _, _ ->
      Error(
        "Invalid static_const shape for "
        <> item.name
        <> ": must specify either atoms or token_group+token_key(+slots)",
      )
  }
}

fn expected_param_types(fmt: String) -> Result(List(String), String) {
  case fmt {
    "space" | "px" | "int" | "opacity" | "grid" | "span" | "ms" | "border_w" ->
      Ok(["Int"])
    "rem" | "pct" -> Ok(["Float"])
    "frac" -> Ok(["Int", "Int"])
    "raw" | "content" -> Ok(["String"])
    "color" -> Ok(["Color"])
    "len_var" -> Ok(["LenVar"])
    _ -> Error("Unknown param_util fmt: " <> fmt)
  }
}

fn validate_param_util(
  u: ParamUtilSpec,
  slot_set: set.Set(String),
) -> Result(Nil, String) {
  use expected <- result.try(expected_param_types(u.fmt))
  let actual = list.map(u.params, fn(p) { p.param_type })
  use _ <- result.try(case actual == expected {
    True -> Ok(Nil)
    False ->
      Error(
        "Param type/arity mismatch for "
        <> u.name
        <> " (fmt="
        <> u.fmt
        <> "): expected ["
        <> string.join(expected, ", ")
        <> "], got ["
        <> string.join(actual, ", ")
        <> "]",
      )
  })
  use _ <- result.try(
    list.try_each(u.params, fn(p) {
      let js_param = snake_to_camel(p.name)
      case is_valid_js_ident(js_param) && !is_js_reserved_word(js_param) {
        True -> Ok(Nil)
        False ->
          Error("Invalid JS parameter name for " <> u.name <> ": " <> p.name)
      }
    }),
  )
  use _ <- result.try(case u.targets {
    [] -> Error("param_util " <> u.name <> " has empty targets")
    _ -> Ok(Nil)
  })
  use _ <- result.try(
    list.try_each(u.targets, fn(t) { ensure_valid_slot(t.slot, slot_set) }),
  )
  let has_cond_target =
    list.any(u.targets, fn(t) { option.is_some(t.conditional_non_zero) })
  case u.dynamic.supported {
    True ->
      case u.fmt == "len_var" || u.fmt == "border_w" || has_cond_target {
        True ->
          Error(
            "param_util "
            <> u.name
            <> " cannot claim dynamic.supported=true with fmt="
            <> u.fmt,
          )
        False -> Ok(Nil)
      }
    False ->
      case u.dynamic.reason {
        Some(r) if r != "" -> Ok(Nil)
        _ ->
          Error(
            "param_util "
            <> u.name
            <> " has dynamic.supported=false without a non-empty reason",
          )
      }
  }
}

fn validate_var_setter(v: VarSetterSpec) -> Result(Nil, String) {
  case v.var_kind, v.fmt {
    "ColorVar", "color" -> Ok(Nil)
    "LenVar", "px" | "LenVar", "rem" | "LenVar", "raw" -> Ok(Nil)
    _, _ ->
      Error(
        "Invalid var_setter "
        <> v.name
        <> ": var_kind="
        <> v.var_kind
        <> ", fmt="
        <> v.fmt,
      )
  }
}

fn validate_unset(
  u: UnsetSpec,
  slot_set: set.Set(String),
) -> Result(Nil, String) {
  use _ <- result.try(case u.slots {
    [] -> Error("unset " <> u.name <> " has empty slots")
    _ -> Ok(Nil)
  })
  list.try_each(u.slots, fn(sl) { ensure_valid_slot(sl, slot_set) })
}

fn validate_condition(
  c: ConditionSpec,
  tokens: TokensSpec,
) -> Result(Nil, String) {
  case c.category {
    "pseudo_class" | "pseudo_elem" ->
      case c.arity == 0, c.selector {
        True, Some(s) if s != "" -> Ok(Nil)
        _, _ -> Error("Invalid pseudo condition: " <> c.name)
      }
    "dark" ->
      case c.arity == 0 {
        True -> Ok(Nil)
        False -> Error("dark condition must have arity 0")
      }
    "breakpoint" ->
      case c.arity == 0, c.token_key {
        True, Some(k) ->
          dict.get(tokens.breakpoints, k)
          |> result.map(fn(_) { Nil })
          |> result.map_error(fn(_) {
            "Missing breakpoint token " <> k <> " for " <> c.name
          })
        _, _ -> Error("Invalid breakpoint condition: " <> c.name)
      }
    "at_rule" ->
      case c.arity >= 1 && c.arity <= 2 {
        True -> Ok(Nil)
        False -> Error("Invalid at_rule arity for " <> c.name)
      }
    "attr" ->
      case c.arity == 2 {
        True -> Ok(Nil)
        False -> Error("attr condition " <> c.name <> " must have arity 2")
      }
    "attr_preset" ->
      case c.arity == 0, c.preset {
        True, Some([_, _]) -> Ok(Nil)
        _, _ ->
          Error(
            "attr_preset " <> c.name <> " must have arity 0 and 2-item preset",
          )
      }
    other -> Error("Unknown condition category for " <> c.name <> ": " <> other)
  }
}

// ---------------------------------------------------------------------------
// Deterministic Key Ordering & String Escaping Helpers
// ---------------------------------------------------------------------------

fn quote_str(s: String) -> String {
  let escaped =
    s
    |> string.replace("\\", "\\\\")
    |> string.replace("\"", "\\\"")
    |> string.replace("\n", "\\n")
  "\"" <> escaped <> "\""
}

fn ordered_keywords(keywords: Dict(String, String)) -> List(#(String, String)) {
  let preferred = ["transparent", "current", "white", "black"]
  let preferred_set = set.from_list(preferred)
  let base =
    list.filter_map(preferred, fn(k) {
      dict.get(keywords, k) |> result.map(fn(v) { #(k, v) })
    })
  let extra =
    dict.to_list(keywords)
    |> list.filter(fn(p) { !set.contains(preferred_set, p.0) })
    |> list.sort(fn(a, b) { string.compare(a.0, b.0) })
  list.append(base, extra)
}

fn ordered_palettes(
  palettes: Dict(String, Dict(String, String)),
) -> List(#(String, List(#(String, String)))) {
  let preferred = ["slate", "gray", "zinc", "blue", "emerald", "amber", "red"]
  let preferred_set = set.from_list(preferred)
  let base_names = list.filter(preferred, fn(k) { dict.has_key(palettes, k) })
  let extra_names =
    dict.keys(palettes)
    |> list.filter(fn(k) { !set.contains(preferred_set, k) })
    |> list.sort(string.compare)
  let all_names = list.append(base_names, extra_names)
  list.filter_map(all_names, fn(pal) {
    dict.get(palettes, pal)
    |> result.map(fn(shades) {
      let sorted_shades =
        dict.to_list(shades)
        |> list.sort(fn(a, b) {
          case int.parse(a.0), int.parse(b.0) {
            Ok(na), Ok(nb) -> int.compare(na, nb)
            _, _ -> string.compare(a.0, b.0)
          }
        })
      #(pal, sorted_shades)
    })
  })
}

// ---------------------------------------------------------------------------
// Code Generator: src/lusx/c.gleam
// ---------------------------------------------------------------------------

fn render_c_gleam(tokens: TokensSpec) -> String {
  let header =
    "/// Typed color palette and color constructors for `lusx`.
/// GENERATED FROM `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import lusx/internal/fmt
import lusx/var.{type ColorVar}

/// An opaque CSS color value.
pub opaque type Color {
  Color(css: String)
}

/// Extract the underlying CSS color string.
pub fn to_css(color: Color) -> String {
  color.css
}

/// Construct a color from a raw CSS hex or color string (e.g. `\"#0f172a\"`).
pub fn hex(value: String) -> Color {
  Color(value)
}

/// Construct a color in the OKLCH color space (`l` in `0.0..1.0`, chroma `ch`, hue `h`).
pub fn oklch(l: Float, ch: Float, h: Float) -> Color {
  Color(fmt.fmt_oklch(l, ch, h))
}

/// Apply an opacity percentage (`0..100`) to any color using `color-mix`.
pub fn alpha(color: Color, pct: Int) -> Color {
  Color(fmt.fmt_color_alpha(color.css, pct))
}

/// Reference a typed `ColorVar` CSS custom property (`var(--...)`).
pub fn var(token: ColorVar) -> Color {
  Color(\"var(\" <> var.color_var_name(token) <> \")\")
}

// ---------------------------------------------------------------------------
// Base Keywords
// ---------------------------------------------------------------------------
"

  let kw_lines =
    ordered_keywords(tokens.colors.keywords)
    |> list.map(fn(p) {
      "pub const " <> p.0 <> ": Color = Color(" <> quote_str(p.1) <> ")"
    })

  let pal_lines =
    ordered_palettes(tokens.colors.palettes)
    |> list.flat_map(fn(pal_pair) {
      let #(pal, shades) = pal_pair
      let title = string.capitalise(pal)
      let banner = [
        "// ---------------------------------------------------------------------------\n// "
        <> title
        <> "\n// ---------------------------------------------------------------------------",
      ]
      let items =
        list.map(shades, fn(sh) {
          "pub const "
          <> pal
          <> "_"
          <> sh.0
          <> ": Color = Color("
          <> quote_str(sh.1)
          <> ")"
        })
      list.append(banner, items)
    })

  string.join(list.flatten([[header], kw_lines, pal_lines]), "\n\n")
}

// ---------------------------------------------------------------------------
// Code Generator: src/lusx/s.gleam
// ---------------------------------------------------------------------------

fn slot_ctor_from_id(id: String) -> String {
  let pascal =
    id
    |> string.split("_")
    |> list.map(string.capitalise)
    |> string.join("")
  "ir." <> pascal
}

fn render_atom_expr(a: AtomSpec) -> String {
  "ir.Atom("
  <> slot_ctor_from_id(a.slot)
  <> ", "
  <> quote_str(a.prop)
  <> ", "
  <> quote_str(a.value)
  <> ")"
}

fn render_static_const_gleam(c: ResolvedStaticConst) -> String {
  case c.atoms {
    [single] ->
      "pub const "
      <> c.name
      <> ": Decl = Decl("
      <> render_atom_expr(single)
      <> ")"
    many ->
      "pub const "
      <> c.name
      <> ": Decl = Decl(ir.Many(["
      <> string.join(list.map(many, render_atom_expr), ", ")
      <> "]))"
  }
}

fn value_expr_for_param_util(u: ParamUtilSpec) -> String {
  let p0 = case u.params {
    [first, ..] -> first.name
    [] -> "n"
  }
  case u.fmt {
    "space" -> "fmt.fmt_space(" <> p0 <> ")"
    "px" | "border_w" -> "fmt.fmt_px(" <> p0 <> ")"
    "rem" -> "fmt.fmt_rem(" <> p0 <> ")"
    "pct" -> "fmt.fmt_pct(" <> p0 <> ")"
    "frac" ->
      case u.params {
        [a, b] -> "fmt.fmt_frac(" <> a.name <> ", " <> b.name <> ")"
        _ -> "fmt.fmt_frac(num, den)"
      }
    "raw" -> p0
    "int" -> "int.to_string(" <> p0 <> ")"
    "ms" -> "int.to_string(" <> p0 <> ") <> \"ms\""
    "color" -> "c.to_css(" <> p0 <> ")"
    "opacity" -> "fmt.fmt_opacity(" <> p0 <> ")"
    "grid" -> "fmt.fmt_grid(" <> p0 <> ")"
    "span" -> "fmt.fmt_span(" <> p0 <> ")"
    "content" -> "fmt.fmt_content(" <> p0 <> ")"
    "len_var" -> "\"var(\" <> var.len_var_name(" <> p0 <> ") <> \")\""
    _ -> p0
  }
}

fn render_param_util_gleam(u: ParamUtilSpec) -> String {
  let params_sig =
    u.params
    |> list.map(fn(p) { p.name <> ": " <> p.param_type })
    |> string.join(", ")
  let val_expr = value_expr_for_param_util(u)

  case u.fmt == "border_w" {
    True -> {
      let p0 = case u.params {
        [first, ..] -> first.name
        [] -> "px"
      }
      let zero_atoms =
        u.targets
        |> list.filter(fn(t) { option.is_none(t.conditional_non_zero) })
        |> list.map(fn(t) {
          "ir.Atom("
          <> slot_ctor_from_id(t.slot)
          <> ", "
          <> quote_str(t.prop)
          <> ", v)"
        })
      let nonzero_atoms =
        u.targets
        |> list.map(fn(t) {
          case t.conditional_non_zero {
            None ->
              "ir.Atom("
              <> slot_ctor_from_id(t.slot)
              <> ", "
              <> quote_str(t.prop)
              <> ", v)"
            Some(lit) ->
              "ir.Atom("
              <> slot_ctor_from_id(t.slot)
              <> ", "
              <> quote_str(t.prop)
              <> ", "
              <> quote_str(lit)
              <> ")"
          }
        })
      "pub fn "
      <> u.name
      <> "("
      <> params_sig
      <> ") -> Decl {\n"
      <> "  let v = "
      <> val_expr
      <> "\n"
      <> "  case "
      <> p0
      <> " == 0 {\n"
      <> "    True -> Decl(ir.Many(["
      <> string.join(zero_atoms, ", ")
      <> "]))\n"
      <> "    False -> Decl(ir.Many(["
      <> string.join(nonzero_atoms, ", ")
      <> "]))\n"
      <> "  }\n"
      <> "}"
    }
    False ->
      case u.targets {
        [single] ->
          "pub fn "
          <> u.name
          <> "("
          <> params_sig
          <> ") -> Decl {\n"
          <> "  Decl(ir.Atom("
          <> slot_ctor_from_id(single.slot)
          <> ", "
          <> quote_str(single.prop)
          <> ", "
          <> val_expr
          <> "))\n"
          <> "}"
        many -> {
          let atoms =
            list.map(many, fn(t) {
              "ir.Atom("
              <> slot_ctor_from_id(t.slot)
              <> ", "
              <> quote_str(t.prop)
              <> ", v)"
            })
          "pub fn "
          <> u.name
          <> "("
          <> params_sig
          <> ") -> Decl {\n"
          <> "  let v = "
          <> val_expr
          <> "\n"
          <> "  Decl(ir.Many(["
          <> string.join(atoms, ", ")
          <> "]))\n"
          <> "}"
        }
      }
  }
}

fn render_unset_gleam(u: UnsetSpec) -> String {
  "pub const "
  <> u.name
  <> ": Decl = Decl(ir.Unset(["
  <> string.join(list.map(u.slots, slot_ctor_from_id), ", ")
  <> "]))"
}

fn render_var_setter_gleam(v: VarSetterSpec) -> String {
  case v.var_kind, v.fmt {
    "ColorVar", "color" ->
      "pub fn "
      <> v.name
      <> "(token: ColorVar, val: Color) -> Decl {\n"
      <> "  Decl(ir.VarSet(var.color_var_name(token), c.to_css(val)))\n"
      <> "}"
    "LenVar", "px" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, px: Int) -> Decl {\n"
      <> "  Decl(ir.VarSet(var.len_var_name(token), fmt.fmt_px(px)))\n"
      <> "}"
    "LenVar", "rem" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, rem: Float) -> Decl {\n"
      <> "  Decl(ir.VarSet(var.len_var_name(token), fmt.fmt_rem(rem)))\n"
      <> "}"
    "LenVar", "raw" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, raw: String) -> Decl {\n"
      <> "  Decl(ir.VarSet(var.len_var_name(token), raw))\n"
      <> "}"
    _, _ -> ""
  }
}

fn cond_ctor_from_kind(kind: String) -> String {
  let pascal =
    kind
    |> string.split("_")
    |> list.map(string.capitalise)
    |> string.join("")
  "ir." <> pascal
}

fn render_condition_gleam(c: ConditionSpec) -> String {
  case c.category, c.arity, c.preset {
    "attr_preset", 0, Some([a1, a2]) ->
      "pub fn "
      <> c.name
      <> "(decls: List(Decl)) -> Decl {\n"
      <> "  Decl(ir.Cond("
      <> cond_ctor_from_kind(c.kind)
      <> "("
      <> quote_str(a1)
      <> ", "
      <> quote_str(a2)
      <> "), list.map(decls, to_ir)))\n"
      <> "}"
    _, 0, _ ->
      "pub fn "
      <> c.name
      <> "(decls: List(Decl)) -> Decl {\n"
      <> "  Decl(ir.Cond("
      <> cond_ctor_from_kind(c.kind)
      <> ", list.map(decls, to_ir)))\n"
      <> "}"
    _, 1, _ ->
      "pub fn "
      <> c.name
      <> "(query: String, decls: List(Decl)) -> Decl {\n"
      <> "  Decl(ir.Cond("
      <> cond_ctor_from_kind(c.kind)
      <> "(query), list.map(decls, to_ir)))\n"
      <> "}"
    "at_rule", 2, _ ->
      "pub fn "
      <> c.name
      <> "(name: String, query: String, decls: List(Decl)) -> Decl {\n"
      <> "  Decl(ir.Cond("
      <> cond_ctor_from_kind(c.kind)
      <> "(name, query), list.map(decls, to_ir)))\n"
      <> "}"
    _, 2, _ ->
      "pub fn "
      <> c.name
      <> "(name: String, value: String, decls: List(Decl)) -> Decl {\n"
      <> "  Decl(ir.Cond("
      <> cond_ctor_from_kind(c.kind)
      <> "(name, value), list.map(decls, to_ir)))\n"
      <> "}"
    _, _, _ -> ""
  }
}

fn render_s_gleam(specs: ValidatedSpecs) -> String {
  let header =
    "/// Atomic CSS declarations, conditions, theme variable setters, and `unset_*`
/// tombstones for `lusx`.
/// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import gleam/int
import gleam/list
import lusx/c.{type Color}
import lusx/internal/fmt
import lusx/internal/ir
import lusx/var.{type ColorVar, type LenVar}

/// An opaque atomic CSS declaration tree.
pub opaque type Decl {
  Decl(raw: ir.Decl)
}

@internal
pub fn to_ir(decl: Decl) -> ir.Decl {
  decl.raw
}
"

  let statics = list.map(specs.static_consts, render_static_const_gleam)
  let params = list.map(specs.catalog.param_utils, render_param_util_gleam)
  let unsets = list.map(specs.catalog.unsets, render_unset_gleam)
  let setters = list.map(specs.catalog.var_setters, render_var_setter_gleam)
  let conds = list.map(specs.catalog.conditions, render_condition_gleam)

  string.join(
    list.flatten([[header], statics, params, unsets, setters, conds]),
    "\n\n",
  )
}

// ---------------------------------------------------------------------------
// Code Generator: src/lusx/internal/catalog.gleam
// ---------------------------------------------------------------------------

fn fmt_kind_ctor(fmt: String) -> String {
  case fmt {
    "space" -> "FmtSpace"
    "px" -> "FmtPx"
    "rem" -> "FmtRem"
    "pct" -> "FmtPct"
    "frac" -> "FmtFrac"
    "raw" -> "FmtRaw"
    "int" -> "FmtInt"
    "ms" -> "FmtMs"
    "color" -> "FmtColor"
    "opacity" -> "FmtOpacity"
    "grid" -> "FmtGrid"
    "span" -> "FmtSpan"
    "content" -> "FmtContent"
    "len_var" -> "FmtLenVar"
    "border_w" -> "FmtBorderW"
    _ -> "FmtRaw"
  }
}

fn param_type_ctor(t: String) -> String {
  case t {
    "Int" -> "ParamInt"
    "Float" -> "ParamFloat"
    "String" -> "ParamString"
    "Color" -> "ParamColor"
    "LenVar" -> "ParamLenVar"
    _ -> "ParamString"
  }
}

fn cond_category_ctor(cat: String) -> String {
  case cat {
    "pseudo_class" -> "PseudoClass"
    "pseudo_elem" -> "PseudoElem"
    "dark" -> "DarkCond"
    "breakpoint" -> "BreakpointCond"
    "at_rule" -> "AtRuleCond"
    "attr" -> "AttrCond"
    "attr_preset" -> "AttrPresetCond"
    _ -> "PseudoClass"
  }
}

fn render_catalog_gleam(specs: ValidatedSpecs) -> String {
  let slot_specs =
    specs.catalog.slot_order
    |> list.index_map(fn(sl, idx) {
      "SlotSpec("
      <> quote_str(sl.id)
      <> ", "
      <> case sl.shorthand {
        True -> "True"
        False -> "False"
      }
      <> ", "
      <> int.to_string(idx + 1)
      <> ")"
    })

  let slot_idx_cases =
    specs.catalog.slot_order
    |> list.index_map(fn(sl, idx) {
      quote_str(sl.id) <> " -> Some(" <> int.to_string(idx + 1) <> ")"
    })

  let shorthand_ids =
    specs.catalog.slot_order
    |> list.filter(fn(sl) { sl.shorthand })
    |> list.map(fn(sl) { quote_str(sl.id) })

  let shorthand_body = case shorthand_ids {
    [] -> "  let _ = id\n  False"
    _ ->
      "  case id {\n    "
      <> string.join(shorthand_ids, " | ")
      <> " -> True\n    _ -> False\n  }"
  }

  let static_cases =
    specs.static_consts
    |> list.map(fn(sc) {
      let atoms_str =
        sc.atoms
        |> list.map(fn(a) {
          "AtomSpec("
          <> quote_str(a.slot)
          <> ", "
          <> quote_str(a.prop)
          <> ", "
          <> quote_str(a.value)
          <> ")"
        })
        |> string.join(", ")
      quote_str(sc.name) <> " -> Some([" <> atoms_str <> "])"
    })

  let static_list_items =
    specs.static_consts
    |> list.map(fn(sc) {
      let atoms_str =
        sc.atoms
        |> list.map(fn(a) {
          "AtomSpec("
          <> quote_str(a.slot)
          <> ", "
          <> quote_str(a.prop)
          <> ", "
          <> quote_str(a.value)
          <> ")"
        })
        |> string.join(", ")
      "#(" <> quote_str(sc.name) <> ", [" <> atoms_str <> "])"
    })

  let unset_cases =
    specs.catalog.unsets
    |> list.map(fn(u) {
      quote_str(u.name)
      <> " -> Some(["
      <> string.join(list.map(u.slots, quote_str), ", ")
      <> "])"
    })

  let unset_list_items =
    specs.catalog.unsets
    |> list.map(fn(u) {
      "#("
      <> quote_str(u.name)
      <> ", ["
      <> string.join(list.map(u.slots, quote_str), ", ")
      <> "])"
    })

  let param_util_expr = fn(u: ParamUtilSpec) {
    let params_str =
      u.params
      |> list.map(fn(p) { param_type_ctor(p.param_type) })
      |> string.join(", ")
    let targets_str =
      u.targets
      |> list.map(fn(t) {
        let cond_str = case t.conditional_non_zero {
          Some(s) -> "Some(" <> quote_str(s) <> ")"
          None -> "None"
        }
        "TargetSpec("
        <> quote_str(t.slot)
        <> ", "
        <> quote_str(t.prop)
        <> ", "
        <> cond_str
        <> ")"
      })
      |> string.join(", ")
    let reason_str = case u.dynamic.reason {
      Some(r) -> "Some(" <> quote_str(r) <> ")"
      None -> "None"
    }
    "ParamUtilSpec("
    <> quote_str(u.name)
    <> ", ["
    <> params_str
    <> "], "
    <> fmt_kind_ctor(u.fmt)
    <> ", ["
    <> targets_str
    <> "], "
    <> case u.dynamic.supported {
      True -> "True"
      False -> "False"
    }
    <> ", "
    <> reason_str
    <> ")"
  }

  let param_cases =
    specs.catalog.param_utils
    |> list.map(fn(u) {
      quote_str(u.name) <> " -> Some(" <> param_util_expr(u) <> ")"
    })

  let param_list_items =
    specs.catalog.param_utils
    |> list.map(param_util_expr)

  let exclusion_cases =
    specs.catalog.param_utils
    |> list.filter_map(fn(u) {
      case u.dynamic.supported, u.dynamic.reason {
        False, Some(r) ->
          Ok(quote_str(u.name) <> " -> Some(" <> quote_str(r) <> ")")
        _, _ -> Error(Nil)
      }
    })

  let var_setter_expr = fn(v: VarSetterSpec) {
    "VarSetterSpec("
    <> quote_str(v.name)
    <> ", "
    <> quote_str(v.var_kind)
    <> ", "
    <> fmt_kind_ctor(v.fmt)
    <> ")"
  }

  let var_setter_cases =
    specs.catalog.var_setters
    |> list.map(fn(v) {
      quote_str(v.name) <> " -> Some(" <> var_setter_expr(v) <> ")"
    })

  let cond_expr = fn(c: ConditionSpec) {
    let sel = option.unwrap(c.selector, "")
    let query = case c.category, c.token_key {
      "breakpoint", Some(k) ->
        case dict.get(specs.tokens.breakpoints, k) {
          Ok(bw) -> "(min-width: " <> bw <> ")"
          Error(Nil) -> ""
        }
      _, _ -> ""
    }
    let preset_str = case c.preset {
      Some([a, b]) -> "Some(#(" <> quote_str(a) <> ", " <> quote_str(b) <> "))"
      _ -> "None"
    }
    "ConditionSpec("
    <> quote_str(c.name)
    <> ", "
    <> quote_str(c.kind)
    <> ", "
    <> cond_category_ctor(c.category)
    <> ", "
    <> quote_str(sel)
    <> ", "
    <> quote_str(query)
    <> ", "
    <> int.to_string(c.tier)
    <> ", "
    <> int.to_string(c.arity)
    <> ", "
    <> preset_str
    <> ")"
  }

  let cond_cases =
    specs.catalog.conditions
    |> list.map(fn(c) {
      quote_str(c.name) <> " -> Some(" <> cond_expr(c) <> ")"
    })

  let cond_list_items =
    specs.catalog.conditions
    |> list.map(cond_expr)

  let c_const_cases =
    list.append(
      ordered_keywords(specs.tokens.colors.keywords)
        |> list.map(fn(p) {
          quote_str(p.0) <> " -> Some(" <> quote_str(p.1) <> ")"
        }),
      ordered_palettes(specs.tokens.colors.palettes)
        |> list.flat_map(fn(pal_pair) {
          let #(pal, shades) = pal_pair
          list.map(shades, fn(sh) {
            quote_str(pal <> "_" <> sh.0)
            <> " -> Some("
            <> quote_str(sh.1)
            <> ")"
          })
        }),
    )

  let eval_static_cases =
    specs.static_consts
    |> list.map(fn(sc) {
      let decl_expr = case sc.atoms {
        [single] -> render_atom_expr(single)
        many ->
          "ir.Many(["
          <> string.join(list.map(many, render_atom_expr), ", ")
          <> "])"
      }
      quote_str(sc.name) <> " -> Some(" <> decl_expr <> ")"
    })

  let eval_unset_cases =
    specs.catalog.unsets
    |> list.map(fn(u) {
      quote_str(u.name)
      <> " -> Some(ir.Unset(["
      <> string.join(list.map(u.slots, slot_ctor_from_id), ", ")
      <> "]))"
    })

  let unset_slots_cases =
    specs.catalog.unsets
    |> list.map(fn(u) {
      quote_str(u.name)
      <> " -> Some(["
      <> string.join(list.map(u.slots, slot_ctor_from_id), ", ")
      <> "])"
    })

  let eval_param_cases =
    specs.catalog.param_utils
    |> list.map(fn(u) {
      let pattern = case u.params {
        [p0] ->
          case p0.param_type {
            "Int" -> "[ArgInt(a0)]"
            "Float" -> "[ArgFloat(a0)]"
            "String" | "Color" -> "[ArgString(a0)]"
            "LenVar" -> "[ArgVarName(a0)]"
            _ -> "[ArgString(a0)]"
          }
        [p0, p1] ->
          case p0.param_type, p1.param_type {
            "Int", "Int" -> "[ArgInt(a0), ArgInt(a1)]"
            _, _ -> "[_, _]"
          }
        _ -> "[]"
      }
      let val_expr = case u.fmt {
        "space" -> "fmt.fmt_space(a0)"
        "px" | "border_w" -> "fmt.fmt_px(a0)"
        "rem" -> "fmt.fmt_rem(a0)"
        "pct" -> "fmt.fmt_pct(a0)"
        "frac" -> "fmt.fmt_frac(a0, a1)"
        "raw" -> "a0"
        "int" -> "int.to_string(a0)"
        "ms" -> "int.to_string(a0) <> \"ms\""
        "color" -> "a0"
        "opacity" -> "fmt.fmt_opacity(a0)"
        "grid" -> "fmt.fmt_grid(a0)"
        "span" -> "fmt.fmt_span(a0)"
        "content" -> "fmt.fmt_content(a0)"
        "len_var" -> "\"var(\" <> fmt.normalize_var_name(a0) <> \")\""
        _ -> "a0"
      }
      let body = case u.fmt == "border_w" {
        True -> {
          let zero_atoms =
            u.targets
            |> list.filter(fn(t) { option.is_none(t.conditional_non_zero) })
            |> list.map(fn(t) {
              "ir.Atom("
              <> slot_ctor_from_id(t.slot)
              <> ", "
              <> quote_str(t.prop)
              <> ", v)"
            })
          let nonzero_atoms =
            u.targets
            |> list.map(fn(t) {
              case t.conditional_non_zero {
                None ->
                  "ir.Atom("
                  <> slot_ctor_from_id(t.slot)
                  <> ", "
                  <> quote_str(t.prop)
                  <> ", v)"
                Some(lit) ->
                  "ir.Atom("
                  <> slot_ctor_from_id(t.slot)
                  <> ", "
                  <> quote_str(t.prop)
                  <> ", "
                  <> quote_str(lit)
                  <> ")"
              }
            })
          "{ let v = "
          <> val_expr
          <> " case a0 == 0 { True -> Ok(ir.Many(["
          <> string.join(zero_atoms, ", ")
          <> "])) False -> Ok(ir.Many(["
          <> string.join(nonzero_atoms, ", ")
          <> "])) } }"
        }
        False ->
          case u.targets {
            [single] ->
              "Ok(ir.Atom("
              <> slot_ctor_from_id(single.slot)
              <> ", "
              <> quote_str(single.prop)
              <> ", "
              <> val_expr
              <> "))"
            many -> {
              let atoms =
                list.map(many, fn(t) {
                  "ir.Atom("
                  <> slot_ctor_from_id(t.slot)
                  <> ", "
                  <> quote_str(t.prop)
                  <> ", v)"
                })
              "{ let v = "
              <> val_expr
              <> " Ok(ir.Many(["
              <> string.join(atoms, ", ")
              <> "])) }"
            }
          }
      }
      quote_str(u.name)
      <> " -> case args { "
      <> pattern
      <> " -> "
      <> body
      <> " _ -> Error(\"Invalid arguments for s."
      <> u.name
      <> "\") }"
    })

  let eval_var_setter_cases =
    specs.catalog.var_setters
    |> list.map(fn(v) {
      let #(pattern, val_expr) = case v.var_kind, v.fmt {
        "ColorVar", "color" -> #("[ArgVarName(vn), ArgString(val)]", "val")
        "LenVar", "px" -> #("[ArgVarName(vn), ArgInt(val)]", "fmt.fmt_px(val)")
        "LenVar", "rem" -> #(
          "[ArgVarName(vn), ArgFloat(val)]",
          "fmt.fmt_rem(val)",
        )
        "LenVar", "raw" -> #("[ArgVarName(vn), ArgString(val)]", "val")
        _, _ -> #("[_, _]", "\"\"")
      }
      quote_str(v.name)
      <> " -> case args { "
      <> pattern
      <> " -> Ok(ir.VarSet(fmt.normalize_var_name(vn), "
      <> val_expr
      <> ")) _ -> Error(\"Invalid arguments for s."
      <> v.name
      <> "\") }"
    })

  let dyn_recipe_cases =
    specs.catalog.param_utils
    |> list.filter(fn(u) { u.dynamic.supported })
    |> list.map(fn(u) {
      let params_str =
        u.params
        |> list.map(fn(p) { param_type_ctor(p.param_type) })
        |> string.join(", ")
      let targets_str =
        u.targets
        |> list.map(fn(t) {
          "DynTargetSpec("
          <> slot_ctor_from_id(t.slot)
          <> ", "
          <> quote_str(t.prop)
          <> ")"
        })
        |> string.join(", ")
      quote_str(u.name)
      <> " -> Some(DynamicRecipe("
      <> quote_str(u.name)
      <> ", ["
      <> params_str
      <> "], "
      <> fmt_kind_ctor(u.fmt)
      <> ", ["
      <> targets_str
      <> "]))"
    })

  let eval_cond_cases =
    specs.catalog.conditions
    |> list.map(fn(c) {
      case c.category, c.arity, c.preset {
        "attr_preset", 0, Some([a1, a2]) ->
          quote_str(c.name)
          <> " -> case args { [] -> Ok(ir.Cond("
          <> cond_ctor_from_kind(c.kind)
          <> "("
          <> quote_str(a1)
          <> ", "
          <> quote_str(a2)
          <> "), children)) _ -> Error(\"Invalid arguments for s."
          <> c.name
          <> "\") }"
        _, 0, _ ->
          quote_str(c.name)
          <> " -> case args { [] -> Ok(ir.Cond("
          <> cond_ctor_from_kind(c.kind)
          <> ", children)) _ -> Error(\"Invalid arguments for s."
          <> c.name
          <> "\") }"
        _, 1, _ ->
          quote_str(c.name)
          <> " -> case args { [a0] -> Ok(ir.Cond("
          <> cond_ctor_from_kind(c.kind)
          <> "(a0), children)) _ -> Error(\"Invalid arguments for s."
          <> c.name
          <> "\") }"
        _, 2, _ ->
          quote_str(c.name)
          <> " -> case args { [a0, a1] -> Ok(ir.Cond("
          <> cond_ctor_from_kind(c.kind)
          <> "(a0, a1), children)) _ -> Error(\"Invalid arguments for s."
          <> c.name
          <> "\") }"
        _, _, _ ->
          quote_str(c.name)
          <> " -> Error(\"Unsupported condition: "
          <> c.name
          <> "\")"
      }
    })

  "/// Single-source-of-truth catalog generated from `spec/lusx-catalog.json` +
/// `spec/tailwind-tokens.json`. DO NOT EDIT BY HAND.
import gleam/int
import gleam/option.{type Option, None, Some}
import lusx/internal/fmt
import lusx/internal/ir
import lusx/internal/meta

pub const catalog_version: Int = " <> int.to_string(
    specs.catalog.catalog_version,
  ) <> "

pub type SlotSpec {
  SlotSpec(id: String, shorthand: Bool, order: Int)
}

pub type AtomSpec {
  AtomSpec(slot: String, prop: String, value: String)
}

pub type TargetSpec {
  TargetSpec(slot: String, prop: String, conditional_non_zero: Option(String))
}

pub type DynTargetSpec {
  DynTargetSpec(slot: ir.Slot, prop: String)
}

pub type FmtKind {
  FmtSpace
  FmtPx
  FmtRem
  FmtPct
  FmtFrac
  FmtRaw
  FmtInt
  FmtMs
  FmtColor
  FmtOpacity
  FmtGrid
  FmtSpan
  FmtContent
  FmtLenVar
  FmtBorderW
}

pub type ParamType {
  ParamInt
  ParamFloat
  ParamString
  ParamColor
  ParamLenVar
}

pub type ParamUtilSpec {
  ParamUtilSpec(
    name: String,
    params: List(ParamType),
    fmt: FmtKind,
    targets: List(TargetSpec),
    dynamic_supported: Bool,
    exclusion_reason: Option(String),
  )
}

pub type DynamicRecipe {
  DynamicRecipe(
    name: String,
    params: List(ParamType),
    fmt: FmtKind,
    targets: List(DynTargetSpec),
  )
}

pub type VarSetterSpec {
  VarSetterSpec(name: String, var_kind: String, fmt: FmtKind)
}

pub type CondCategory {
  PseudoClass
  PseudoElem
  DarkCond
  BreakpointCond
  AtRuleCond
  AttrCond
  AttrPresetCond
}

pub type ConditionSpec {
  ConditionSpec(
    name: String,
    kind: String,
    category: CondCategory,
    selector: String,
    query: String,
    tier: Int,
    arity: Int,
    preset: Option(#(String, String)),
  )
}

pub type CArg {
  CArgString(String)
  CArgInt(Int)
  CArgFloat(Float)
}

pub type ParamArg {
  ArgInt(Int)
  ArgFloat(Float)
  ArgString(String)
  ArgVarName(String)
}

pub fn slot_from_id(id: String) -> Result(ir.Slot, Nil) {
  meta.slot_from_id(id)
}

pub fn slot_to_id(slot: ir.Slot) -> String {
  meta.slot_to_id(slot)
}

pub fn slot_order() -> List(SlotSpec) {
  [" <> string.join(slot_specs, ", ") <> "]
}

pub fn slot_index(id: String) -> Option(Int) {
  case id {
    " <> string.join(slot_idx_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn is_shorthand(id: String) -> Bool {
" <> shorthand_body <> "
}

pub fn lookup_static(name: String) -> Option(List(AtomSpec)) {
  case name {
    " <> string.join(static_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_static_const(name: String) -> Option(ir.Decl) {
  case name {
    " <> string.join(eval_static_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_unset(name: String) -> Option(ir.Decl) {
  case name {
    " <> string.join(eval_unset_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_s_const(name: String) -> Option(ir.Decl) {
  case eval_static_const(name) {
    Some(_) as hit -> hit
    None -> eval_unset(name)
  }
}

pub fn all_static_consts() -> List(#(String, List(AtomSpec))) {
  [" <> string.join(static_list_items, ", ") <> "]
}

pub fn lookup_unset(name: String) -> Option(List(String)) {
  case name {
    " <> string.join(unset_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn lookup_unset_slots(name: String) -> Option(List(ir.Slot)) {
  case name {
    " <> string.join(unset_slots_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn all_unsets() -> List(#(String, List(String))) {
  [" <> string.join(unset_list_items, ", ") <> "]
}

pub fn lookup_param_util(name: String) -> Option(ParamUtilSpec) {
  case name {
    " <> string.join(param_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn all_param_utils() -> List(ParamUtilSpec) {
  [" <> string.join(param_list_items, ", ") <> "]
}

pub fn lookup_dynamic_recipe(name: String) -> Option(DynamicRecipe) {
  case name {
    " <> string.join(dyn_recipe_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn lookup_dynamic_exclusion(name: String) -> Option(String) {
  case name {
    " <> string.join(exclusion_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn lookup_var_setter(name: String) -> Option(VarSetterSpec) {
  case name {
    " <> string.join(var_setter_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_static_param(
  name: String,
  args: List(ParamArg),
) -> Result(ir.Decl, String) {
  case name {
    " <> string.join(eval_param_cases, "\n    ") <> "
    " <> string.join(eval_var_setter_cases, "\n    ") <> "
    _ -> Error(\"Unknown s.\" <> name <> \" utility\")
  }
}

pub fn eval_c_const(name: String) -> Option(String) {
  case name {
    " <> string.join(c_const_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_c_call(name: String, args: List(CArg)) -> Result(String, String) {
  case name, args {
    \"hex\", [CArgString(v)] -> Ok(v)
    \"oklch\", [CArgFloat(l), CArgFloat(ch), CArgFloat(h)] ->
      Ok(fmt.fmt_oklch(l, ch, h))
    \"alpha\", [CArgString(css), CArgInt(pct)] ->
      Ok(fmt.fmt_color_alpha(css, pct))
    \"var\", [CArgString(vn)] ->
      Ok(\"var(\" <> fmt.normalize_var_name(vn) <> \")\")
    _, _ -> Error(\"Invalid c.\" <> name <> \" call\")
  }
}

pub fn lookup_condition(name: String) -> Option(ConditionSpec) {
  case name {
    " <> string.join(cond_cases, "\n    ") <> "
    _ -> None
  }
}

pub fn eval_condition(
  name: String,
  args: List(String),
  children: List(ir.Decl),
) -> Result(ir.Decl, String) {
  case name {
    " <> string.join(eval_cond_cases, "\n    ") <> "
    _ -> Error(\"Unknown condition s.\" <> name)
  }
}

pub fn all_conditions() -> List(ConditionSpec) {
  [" <> string.join(cond_list_items, ", ") <> "]
}

pub fn breakpoint_query(kind: String) -> Option(String) {
  meta.breakpoint_query(kind)
}

pub fn breakpoint_header(kind: String) -> Option(String) {
  meta.breakpoint_header(kind)
}
"
}

// ---------------------------------------------------------------------------
// Code Generator: src/lusx/internal/meta.gleam
// ---------------------------------------------------------------------------

fn render_meta_gleam(specs: ValidatedSpecs) -> String {
  let slot_to_id_cases =
    specs.catalog.slot_order
    |> list.map(fn(sl) {
      slot_ctor_from_id(sl.id) <> " -> " <> quote_str(sl.id)
    })

  let slot_from_id_cases =
    specs.catalog.slot_order
    |> list.map(fn(sl) {
      quote_str(sl.id) <> " -> Ok(" <> slot_ctor_from_id(sl.id) <> ")"
    })

  let slot_order_cases =
    specs.catalog.slot_order
    |> list.index_map(fn(sl, idx) {
      slot_ctor_from_id(sl.id) <> " -> " <> int.to_string(idx + 1)
    })

  let shorthand_ctors =
    specs.catalog.slot_order
    |> list.filter(fn(sl) { sl.shorthand })
    |> list.map(fn(sl) { slot_ctor_from_id(sl.id) })

  let shorthand_body = case shorthand_ctors {
    [] -> "  let _ = slot\n  False"
    _ ->
      "  case slot {\n    "
      <> string.join(shorthand_ctors, " | ")
      <> " -> True\n    _ -> False\n  }"
  }

  let bp_cases =
    specs.catalog.conditions
    |> list.filter_map(fn(c) {
      case c.category, c.token_key {
        "breakpoint", Some(k) ->
          dict.get(specs.tokens.breakpoints, k)
          |> result.map(fn(bw) {
            quote_str(c.kind)
            <> " -> Some("
            <> quote_str("(min-width: " <> bw <> ")")
            <> ")"
          })
        _, _ -> Error(Nil)
      }
    })

  let bp_header_cases =
    specs.catalog.conditions
    |> list.filter_map(fn(c) {
      case c.category, c.token_key {
        "breakpoint", Some(k) ->
          dict.get(specs.tokens.breakpoints, k)
          |> result.map(fn(bw) {
            quote_str(c.kind)
            <> " -> Some("
            <> quote_str("@media (min-width: " <> bw <> ")")
            <> ")"
          })
        _, _ -> Error(Nil)
      }
    })

  let pseudo_class_cases = {
    let from_spec =
      specs.catalog.conditions
      |> list.filter_map(fn(c) {
        case c.category {
          "pseudo_class" ->
            Ok(
              cond_ctor_from_kind(c.kind)
              <> " -> Ok(#("
              <> quote_str(option.unwrap(c.selector, ""))
              <> ", "
              <> int.to_string(c.tier - 300)
              <> "))",
            )
          _ -> Error(Nil)
        }
      })
    let spec_kinds =
      specs.catalog.conditions
      |> list.filter(fn(c) { c.category == "pseudo_class" })
      |> list.map(fn(c) { c.kind })
      |> set.from_list
    let extra =
      [#("link", ":link", 1), #("visited", ":visited", 2)]
      |> list.filter_map(fn(item) {
        case set.contains(spec_kinds, item.0) {
          True -> Error(Nil)
          False ->
            Ok(
              cond_ctor_from_kind(item.0)
              <> " -> Ok(#("
              <> quote_str(item.1)
              <> ", "
              <> int.to_string(item.2)
              <> "))",
            )
        }
      })
    list.append(extra, from_spec)
  }

  let pseudo_elem_cases =
    specs.catalog.conditions
    |> list.filter_map(fn(c) {
      case c.category {
        "pseudo_elem" ->
          Ok(
            cond_ctor_from_kind(c.kind)
            <> " -> Ok(#("
            <> quote_str(option.unwrap(c.selector, ""))
            <> ", "
            <> int.to_string(c.tier - 400)
            <> "))",
          )
        _ -> Error(Nil)
      }
    })

  let bp_meta_cases =
    specs.catalog.conditions
    |> list.filter_map(fn(c) {
      case c.category, c.token_key {
        "breakpoint", Some(k) ->
          dict.get(specs.tokens.breakpoints, k)
          |> result.map(fn(bw) {
            cond_ctor_from_kind(c.kind)
            <> " -> Ok(#("
            <> quote_str(c.kind)
            <> ", "
            <> int.to_string(c.tier)
            <> ", "
            <> quote_str("(min-width: " <> bw <> ")")
            <> "))"
          })
        _, _ -> Error(Nil)
      }
    })

  "/// Lightweight generated slot & breakpoint metadata for `fold` and `uncompiled`.
/// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import gleam/option.{type Option, None, Some}
import lusx/internal/ir

pub const catalog_version: Int = "
  <> int.to_string(specs.catalog.catalog_version)
  <> "

pub fn slot_to_id(slot: ir.Slot) -> String {
  case slot {
    "
  <> string.join(slot_to_id_cases, "\n    ")
  <> "
    ir.VarSlot(name) -> \"var:\" <> name
  }
}

pub fn slot_from_id(id: String) -> Result(ir.Slot, Nil) {
  case id {
    "
  <> string.join(slot_from_id_cases, "\n    ")
  <> "
    \"var:\" <> name -> Ok(ir.VarSlot(name))
    _ -> Error(Nil)
  }
}

pub fn slot_order_index(slot: ir.Slot) -> Int {
  case slot {
    "
  <> string.join(slot_order_cases, "\n    ")
  <> "
    ir.VarSlot(_) -> 9999
  }
}

pub fn slot_is_shorthand(slot: ir.Slot) -> Bool {
"
  <> shorthand_body
  <> "
}

pub fn breakpoint_query(kind: String) -> Option(String) {
  case kind {
    "
  <> string.join(bp_cases, "\n    ")
  <> "
    _ -> None
  }
}

pub fn breakpoint_header(kind: String) -> Option(String) {
  case kind {
    "
  <> string.join(bp_header_cases, "\n    ")
  <> "
    _ -> None
  }
}

pub fn pseudo_class_meta(cond: ir.Condition) -> Result(#(String, Int), Nil) {
  case cond {
    "
  <> string.join(pseudo_class_cases, "\n    ")
  <> "
    _ -> Error(Nil)
  }
}

pub fn pseudo_elem_meta(cond: ir.Condition) -> Result(#(String, Int), Nil) {
  case cond {
    "
  <> string.join(pseudo_elem_cases, "\n    ")
  <> "
    _ -> Error(Nil)
  }
}

pub fn breakpoint_meta(
  cond: ir.Condition,
) -> Result(#(String, Int, String), Nil) {
  case cond {
    "
  <> string.join(bp_meta_cases, "\n    ")
  <> "
    _ -> Error(Nil)
  }
}
"
}

// ---------------------------------------------------------------------------
// JS/TS Identifier Conversion & Validation
// ---------------------------------------------------------------------------

pub fn snake_to_camel(name: String) -> String {
  case string.split(name, "_") {
    [] -> ""
    [first, ..rest] -> first <> string.concat(list.map(rest, string.capitalise))
  }
}

fn is_ascii_alpha(cp: Int) -> Bool {
  { cp >= 65 && cp <= 90 } || { cp >= 97 && cp <= 122 }
}

fn is_ascii_digit(cp: Int) -> Bool {
  cp >= 48 && cp <= 57
}

fn is_js_ident_start(cp: Int) -> Bool {
  is_ascii_alpha(cp) || cp == 95 || cp == 36
}

fn is_js_ident_part(cp: Int) -> Bool {
  is_js_ident_start(cp) || is_ascii_digit(cp)
}

fn is_valid_js_ident(name: String) -> Bool {
  case string.to_utf_codepoints(name) {
    [] -> False
    [first, ..rest] ->
      is_js_ident_start(string.utf_codepoint_to_int(first))
      && list.all(rest, fn(cp) {
        is_js_ident_part(string.utf_codepoint_to_int(cp))
      })
  }
}

fn is_js_reserved_word(name: String) -> Bool {
  case name {
    "await"
    | "break"
    | "case"
    | "catch"
    | "class"
    | "const"
    | "continue"
    | "debugger"
    | "default"
    | "delete"
    | "do"
    | "else"
    | "enum"
    | "export"
    | "extends"
    | "false"
    | "finally"
    | "for"
    | "function"
    | "if"
    | "implements"
    | "import"
    | "in"
    | "instanceof"
    | "interface"
    | "let"
    | "new"
    | "null"
    | "package"
    | "private"
    | "protected"
    | "public"
    | "return"
    | "static"
    | "super"
    | "switch"
    | "this"
    | "throw"
    | "true"
    | "try"
    | "typeof"
    | "var"
    | "void"
    | "while"
    | "with"
    | "yield" -> True
    _ -> False
  }
}

fn js_s_export_pairs(catalog: CatalogSpec) -> List(#(String, String)) {
  list.flatten([
    list.map(catalog.static_consts, fn(x) { #(snake_to_camel(x.name), x.name) }),
    list.map(catalog.param_utils, fn(x) { #(snake_to_camel(x.name), x.name) }),
    list.map(catalog.unsets, fn(x) { #(snake_to_camel(x.name), x.name) }),
    list.map(catalog.var_setters, fn(x) { #(snake_to_camel(x.name), x.name) }),
    list.map(catalog.conditions, fn(x) { #(snake_to_camel(x.name), x.name) }),
  ])
}

fn js_c_export_pairs(tokens: TokensSpec) -> List(#(String, String)) {
  let builtins = [
    #("toCss", "to_css"),
    #("hex", "hex"),
    #("oklch", "oklch"),
    #("alpha", "alpha"),
    #("var", "var"),
  ]
  let keywords =
    ordered_keywords(tokens.colors.keywords)
    |> list.map(fn(p) { #(snake_to_camel(p.0), p.0) })
  let palettes =
    ordered_palettes(tokens.colors.palettes)
    |> list.flat_map(fn(pal_pair) {
      let #(pal, shades) = pal_pair
      list.map(shades, fn(sh) {
        let canonical = pal <> "_" <> sh.0
        #(snake_to_camel(canonical), canonical)
      })
    })
  list.flatten([builtins, keywords, palettes])
}

fn js_var_export_pairs() -> List(#(String, String)) {
  [
    #("colorVar", "color_var"),
    #("lenVar", "len_var"),
    #("colorVarName", "color_var_name"),
    #("lenVarName", "len_var_name"),
  ]
}

fn validate_js_exports(
  subpath: String,
  pairs: List(#(String, String)),
  allowed_reserved: set.Set(String),
) -> Result(Nil, String) {
  list.try_fold(pairs, set.new(), fn(seen, pair) {
    let #(js_name, canonical) = pair
    case is_valid_js_ident(js_name) {
      False ->
        Error(
          "Invalid JS export identifier in lusx/"
          <> subpath
          <> ": "
          <> js_name
          <> " (from "
          <> canonical
          <> ")",
        )
      True ->
        case
          is_js_reserved_word(js_name)
          && !set.contains(allowed_reserved, js_name)
        {
          True ->
            Error(
              "Reserved JS keyword export in lusx/"
              <> subpath
              <> ": "
              <> js_name
              <> " (from "
              <> canonical
              <> ")",
            )
          False ->
            case set.contains(seen, js_name) {
              True ->
                Error(
                  "Duplicate JS export name in lusx/"
                  <> subpath
                  <> ": "
                  <> js_name
                  <> " (from "
                  <> canonical
                  <> ")",
                )
              False -> Ok(set.insert(seen, js_name))
            }
        }
    }
  })
  |> result.replace(Nil)
}

// ---------------------------------------------------------------------------
// Code Generator: js/generated/c.mjs & js/generated/c.d.ts
// ---------------------------------------------------------------------------

fn render_js_c_mjs(tokens: TokensSpec) -> String {
  let header =
    "// Typed color palette and color constructors for `lusx` (JS/TS).
// GENERATED FROM `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import { colorVarName } from \"../var.mjs\";

function assertFiniteInt(n, name) {
  if (typeof n !== \"number\" || !Number.isInteger(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite integer, got ${String(n)}`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== \"number\" || !Number.isFinite(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite number, got ${String(n)}`);
  }
}

function fmtFloat(n) {
  const v = n === 0 ? 0 : n;
  return String(v).replace(\"e+\", \"e\");
}

export function toCss(color) {
  return color.css;
}

export function hex(value) {
  return Object.freeze({ css: value });
}

export function oklch(l, ch, h) {
  assertFiniteNum(l, \"oklch lightness\");
  assertFiniteNum(ch, \"oklch chroma\");
  assertFiniteNum(h, \"oklch hue\");
  return Object.freeze({
    css: `oklch(${fmtFloat(l)} ${fmtFloat(ch)} ${fmtFloat(h)})`,
  });
}

export function alpha(color, pct) {
  assertFiniteInt(pct, \"alpha\");
  const clamped = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  return Object.freeze({
    css: `color-mix(in oklab, ${color.css} ${clamped}%, transparent)`,
  });
}

function _var(token) {
  return Object.freeze({ css: `var(${colorVarName(token)})` });
}

export { _var as var };"

  let kw_section =
    "// Base Keywords\n"
    <> string.join(
      ordered_keywords(tokens.colors.keywords)
        |> list.map(fn(p) {
          "export const "
          <> snake_to_camel(p.0)
          <> " = /* @__PURE__ */ Object.freeze({ css: "
          <> quote_str(p.1)
          <> " });"
        }),
      "\n",
    )

  let pal_sections =
    ordered_palettes(tokens.colors.palettes)
    |> list.map(fn(pal_pair) {
      let #(pal, shades) = pal_pair
      let items =
        list.map(shades, fn(sh) {
          "export const "
          <> snake_to_camel(pal <> "_" <> sh.0)
          <> " = /* @__PURE__ */ Object.freeze({ css: "
          <> quote_str(sh.1)
          <> " });"
        })
      "// " <> string.capitalise(pal) <> "\n" <> string.join(items, "\n")
    })

  string.join(list.flatten([[header, kw_section], pal_sections]), "\n\n")
  <> "\n"
}

fn render_js_c_dts(tokens: TokensSpec) -> String {
  let header =
    "// Typed color palette and color constructors for `lusx` (JS/TS).
// GENERATED FROM `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import type { Color, ColorVar } from \"../types.d.ts\";

export declare function toCss(color: Color): string;
export declare function hex(value: string): Color;
export declare function oklch(l: number, ch: number, h: number): Color;
export declare function alpha(color: Color, pct: number): Color;
declare function _var(token: ColorVar): Color;
export { _var as var };"

  let kw_lines =
    ordered_keywords(tokens.colors.keywords)
    |> list.map(fn(p) {
      "export declare const " <> snake_to_camel(p.0) <> ": Color;"
    })

  let pal_lines =
    ordered_palettes(tokens.colors.palettes)
    |> list.flat_map(fn(pal_pair) {
      let #(pal, shades) = pal_pair
      list.map(shades, fn(sh) {
        "export declare const "
        <> snake_to_camel(pal <> "_" <> sh.0)
        <> ": Color;"
      })
    })

  string.join(
    [
      header,
      string.join(kw_lines, "\n"),
      string.join(pal_lines, "\n"),
    ],
    "\n\n",
  )
  <> "\n"
}

// ---------------------------------------------------------------------------
// Code Generator: js/generated/s.mjs & js/generated/s.d.ts
// ---------------------------------------------------------------------------

fn ts_type_for_param(param_type: String) -> String {
  case param_type {
    "Int" | "Float" -> "number"
    "String" -> "string"
    "Color" -> "Color"
    "LenVar" -> "LenVar"
    _ -> "string"
  }
}

fn render_js_s_param_util(u: ParamUtilSpec) -> String {
  let js_name = snake_to_camel(u.name)
  let params =
    list.map(u.params, fn(p) { #(snake_to_camel(p.name), p.param_type) })
  let arg_names = list.map(params, fn(p) { p.0 }) |> string.join(", ")
  let guards =
    list.filter_map(params, fn(p) {
      case p.1 {
        "Int" ->
          Ok("  assertFiniteInt(" <> p.0 <> ", " <> quote_str(js_name) <> ");")
        "Float" ->
          Ok("  assertFiniteNum(" <> p.0 <> ", " <> quote_str(js_name) <> ");")
        _ -> Error(Nil)
      }
    })
  let body_lines =
    list.append(guards, ["  return $gs." <> u.name <> "(" <> arg_names <> ");"])
  "export function "
  <> js_name
  <> "("
  <> arg_names
  <> ") {\n"
  <> string.join(body_lines, "\n")
  <> "\n}"
}

fn render_js_s_var_setter(v: VarSetterSpec) -> String {
  let js_name = snake_to_camel(v.name)
  case v.var_kind, v.fmt {
    "ColorVar", "color" ->
      "export function "
      <> js_name
      <> "(token, val) {\n  return $gs."
      <> v.name
      <> "(token, val);\n}"
    "LenVar", "px" ->
      "export function "
      <> js_name
      <> "(token, px) {\n  assertFiniteInt(px, "
      <> quote_str(js_name)
      <> ");\n  return $gs."
      <> v.name
      <> "(token, px);\n}"
    "LenVar", "rem" ->
      "export function "
      <> js_name
      <> "(token, rem) {\n  assertFiniteNum(rem, "
      <> quote_str(js_name)
      <> ");\n  return $gs."
      <> v.name
      <> "(token, rem);\n}"
    "LenVar", "raw" ->
      "export function "
      <> js_name
      <> "(token, raw) {\n  return $gs."
      <> v.name
      <> "(token, raw);\n}"
    _, _ -> ""
  }
}

fn render_js_s_condition(c: ConditionSpec) -> String {
  let js_name = snake_to_camel(c.name)
  case c.category, c.arity {
    _, 0 ->
      "export function "
      <> js_name
      <> "(decls) {\n  return $gs."
      <> c.name
      <> "(toList(Array.from(decls)));\n}"
    _, 1 ->
      "export function "
      <> js_name
      <> "(query, decls) {\n  return $gs."
      <> c.name
      <> "(query, toList(Array.from(decls)));\n}"
    "at_rule", 2 ->
      "export function "
      <> js_name
      <> "(name, query, decls) {\n  return $gs."
      <> c.name
      <> "(name, query, toList(Array.from(decls)));\n}"
    _, 2 ->
      "export function "
      <> js_name
      <> "(name, value, decls) {\n  return $gs."
      <> c.name
      <> "(name, value, toList(Array.from(decls)));\n}"
    _, _ -> ""
  }
}

fn render_js_s_mjs(specs: ValidatedSpecs) -> String {
  let header =
    "// Atomic CSS declarations, conditions, theme variable setters, and `unset*`
// tombstones for `lusx` (JS/TS).
// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import { toList } from \"../../build/dev/javascript/lusx/gleam.mjs\";
import * as $gs from \"../../build/dev/javascript/lusx/lusx/s.mjs\";

function assertFiniteInt(n, name) {
  if (typeof n !== \"number\" || !Number.isInteger(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite integer, got ${String(n)}`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== \"number\" || !Number.isFinite(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite number, got ${String(n)}`);
  }
}"

  let const_reexports =
    list.append(
      list.map(specs.static_consts, fn(sc) { sc.name }),
      list.map(specs.catalog.unsets, fn(u) { u.name }),
    )
    |> list.map(fn(canonical) {
      let js_name = snake_to_camel(canonical)
      case js_name == canonical {
        True -> "  " <> canonical <> ","
        False -> "  " <> canonical <> " as " <> js_name <> ","
      }
    })
  let reexport_block =
    "export {\n"
    <> string.join(const_reexports, "\n")
    <> "\n} from \"../../build/dev/javascript/lusx/lusx/s.mjs\";"

  let param_fns = list.map(specs.catalog.param_utils, render_js_s_param_util)
  let setter_fns = list.map(specs.catalog.var_setters, render_js_s_var_setter)
  let cond_fns = list.map(specs.catalog.conditions, render_js_s_condition)

  string.join(
    list.flatten([[header, reexport_block], param_fns, setter_fns, cond_fns]),
    "\n\n",
  )
  <> "\n"
}

fn render_js_s_dts(specs: ValidatedSpecs) -> String {
  let header =
    "// Atomic CSS declarations, conditions, theme variable setters, and `unset*`
// tombstones for `lusx` (JS/TS).
// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import type { Color, ColorVar, Decl, LenVar } from \"../types.d.ts\";"

  let static_lines =
    list.map(specs.static_consts, fn(sc) {
      "export declare const " <> snake_to_camel(sc.name) <> ": Decl;"
    })

  let param_lines =
    list.map(specs.catalog.param_utils, fn(u) {
      let sig =
        list.map(u.params, fn(p) {
          snake_to_camel(p.name) <> ": " <> ts_type_for_param(p.param_type)
        })
        |> string.join(", ")
      "export declare function "
      <> snake_to_camel(u.name)
      <> "("
      <> sig
      <> "): Decl;"
    })

  let unset_lines =
    list.map(specs.catalog.unsets, fn(u) {
      "export declare const " <> snake_to_camel(u.name) <> ": Decl;"
    })

  let setter_lines =
    list.map(specs.catalog.var_setters, fn(v) {
      let js_name = snake_to_camel(v.name)
      case v.var_kind, v.fmt {
        "ColorVar", "color" ->
          "export declare function "
          <> js_name
          <> "(token: ColorVar, val: Color): Decl;"
        "LenVar", "px" ->
          "export declare function "
          <> js_name
          <> "(token: LenVar, px: number): Decl;"
        "LenVar", "rem" ->
          "export declare function "
          <> js_name
          <> "(token: LenVar, rem: number): Decl;"
        "LenVar", "raw" ->
          "export declare function "
          <> js_name
          <> "(token: LenVar, raw: string): Decl;"
        _, _ -> ""
      }
    })

  let cond_lines =
    list.map(specs.catalog.conditions, fn(c) {
      let js_name = snake_to_camel(c.name)
      case c.category, c.arity {
        _, 0 ->
          "export declare function "
          <> js_name
          <> "(decls: readonly Decl[]): Decl;"
        _, 1 ->
          "export declare function "
          <> js_name
          <> "(query: string, decls: readonly Decl[]): Decl;"
        "at_rule", 2 ->
          "export declare function "
          <> js_name
          <> "(name: string, query: string, decls: readonly Decl[]): Decl;"
        _, 2 ->
          "export declare function "
          <> js_name
          <> "(name: string, value: string, decls: readonly Decl[]): Decl;"
        _, _ -> ""
      }
    })

  string.join(
    [
      header,
      string.join(static_lines, "\n"),
      string.join(param_lines, "\n"),
      string.join(unset_lines, "\n"),
      string.join(setter_lines, "\n"),
      string.join(cond_lines, "\n"),
    ],
    "\n\n",
  )
  <> "\n"
}

// ---------------------------------------------------------------------------
// Code Generator: js/generated/names.mjs
// ---------------------------------------------------------------------------

fn render_js_name_map(
  export_name: String,
  pairs: List(#(String, String)),
) -> String {
  let entries =
    list.map(pairs, fn(pair) {
      "  " <> pair.0 <> ": " <> quote_str(pair.1) <> ","
    })
  "export const "
  <> export_name
  <> " = Object.freeze({\n  __proto__: null,\n"
  <> string.join(entries, "\n")
  <> "\n});"
}

fn render_js_names_mjs(specs: ValidatedSpecs) -> String {
  let header =
    "// Canonical name lookup tables for JS/TS -> Gleam `lusx` extraction.
// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND."

  string.join(
    [
      header,
      render_js_name_map("JS_S_TO_CANONICAL", js_s_export_pairs(specs.catalog)),
      render_js_name_map("JS_C_TO_CANONICAL", js_c_export_pairs(specs.tokens)),
      render_js_name_map("JS_VAR_TO_CANONICAL", js_var_export_pairs()),
    ],
    "\n\n",
  )
  <> "\n"
}

// ---------------------------------------------------------------------------
// Pipeline & CLI
// ---------------------------------------------------------------------------

pub fn generate_all(
  tokens_src: String,
  catalog_src: String,
) -> Result(List(GeneratedFile), String) {
  use tokens <- result.try(parse_tokens(tokens_src))
  use catalog <- result.try(parse_catalog(catalog_src))
  use specs <- result.try(validate_specs(tokens, catalog))

  use c_fmt <- result.try(format_gleam(render_c_gleam(specs.tokens)))
  use s_fmt <- result.try(format_gleam(render_s_gleam(specs)))
  use meta_fmt <- result.try(format_gleam(render_meta_gleam(specs)))
  use cat_fmt <- result.try(format_gleam(render_catalog_gleam(specs)))

  let js_c_mjs = render_js_c_mjs(specs.tokens)
  let js_c_dts = render_js_c_dts(specs.tokens)
  let js_s_mjs = render_js_s_mjs(specs)
  let js_s_dts = render_js_s_dts(specs)
  let js_names_mjs = render_js_names_mjs(specs)

  Ok([
    GeneratedFile(path: out_c_path, content: c_fmt),
    GeneratedFile(path: out_s_path, content: s_fmt),
    GeneratedFile(path: out_meta_gleam_path, content: meta_fmt),
    GeneratedFile(path: out_catalog_path, content: cat_fmt),
    GeneratedFile(path: out_js_c_path, content: js_c_mjs),
    GeneratedFile(path: out_js_c_dts_path, content: js_c_dts),
    GeneratedFile(path: out_js_s_path, content: js_s_mjs),
    GeneratedFile(path: out_js_s_dts_path, content: js_s_dts),
    GeneratedFile(path: out_js_names_path, content: js_names_mjs),
  ])
}

type Mode {
  ModeWrite
  ModeCheck
  ModeDryRun
}

fn parse_mode(args: List(String)) -> Result(Mode, String) {
  case args {
    [] -> Ok(ModeWrite)
    ["--check"] -> Ok(ModeCheck)
    ["--dry-run"] -> Ok(ModeDryRun)
    _ -> Error("Usage: gleam run -m lusx_gen [-- --check | --dry-run]")
  }
}

pub fn main() -> Nil {
  let result = {
    use mode <- result.try(parse_mode(cli_args()))
    use tokens_src <- result.try(read_file(tokens_path))
    use catalog_src <- result.try(read_file(catalog_path))
    use files <- result.try(generate_all(tokens_src, catalog_src))

    case mode {
      ModeDryRun -> {
        io.println(
          "[lusx_gen] dry-run ok: validated specs and rendered "
          <> int.to_string(list.length(files))
          <> " files",
        )
        Ok(Nil)
      }
      ModeCheck -> {
        let drifted =
          list.filter(files, fn(f) {
            case file_exists(f.path), read_file(f.path) {
              True, Ok(existing) -> existing != f.content
              _, _ -> True
            }
          })
        case drifted {
          [] -> {
            io.println("[lusx_gen] catalog is up to date")
            Ok(Nil)
          }
          _ ->
            Error(
              "Catalog drift detected in: "
              <> string.join(list.map(drifted, fn(f) { f.path }), ", ")
              <> ". Run `pnpm --filter lusx run gen:catalog`.",
            )
        }
      }
      ModeWrite -> {
        use _ <- result.try(
          list.try_each(files, fn(f) { write_file(f.path, f.content) }),
        )
        io.println(
          "[lusx_gen] generated "
          <> int.to_string(list.length(files))
          <> " files",
        )
        Ok(Nil)
      }
    }
  }

  case result {
    Ok(Nil) -> Nil
    Error(msg) -> {
      print_err("[lusx_gen] ERROR: " <> msg)
      exit_code(1)
    }
  }
}
