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
import lusx/var.{type ColorVar}

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_oklch\")
fn fmt_oklch(l: Float, ch: Float, h: Float) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_color_alpha\")
fn fmt_color_alpha(css: String, pct: Int) -> String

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
  Color(fmt_oklch(l, ch, h))
}

/// Apply an opacity percentage (`0..100`) to any color using `color-mix`.
pub fn alpha(color: Color, pct: Int) -> Color {
  Color(fmt_color_alpha(color.css, pct))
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

fn render_atom_expr(a: AtomSpec) -> String {
  "Atom("
  <> quote_str(a.slot)
  <> ", "
  <> quote_str(a.prop)
  <> ", "
  <> quote_str(a.value)
  <> ")"
}

fn render_static_const_gleam(c: ResolvedStaticConst) -> String {
  case c.atoms {
    [single] ->
      "pub const " <> c.name <> ": Decl = " <> render_atom_expr(single)
    many ->
      "pub const "
      <> c.name
      <> ": Decl = Many(["
      <> string.join(list.map(many, render_atom_expr), ", ")
      <> "])"
  }
}

fn value_expr_for_param_util(u: ParamUtilSpec) -> String {
  let p0 = case u.params {
    [first, ..] -> first.name
    [] -> "n"
  }
  case u.fmt {
    "space" -> "fmt_space(" <> p0 <> ")"
    "px" | "border_w" -> "fmt_px(" <> p0 <> ")"
    "rem" -> "fmt_rem(" <> p0 <> ")"
    "pct" -> "fmt_pct(" <> p0 <> ")"
    "frac" ->
      case u.params {
        [a, b] -> "fmt_frac(" <> a.name <> ", " <> b.name <> ")"
        _ -> "fmt_frac(num, den)"
      }
    "raw" -> p0
    "int" -> "int.to_string(" <> p0 <> ")"
    "ms" -> "int.to_string(" <> p0 <> ") <> \"ms\""
    "color" -> "c.to_css(" <> p0 <> ")"
    "opacity" -> "fmt_opacity(" <> p0 <> ")"
    "grid" -> "fmt_grid(" <> p0 <> ")"
    "span" -> "fmt_span(" <> p0 <> ")"
    "content" -> "fmt_content(" <> p0 <> ")"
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
          "Atom(" <> quote_str(t.slot) <> ", " <> quote_str(t.prop) <> ", v)"
        })
      let nonzero_atoms =
        u.targets
        |> list.map(fn(t) {
          case t.conditional_non_zero {
            None ->
              "Atom("
              <> quote_str(t.slot)
              <> ", "
              <> quote_str(t.prop)
              <> ", v)"
            Some(lit) ->
              "Atom("
              <> quote_str(t.slot)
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
      <> "    True -> Many(["
      <> string.join(zero_atoms, ", ")
      <> "])\n"
      <> "    False -> Many(["
      <> string.join(nonzero_atoms, ", ")
      <> "])\n"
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
          <> "  Atom("
          <> quote_str(single.slot)
          <> ", "
          <> quote_str(single.prop)
          <> ", "
          <> val_expr
          <> ")\n"
          <> "}"
        many -> {
          let atoms =
            list.map(many, fn(t) {
              "Atom("
              <> quote_str(t.slot)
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
          <> "  Many(["
          <> string.join(atoms, ", ")
          <> "])\n"
          <> "}"
        }
      }
  }
}

fn render_unset_gleam(u: UnsetSpec) -> String {
  "pub const "
  <> u.name
  <> ": Decl = Unset(["
  <> string.join(list.map(u.slots, quote_str), ", ")
  <> "])"
}

fn render_var_setter_gleam(v: VarSetterSpec) -> String {
  case v.var_kind, v.fmt {
    "ColorVar", "color" ->
      "pub fn "
      <> v.name
      <> "(token: ColorVar, val: Color) -> Decl {\n"
      <> "  VarSet(var.color_var_name(token), c.to_css(val))\n"
      <> "}"
    "LenVar", "px" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, px: Int) -> Decl {\n"
      <> "  VarSet(var.len_var_name(token), fmt_px(px))\n"
      <> "}"
    "LenVar", "rem" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, rem: Float) -> Decl {\n"
      <> "  VarSet(var.len_var_name(token), fmt_rem(rem))\n"
      <> "}"
    "LenVar", "raw" ->
      "pub fn "
      <> v.name
      <> "(token: LenVar, raw: String) -> Decl {\n"
      <> "  VarSet(var.len_var_name(token), raw)\n"
      <> "}"
    _, _ -> ""
  }
}

fn render_condition_gleam(c: ConditionSpec) -> String {
  case c.category, c.arity, c.preset {
    "attr_preset", 0, Some([a1, a2]) ->
      "pub fn "
      <> c.name
      <> "(decls: List(Decl)) -> Decl {\n"
      <> "  Cond("
      <> quote_str(c.kind)
      <> ", "
      <> quote_str(a1)
      <> ", "
      <> quote_str(a2)
      <> ", decls)\n"
      <> "}"
    _, 0, _ ->
      "pub fn "
      <> c.name
      <> "(decls: List(Decl)) -> Decl {\n"
      <> "  Cond("
      <> quote_str(c.kind)
      <> ", \"\", \"\", decls)\n"
      <> "}"
    _, 1, _ ->
      "pub fn "
      <> c.name
      <> "(query: String, decls: List(Decl)) -> Decl {\n"
      <> "  Cond("
      <> quote_str(c.kind)
      <> ", query, \"\", decls)\n"
      <> "}"
    "at_rule", 2, _ ->
      "pub fn "
      <> c.name
      <> "(name: String, query: String, decls: List(Decl)) -> Decl {\n"
      <> "  Cond("
      <> quote_str(c.kind)
      <> ", name, query, decls)\n"
      <> "}"
    _, 2, _ ->
      "pub fn "
      <> c.name
      <> "(name: String, value: String, decls: List(Decl)) -> Decl {\n"
      <> "  Cond("
      <> quote_str(c.kind)
      <> ", name, value, decls)\n"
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
import lusx/c.{type Color}
import lusx/var.{type ColorVar, type LenVar}

/// An opaque atomic CSS declaration tree.
pub opaque type Decl {
  Atom(slot: String, prop: String, value: String)
  Many(items: List(Decl))
  Unset(slots: List(String))
  Cond(kind: String, a: String, b: String, decls: List(Decl))
  VarSet(name: String, value: String)
}

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_space\")
fn fmt_space(n: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_px\")
fn fmt_px(n: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_rem\")
fn fmt_rem(n: Float) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_pct\")
fn fmt_pct(n: Float) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_frac\")
fn fmt_frac(num: Int, den: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_opacity\")
fn fmt_opacity(n: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_grid\")
fn fmt_grid(n: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_span\")
fn fmt_span(n: Int) -> String

@external(javascript, \"../lusx_runtime_ffi.mjs\", \"__fmt_content\")
fn fmt_content(text: String) -> String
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

  Ok([
    GeneratedFile(path: out_c_path, content: c_fmt),
    GeneratedFile(path: out_s_path, content: s_fmt),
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
