/// Pure Gleam declaration folder, rule metadata builder, and stylesheet renderer.
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/order.{Eq}
import gleam/result
import gleam/string
import lusx/internal/hash
import lusx/internal/ir.{
  type Condition, type DarkMode, type Decl, type RuleMeta, type Slot,
}
import lusx/internal/meta

pub type FoldSlot {
  StaticSlot(cls: String)
  TombstoneSlot
}

pub type FoldResult {
  FoldResult(slots: List(#(String, FoldSlot)), rules: Dict(String, RuleMeta))
}

type AtRuleItem {
  AtRuleItem(header: String, tier: Int)
}

type RuleAcc {
  RuleAcc(
    outer_tier: Int,
    sub_tier: Int,
    at_rules: List(AtRuleItem),
    ancestor_prefixes: List(String),
    attr_selectors: List(String),
    pseudo_classes: List(#(String, Int)),
    pseudo_elements: List(String),
  )
}

fn escape_cond_segment(s: String) -> String {
  escape_cond_loop(string.to_graphemes(s), 0, [])
}

fn escape_cond_loop(
  chars: List(String),
  backslashes: Int,
  acc: List(String),
) -> String {
  case chars {
    [] ->
      string.concat(list.reverse(acc)) <> string.repeat("\\", backslashes * 2)
    ["\\", ..rest] -> escape_cond_loop(rest, backslashes + 1, acc)
    [">", ..rest] ->
      escape_cond_loop(rest, 0, [
        "\\>",
        string.repeat("\\", backslashes * 2),
        ..acc
      ])
    ["|", ..rest] ->
      escape_cond_loop(rest, 0, [
        "\\|",
        string.repeat("\\", backslashes * 2),
        ..acc
      ])
    [ch, ..rest] ->
      escape_cond_loop(rest, 0, [ch, string.repeat("\\", backslashes), ..acc])
  }
}

pub fn condition_key(conds: List(Condition)) -> String {
  conds
  |> list.map(fn(c) {
    case c {
      ir.Link -> "link"
      ir.Visited -> "visited"
      ir.FocusWithin -> "focus_within"
      ir.Hover -> "hover"
      ir.Focus -> "focus"
      ir.FocusVisible -> "focus_visible"
      ir.Active -> "active"
      ir.Disabled -> "disabled"
      ir.Checked -> "checked"
      ir.Before -> "before"
      ir.After -> "after"
      ir.Placeholder -> "placeholder"
      ir.Dark -> "dark"
      ir.Sm -> "sm"
      ir.Md -> "md"
      ir.Lg -> "lg"
      ir.Xl -> "xl"
      ir.Xl2 -> "xl2"
      ir.Media(query) -> "media:" <> escape_cond_segment(query)
      ir.Container(name, query) ->
        "container:"
        <> escape_cond_segment(name)
        <> ":"
        <> escape_cond_segment(query)
      ir.Data(name, value) ->
        "data:"
        <> escape_cond_segment(name)
        <> "="
        <> escape_cond_segment(value)
      ir.Aria(name, value) ->
        "aria:"
        <> escape_cond_segment(name)
        <> "="
        <> escape_cond_segment(value)
    }
  })
  |> string.join(">")
}

pub fn make_slot_key(conds: List(Condition), slot: Slot) -> String {
  let sid = meta.slot_to_id(slot)
  case condition_key(conds) {
    "" -> sid
    ck -> ck <> "|" <> sid
  }
}

fn escape_attr_value(value: String) -> String {
  value
  |> string.replace("\\", "\\\\")
  |> string.replace("\"", "\\\"")
}

fn apply_condition(
  acc: RuleAcc,
  cond: Condition,
  dark_mode: DarkMode,
) -> RuleAcc {
  case meta.pseudo_class_meta(cond) {
    Ok(#(sel, sub_id)) -> {
      let t = 300 + sub_id
      let #(outer, sub) = case acc.outer_tier < 300 {
        True -> #(t, acc.sub_tier)
        False ->
          case acc.outer_tier < 500 {
            True -> #(int.max(acc.outer_tier, t), acc.sub_tier)
            False -> #(acc.outer_tier, int.max(acc.sub_tier, t))
          }
      }
      RuleAcc(..acc, outer_tier: outer, sub_tier: sub, pseudo_classes: [
        #(sel, sub_id),
        ..acc.pseudo_classes
      ])
    }
    Error(Nil) ->
      case cond {
        ir.Data(name, value) -> add_attr_cond(acc, "data", name, value)
        ir.Aria(name, value) -> add_attr_cond(acc, "aria", name, value)
        _ ->
          case meta.pseudo_elem_meta(cond) {
            Ok(#(sel, sub_id)) -> {
              let t = 400 + sub_id
              let #(outer, sub) = case acc.outer_tier < 400 {
                True -> #(t, acc.sub_tier)
                False ->
                  case acc.outer_tier >= 500 {
                    True -> #(acc.outer_tier, int.max(acc.sub_tier, t))
                    False -> #(acc.outer_tier, acc.sub_tier)
                  }
              }
              RuleAcc(..acc, outer_tier: outer, sub_tier: sub, pseudo_elements: [
                sel,
                ..acc.pseudo_elements
              ])
            }
            Error(Nil) ->
              case cond {
                ir.Dark -> apply_dark_cond(acc, dark_mode)
                ir.Media(query) -> apply_at_rule(acc, "@media " <> query, 600)
                ir.Container(name, query) -> {
                  let header = case name {
                    "" -> "@container " <> query
                    _ -> "@container " <> name <> " " <> query
                  }
                  apply_at_rule(acc, header, 620)
                }
                _ ->
                  case meta.breakpoint_meta(cond) {
                    Ok(#(_kind, tier, query)) ->
                      apply_at_rule(acc, "@media " <> query, tier)
                    Error(Nil) -> acc
                  }
              }
          }
      }
  }
}

fn add_attr_cond(
  acc: RuleAcc,
  prefix: String,
  name: String,
  value: String,
) -> RuleAcc {
  let attr_name = prefix <> "-" <> name
  let sel = case value {
    "" -> "[" <> attr_name <> "]"
    _ -> "[" <> attr_name <> "=\"" <> escape_attr_value(value) <> "\"]"
  }
  let #(outer, sub) = case acc.outer_tier < 350 {
    True -> #(350, acc.sub_tier)
    False ->
      case acc.outer_tier >= 500 {
        True -> #(acc.outer_tier, int.max(acc.sub_tier, 350))
        False -> #(acc.outer_tier, acc.sub_tier)
      }
  }
  RuleAcc(..acc, outer_tier: outer, sub_tier: sub, attr_selectors: [
    sel,
    ..acc.attr_selectors
  ])
}

fn apply_dark_cond(acc: RuleAcc, dark_mode: DarkMode) -> RuleAcc {
  case dark_mode {
    ir.DarkClass -> apply_ancestor_dark(acc, ".dark ")
    ir.DarkSelector(sel) -> apply_ancestor_dark(acc, sel <> " ")
    ir.DarkMedia -> {
      let #(outer, sub) = case acc.outer_tier < 505 {
        True -> {
          let next_sub = case acc.outer_tier >= 300 {
            True -> int.max(acc.sub_tier, acc.outer_tier)
            False -> acc.sub_tier
          }
          #(505, next_sub)
        }
        False -> #(acc.outer_tier, acc.sub_tier)
      }
      RuleAcc(..acc, outer_tier: outer, sub_tier: sub, at_rules: [
        AtRuleItem("@media (prefers-color-scheme: dark)", 505),
        ..acc.at_rules
      ])
    }
  }
}

fn apply_ancestor_dark(acc: RuleAcc, prefix: String) -> RuleAcc {
  let #(outer, sub) = case acc.outer_tier < 370 {
    True -> #(370, acc.sub_tier)
    False ->
      case acc.outer_tier >= 500 {
        True -> #(acc.outer_tier, int.max(acc.sub_tier, 370))
        False -> #(acc.outer_tier, acc.sub_tier)
      }
  }
  RuleAcc(..acc, outer_tier: outer, sub_tier: sub, ancestor_prefixes: [
    prefix,
    ..acc.ancestor_prefixes
  ])
}

fn apply_at_rule(acc: RuleAcc, header: String, tier: Int) -> RuleAcc {
  let #(outer, sub) = case acc.outer_tier < tier {
    True -> {
      let next_sub = case acc.outer_tier >= 300 && acc.outer_tier < 500 {
        True -> int.max(acc.sub_tier, acc.outer_tier)
        False -> acc.sub_tier
      }
      #(tier, next_sub)
    }
    False -> #(acc.outer_tier, acc.sub_tier)
  }
  RuleAcc(..acc, outer_tier: outer, sub_tier: sub, at_rules: [
    AtRuleItem(header, tier),
    ..acc.at_rules
  ])
}

pub fn compute_rule_meta(
  conds: List(Condition),
  slot: Slot,
  prop: String,
  value: String,
  dark_mode: DarkMode,
) -> RuleMeta {
  let ck = condition_key(conds)
  let canonical_key = ck <> "|" <> prop <> "|" <> value
  let cls = hash.hash_class(canonical_key)

  let base_tier = case string.starts_with(prop, "--") {
    True -> 0
    False ->
      case meta.slot_is_shorthand(slot) {
        True -> 100
        False -> 200
      }
  }

  let init =
    RuleAcc(
      outer_tier: base_tier,
      sub_tier: 0,
      at_rules: [],
      ancestor_prefixes: [],
      attr_selectors: [],
      pseudo_classes: [],
      pseudo_elements: [],
    )

  let acc =
    list.fold(conds, init, fn(a, cond) { apply_condition(a, cond, dark_mode) })

  let sorted_pseudo_classes =
    acc.pseudo_classes
    |> list.reverse
    |> list.sort(fn(a, b) { int.compare(a.1, b.1) })
    |> list.map(fn(p) { p.0 })
    |> string.join("")

  let sorted_attrs =
    acc.attr_selectors
    |> list.reverse
    |> list.sort(string.compare)
    |> string.join("")

  let pseudo_elems =
    acc.pseudo_elements
    |> list.reverse
    |> string.join("")

  let ancestor_prefix =
    acc.ancestor_prefixes
    |> list.reverse
    |> string.join("")

  let sorted_at_rules =
    acc.at_rules
    |> list.reverse
    |> list.sort(fn(a, b) {
      case int.compare(a.tier, b.tier) {
        Eq -> string.compare(a.header, b.header)
        ord -> ord
      }
    })

  let selector =
    ancestor_prefix
    <> "."
    <> cls
    <> sorted_attrs
    <> sorted_pseudo_classes
    <> pseudo_elems

  let base_css = selector <> "{" <> prop <> ":" <> value <> "}"
  let css =
    list.fold_right(sorted_at_rules, base_css, fn(inner, ar) {
      ar.header <> "{" <> inner <> "}"
    })

  ir.RuleMeta(
    canonical_key: canonical_key,
    cls: cls,
    slot_key: make_slot_key(conds, slot),
    outer_tier: acc.outer_tier,
    sub_tier: acc.sub_tier,
    slot_order: meta.slot_order_index(slot),
    css: css,
  )
}

type FoldAcc {
  FoldAcc(
    slot_map: Dict(String, FoldSlot),
    key_order_rev: List(String),
    rules: Dict(String, RuleMeta),
  )
}

fn put_slot(acc: FoldAcc, key: String, val: FoldSlot) -> FoldAcc {
  let next_order = case dict.has_key(acc.slot_map, key) {
    True -> acc.key_order_rev
    False -> [key, ..acc.key_order_rev]
  }
  FoldAcc(
    ..acc,
    slot_map: dict.insert(acc.slot_map, key, val),
    key_order_rev: next_order,
  )
}

fn walk_decl(
  acc: FoldAcc,
  decl: Decl,
  conds: List(Condition),
  dark_mode: DarkMode,
) -> FoldAcc {
  case decl {
    ir.Atom(slot, prop, value) -> {
      let meta = compute_rule_meta(conds, slot, prop, value, dark_mode)
      let acc = put_slot(acc, meta.slot_key, StaticSlot(meta.cls))
      FoldAcc(..acc, rules: dict.insert(acc.rules, meta.canonical_key, meta))
    }
    ir.Many(items) ->
      list.fold(items, acc, fn(a, item) { walk_decl(a, item, conds, dark_mode) })
    ir.Unset(slots) ->
      list.fold(slots, acc, fn(a, slot) {
        put_slot(a, make_slot_key(conds, slot), TombstoneSlot)
      })
    ir.Cond(cond, children) -> {
      let next_conds = list.append(conds, [cond])
      list.fold(children, acc, fn(a, child) {
        walk_decl(a, child, next_conds, dark_mode)
      })
    }
    ir.VarSet(name, value) -> {
      let meta =
        compute_rule_meta(conds, ir.VarSlot(name), name, value, dark_mode)
      let acc = put_slot(acc, meta.slot_key, StaticSlot(meta.cls))
      FoldAcc(..acc, rules: dict.insert(acc.rules, meta.canonical_key, meta))
    }
  }
}

pub fn fold_decls(decls: List(Decl), dark_mode: DarkMode) -> FoldResult {
  let init = FoldAcc(slot_map: dict.new(), key_order_rev: [], rules: dict.new())
  let final =
    list.fold(decls, init, fn(acc, d) { walk_decl(acc, d, [], dark_mode) })
  let ordered_slots =
    final.key_order_rev
    |> list.reverse
    |> list.filter_map(fn(k) {
      dict.get(final.slot_map, k)
      |> result.map(fn(v) { #(k, v) })
    })
  FoldResult(slots: ordered_slots, rules: final.rules)
}

pub fn render_stylesheet(rules: List(RuleMeta)) -> String {
  let deduped =
    list.fold(rules, dict.new(), fn(acc, r) {
      dict.insert(acc, r.canonical_key, r)
    })
    |> dict.values
    |> list.sort(fn(a, b) {
      case int.compare(a.outer_tier, b.outer_tier) {
        Eq ->
          case int.compare(a.sub_tier, b.sub_tier) {
            Eq ->
              case int.compare(a.slot_order, b.slot_order) {
                Eq -> string.compare(a.cls, b.cls)
                ord -> ord
              }
            ord -> ord
          }
        ord -> ord
      }
    })
  deduped
  |> list.map(fn(r) { r.css })
  |> string.join("\n")
}
