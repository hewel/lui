/// Single-source-of-truth catalog generated from `spec/lusx-catalog.json` +
/// `spec/tailwind-tokens.json`. DO NOT EDIT BY HAND.
import gleam/int
import gleam/option.{type Option, None, Some}
import lusx/internal/fmt
import lusx/internal/ir
import lusx/internal/meta

pub const catalog_version: Int = 1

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
  [
    SlotSpec("display", False, 1),
    SlotSpec("box_sizing", False, 2),
    SlotSpec("flex_dir", False, 3),
    SlotSpec("flex_wrap", False, 4),
    SlotSpec("flex", True, 5),
    SlotSpec("flex_grow", False, 6),
    SlotSpec("flex_shrink", False, 7),
    SlotSpec("items", False, 8),
    SlotSpec("self", False, 9),
    SlotSpec("justify", False, 10),
    SlotSpec("grid_cols", False, 11),
    SlotSpec("grid_rows", False, 12),
    SlotSpec("col_span", False, 13),
    SlotSpec("row_span", False, 14),
    SlotSpec("row_gap", False, 15),
    SlotSpec("col_gap", False, 16),
    SlotSpec("pos", False, 17),
    SlotSpec("top", False, 18),
    SlotSpec("right", False, 19),
    SlotSpec("bottom", False, 20),
    SlotSpec("left", False, 21),
    SlotSpec("z", False, 22),
    SlotSpec("pt", False, 23),
    SlotSpec("pr", False, 24),
    SlotSpec("pb", False, 25),
    SlotSpec("pl", False, 26),
    SlotSpec("mt", False, 27),
    SlotSpec("mr", False, 28),
    SlotSpec("mb", False, 29),
    SlotSpec("ml", False, 30),
    SlotSpec("w", False, 31),
    SlotSpec("h", False, 32),
    SlotSpec("min_w", False, 33),
    SlotSpec("min_h", False, 34),
    SlotSpec("max_w", False, 35),
    SlotSpec("max_h", False, 36),
    SlotSpec("color", False, 37),
    SlotSpec("font_size", False, 38),
    SlotSpec("line_height", False, 39),
    SlotSpec("font_weight", False, 40),
    SlotSpec("text_align", False, 41),
    SlotSpec("text_decor", False, 42),
    SlotSpec("tracking", False, 43),
    SlotSpec("text_overflow", False, 44),
    SlotSpec("white_space", False, 45),
    SlotSpec("bg", False, 46),
    SlotSpec("btw", False, 47),
    SlotSpec("brw", False, 48),
    SlotSpec("bbw", False, 49),
    SlotSpec("blw", False, 50),
    SlotSpec("border_style", False, 51),
    SlotSpec("border_color", False, 52),
    SlotSpec("rtl", False, 53),
    SlotSpec("rtr", False, 54),
    SlotSpec("rbr", False, 55),
    SlotSpec("rbl", False, 56),
    SlotSpec("shadow", False, 57),
    SlotSpec("opacity", False, 58),
    SlotSpec("overflow", True, 59),
    SlotSpec("overflow_x", False, 60),
    SlotSpec("overflow_y", False, 61),
    SlotSpec("cursor", False, 62),
    SlotSpec("user_select", False, 63),
    SlotSpec("pointer_events", False, 64),
    SlotSpec("trans_prop", False, 65),
    SlotSpec("trans_ease", False, 66),
    SlotSpec("trans_dur", False, 67),
    SlotSpec("content", False, 68),
  ]
}

pub fn slot_index(id: String) -> Option(Int) {
  case id {
    "display" -> Some(1)
    "box_sizing" -> Some(2)
    "flex_dir" -> Some(3)
    "flex_wrap" -> Some(4)
    "flex" -> Some(5)
    "flex_grow" -> Some(6)
    "flex_shrink" -> Some(7)
    "items" -> Some(8)
    "self" -> Some(9)
    "justify" -> Some(10)
    "grid_cols" -> Some(11)
    "grid_rows" -> Some(12)
    "col_span" -> Some(13)
    "row_span" -> Some(14)
    "row_gap" -> Some(15)
    "col_gap" -> Some(16)
    "pos" -> Some(17)
    "top" -> Some(18)
    "right" -> Some(19)
    "bottom" -> Some(20)
    "left" -> Some(21)
    "z" -> Some(22)
    "pt" -> Some(23)
    "pr" -> Some(24)
    "pb" -> Some(25)
    "pl" -> Some(26)
    "mt" -> Some(27)
    "mr" -> Some(28)
    "mb" -> Some(29)
    "ml" -> Some(30)
    "w" -> Some(31)
    "h" -> Some(32)
    "min_w" -> Some(33)
    "min_h" -> Some(34)
    "max_w" -> Some(35)
    "max_h" -> Some(36)
    "color" -> Some(37)
    "font_size" -> Some(38)
    "line_height" -> Some(39)
    "font_weight" -> Some(40)
    "text_align" -> Some(41)
    "text_decor" -> Some(42)
    "tracking" -> Some(43)
    "text_overflow" -> Some(44)
    "white_space" -> Some(45)
    "bg" -> Some(46)
    "btw" -> Some(47)
    "brw" -> Some(48)
    "bbw" -> Some(49)
    "blw" -> Some(50)
    "border_style" -> Some(51)
    "border_color" -> Some(52)
    "rtl" -> Some(53)
    "rtr" -> Some(54)
    "rbr" -> Some(55)
    "rbl" -> Some(56)
    "shadow" -> Some(57)
    "opacity" -> Some(58)
    "overflow" -> Some(59)
    "overflow_x" -> Some(60)
    "overflow_y" -> Some(61)
    "cursor" -> Some(62)
    "user_select" -> Some(63)
    "pointer_events" -> Some(64)
    "trans_prop" -> Some(65)
    "trans_ease" -> Some(66)
    "trans_dur" -> Some(67)
    "content" -> Some(68)
    _ -> None
  }
}

pub fn is_shorthand(id: String) -> Bool {
  case id {
    "flex" | "overflow" -> True
    _ -> False
  }
}

pub fn lookup_static(name: String) -> Option(List(AtomSpec)) {
  case name {
    "block" -> Some([AtomSpec("display", "display", "block")])
    "inline_block" -> Some([AtomSpec("display", "display", "inline-block")])
    "inline" -> Some([AtomSpec("display", "display", "inline")])
    "flex" -> Some([AtomSpec("display", "display", "flex")])
    "inline_flex" -> Some([AtomSpec("display", "display", "inline-flex")])
    "grid" -> Some([AtomSpec("display", "display", "grid")])
    "inline_grid" -> Some([AtomSpec("display", "display", "inline-grid")])
    "contents" -> Some([AtomSpec("display", "display", "contents")])
    "hidden" -> Some([AtomSpec("display", "display", "none")])
    "box_border" -> Some([AtomSpec("box_sizing", "box-sizing", "border-box")])
    "box_content" -> Some([AtomSpec("box_sizing", "box-sizing", "content-box")])
    "flex_row" -> Some([AtomSpec("flex_dir", "flex-direction", "row")])
    "flex_row_reverse" ->
      Some([AtomSpec("flex_dir", "flex-direction", "row-reverse")])
    "flex_col" -> Some([AtomSpec("flex_dir", "flex-direction", "column")])
    "flex_col_reverse" ->
      Some([AtomSpec("flex_dir", "flex-direction", "column-reverse")])
    "flex_wrap" -> Some([AtomSpec("flex_wrap", "flex-wrap", "wrap")])
    "flex_nowrap" -> Some([AtomSpec("flex_wrap", "flex-wrap", "nowrap")])
    "flex_1" -> Some([AtomSpec("flex", "flex", "1 1 0%")])
    "flex_auto" -> Some([AtomSpec("flex", "flex", "1 1 auto")])
    "flex_none" -> Some([AtomSpec("flex", "flex", "none")])
    "grow" -> Some([AtomSpec("flex_grow", "flex-grow", "1")])
    "grow_0" -> Some([AtomSpec("flex_grow", "flex-grow", "0")])
    "shrink" -> Some([AtomSpec("flex_shrink", "flex-shrink", "1")])
    "shrink_0" -> Some([AtomSpec("flex_shrink", "flex-shrink", "0")])
    "items_start" -> Some([AtomSpec("items", "align-items", "flex-start")])
    "items_center" -> Some([AtomSpec("items", "align-items", "center")])
    "items_end" -> Some([AtomSpec("items", "align-items", "flex-end")])
    "items_stretch" -> Some([AtomSpec("items", "align-items", "stretch")])
    "items_baseline" -> Some([AtomSpec("items", "align-items", "baseline")])
    "self_auto" -> Some([AtomSpec("self", "align-self", "auto")])
    "self_start" -> Some([AtomSpec("self", "align-self", "flex-start")])
    "self_center" -> Some([AtomSpec("self", "align-self", "center")])
    "self_end" -> Some([AtomSpec("self", "align-self", "flex-end")])
    "self_stretch" -> Some([AtomSpec("self", "align-self", "stretch")])
    "justify_start" ->
      Some([AtomSpec("justify", "justify-content", "flex-start")])
    "justify_center" -> Some([AtomSpec("justify", "justify-content", "center")])
    "justify_end" -> Some([AtomSpec("justify", "justify-content", "flex-end")])
    "justify_between" ->
      Some([AtomSpec("justify", "justify-content", "space-between")])
    "justify_around" ->
      Some([AtomSpec("justify", "justify-content", "space-around")])
    "justify_evenly" ->
      Some([AtomSpec("justify", "justify-content", "space-evenly")])
    "relative" -> Some([AtomSpec("pos", "position", "relative")])
    "absolute" -> Some([AtomSpec("pos", "position", "absolute")])
    "fixed" -> Some([AtomSpec("pos", "position", "fixed")])
    "sticky" -> Some([AtomSpec("pos", "position", "sticky")])
    "m_auto" ->
      Some([
        AtomSpec("mt", "margin-top", "auto"),
        AtomSpec("mr", "margin-right", "auto"),
        AtomSpec("mb", "margin-bottom", "auto"),
        AtomSpec("ml", "margin-left", "auto"),
      ])
    "mx_auto" ->
      Some([
        AtomSpec("ml", "margin-left", "auto"),
        AtomSpec("mr", "margin-right", "auto"),
      ])
    "ml_auto" -> Some([AtomSpec("ml", "margin-left", "auto")])
    "mr_auto" -> Some([AtomSpec("mr", "margin-right", "auto")])
    "w_full" -> Some([AtomSpec("w", "width", "100%")])
    "w_screen" -> Some([AtomSpec("w", "width", "100vw")])
    "w_auto" -> Some([AtomSpec("w", "width", "auto")])
    "w_fit" -> Some([AtomSpec("w", "width", "fit-content")])
    "w_min" -> Some([AtomSpec("w", "width", "min-content")])
    "w_max" -> Some([AtomSpec("w", "width", "max-content")])
    "h_full" -> Some([AtomSpec("h", "height", "100%")])
    "h_screen" -> Some([AtomSpec("h", "height", "100vh")])
    "h_dvh" -> Some([AtomSpec("h", "height", "100dvh")])
    "h_auto" -> Some([AtomSpec("h", "height", "auto")])
    "h_fit" -> Some([AtomSpec("h", "height", "fit-content")])
    "max_w_md" -> Some([AtomSpec("max_w", "max-width", "28rem")])
    "max_w_lg" -> Some([AtomSpec("max_w", "max-width", "32rem")])
    "max_w_xl" -> Some([AtomSpec("max_w", "max-width", "36rem")])
    "max_w_full" -> Some([AtomSpec("max_w", "max-width", "100%")])
    "text_xs" ->
      Some([
        AtomSpec("font_size", "font-size", "0.75rem"),
        AtomSpec("line_height", "line-height", "calc(1 / 0.75)"),
      ])
    "text_sm" ->
      Some([
        AtomSpec("font_size", "font-size", "0.875rem"),
        AtomSpec("line_height", "line-height", "calc(1.25 / 0.875)"),
      ])
    "text_base" ->
      Some([
        AtomSpec("font_size", "font-size", "1rem"),
        AtomSpec("line_height", "line-height", "calc(1.5 / 1)"),
      ])
    "text_lg" ->
      Some([
        AtomSpec("font_size", "font-size", "1.125rem"),
        AtomSpec("line_height", "line-height", "calc(1.75 / 1.125)"),
      ])
    "text_xl" ->
      Some([
        AtomSpec("font_size", "font-size", "1.25rem"),
        AtomSpec("line_height", "line-height", "calc(1.75 / 1.25)"),
      ])
    "text_2xl" ->
      Some([
        AtomSpec("font_size", "font-size", "1.5rem"),
        AtomSpec("line_height", "line-height", "calc(2 / 1.5)"),
      ])
    "text_3xl" ->
      Some([
        AtomSpec("font_size", "font-size", "1.875rem"),
        AtomSpec("line_height", "line-height", "calc(2.25 / 1.875)"),
      ])
    "leading_none" -> Some([AtomSpec("line_height", "line-height", "1")])
    "leading_tight" -> Some([AtomSpec("line_height", "line-height", "1.25")])
    "leading_normal" -> Some([AtomSpec("line_height", "line-height", "1.5")])
    "leading_relaxed" -> Some([AtomSpec("line_height", "line-height", "1.625")])
    "font_normal" -> Some([AtomSpec("font_weight", "font-weight", "400")])
    "font_medium" -> Some([AtomSpec("font_weight", "font-weight", "500")])
    "font_semibold" -> Some([AtomSpec("font_weight", "font-weight", "600")])
    "font_bold" -> Some([AtomSpec("font_weight", "font-weight", "700")])
    "text_left" -> Some([AtomSpec("text_align", "text-align", "left")])
    "text_center" -> Some([AtomSpec("text_align", "text-align", "center")])
    "text_right" -> Some([AtomSpec("text_align", "text-align", "right")])
    "text_justify" -> Some([AtomSpec("text_align", "text-align", "justify")])
    "underline" ->
      Some([AtomSpec("text_decor", "text-decoration-line", "underline")])
    "no_underline" ->
      Some([AtomSpec("text_decor", "text-decoration-line", "none")])
    "tracking_tight" ->
      Some([AtomSpec("tracking", "letter-spacing", "-0.025em")])
    "tracking_normal" -> Some([AtomSpec("tracking", "letter-spacing", "0em")])
    "tracking_wide" -> Some([AtomSpec("tracking", "letter-spacing", "0.025em")])
    "truncate" ->
      Some([
        AtomSpec("overflow", "overflow", "hidden"),
        AtomSpec("text_overflow", "text-overflow", "ellipsis"),
        AtomSpec("white_space", "white-space", "nowrap"),
      ])
    "border" ->
      Some([
        AtomSpec("btw", "border-top-width", "1px"),
        AtomSpec("brw", "border-right-width", "1px"),
        AtomSpec("bbw", "border-bottom-width", "1px"),
        AtomSpec("blw", "border-left-width", "1px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_0" ->
      Some([
        AtomSpec("btw", "border-top-width", "0"),
        AtomSpec("brw", "border-right-width", "0"),
        AtomSpec("bbw", "border-bottom-width", "0"),
        AtomSpec("blw", "border-left-width", "0"),
      ])
    "border_2" ->
      Some([
        AtomSpec("btw", "border-top-width", "2px"),
        AtomSpec("brw", "border-right-width", "2px"),
        AtomSpec("bbw", "border-bottom-width", "2px"),
        AtomSpec("blw", "border-left-width", "2px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_4" ->
      Some([
        AtomSpec("btw", "border-top-width", "4px"),
        AtomSpec("brw", "border-right-width", "4px"),
        AtomSpec("bbw", "border-bottom-width", "4px"),
        AtomSpec("blw", "border-left-width", "4px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_t" ->
      Some([
        AtomSpec("btw", "border-top-width", "1px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_r" ->
      Some([
        AtomSpec("brw", "border-right-width", "1px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_b" ->
      Some([
        AtomSpec("bbw", "border-bottom-width", "1px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "border_l" ->
      Some([
        AtomSpec("blw", "border-left-width", "1px"),
        AtomSpec("border_style", "border-style", "solid"),
      ])
    "rounded_none" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0"),
        AtomSpec("rtr", "border-top-right-radius", "0"),
        AtomSpec("rbr", "border-bottom-right-radius", "0"),
        AtomSpec("rbl", "border-bottom-left-radius", "0"),
      ])
    "rounded_sm" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0.25rem"),
        AtomSpec("rtr", "border-top-right-radius", "0.25rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "0.25rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "0.25rem"),
      ])
    "rounded" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0.25rem"),
        AtomSpec("rtr", "border-top-right-radius", "0.25rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "0.25rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "0.25rem"),
      ])
    "rounded_md" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0.375rem"),
        AtomSpec("rtr", "border-top-right-radius", "0.375rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "0.375rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "0.375rem"),
      ])
    "rounded_lg" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0.5rem"),
        AtomSpec("rtr", "border-top-right-radius", "0.5rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "0.5rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "0.5rem"),
      ])
    "rounded_xl" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "0.75rem"),
        AtomSpec("rtr", "border-top-right-radius", "0.75rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "0.75rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "0.75rem"),
      ])
    "rounded_2xl" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "1rem"),
        AtomSpec("rtr", "border-top-right-radius", "1rem"),
        AtomSpec("rbr", "border-bottom-right-radius", "1rem"),
        AtomSpec("rbl", "border-bottom-left-radius", "1rem"),
      ])
    "rounded_full" ->
      Some([
        AtomSpec("rtl", "border-top-left-radius", "9999px"),
        AtomSpec("rtr", "border-top-right-radius", "9999px"),
        AtomSpec("rbr", "border-bottom-right-radius", "9999px"),
        AtomSpec("rbl", "border-bottom-left-radius", "9999px"),
      ])
    "shadow_none" -> Some([AtomSpec("shadow", "box-shadow", "none")])
    "shadow_sm" ->
      Some([
        AtomSpec(
          "shadow",
          "box-shadow",
          "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
        ),
      ])
    "shadow" ->
      Some([
        AtomSpec(
          "shadow",
          "box-shadow",
          "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
        ),
      ])
    "shadow_md" ->
      Some([
        AtomSpec(
          "shadow",
          "box-shadow",
          "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
        ),
      ])
    "shadow_lg" ->
      Some([
        AtomSpec(
          "shadow",
          "box-shadow",
          "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)",
        ),
      ])
    "shadow_xl" ->
      Some([
        AtomSpec(
          "shadow",
          "box-shadow",
          "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)",
        ),
      ])
    "overflow_hidden" -> Some([AtomSpec("overflow", "overflow", "hidden")])
    "overflow_auto" -> Some([AtomSpec("overflow", "overflow", "auto")])
    "overflow_scroll" -> Some([AtomSpec("overflow", "overflow", "scroll")])
    "overflow_visible" -> Some([AtomSpec("overflow", "overflow", "visible")])
    "overflow_x_auto" -> Some([AtomSpec("overflow_x", "overflow-x", "auto")])
    "overflow_y_auto" -> Some([AtomSpec("overflow_y", "overflow-y", "auto")])
    "cursor_pointer" -> Some([AtomSpec("cursor", "cursor", "pointer")])
    "cursor_default" -> Some([AtomSpec("cursor", "cursor", "default")])
    "cursor_not_allowed" -> Some([AtomSpec("cursor", "cursor", "not-allowed")])
    "select_none" -> Some([AtomSpec("user_select", "user-select", "none")])
    "pointer_events_none" ->
      Some([AtomSpec("pointer_events", "pointer-events", "none")])
    "pointer_events_auto" ->
      Some([AtomSpec("pointer_events", "pointer-events", "auto")])
    "transition" ->
      Some([
        AtomSpec(
          "trans_prop",
          "transition-property",
          "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter",
        ),
        AtomSpec(
          "trans_ease",
          "transition-timing-function",
          "cubic-bezier(0.4, 0, 0.2, 1)",
        ),
        AtomSpec("trans_dur", "transition-duration", "150ms"),
      ])
    "transition_colors" ->
      Some([
        AtomSpec(
          "trans_prop",
          "transition-property",
          "color, background-color, border-color, text-decoration-color, fill, stroke",
        ),
        AtomSpec(
          "trans_ease",
          "transition-timing-function",
          "cubic-bezier(0.4, 0, 0.2, 1)",
        ),
        AtomSpec("trans_dur", "transition-duration", "150ms"),
      ])
    _ -> None
  }
}

pub fn eval_static_const(name: String) -> Option(ir.Decl) {
  case name {
    "block" -> Some(ir.Atom(ir.Display, "display", "block"))
    "inline_block" -> Some(ir.Atom(ir.Display, "display", "inline-block"))
    "inline" -> Some(ir.Atom(ir.Display, "display", "inline"))
    "flex" -> Some(ir.Atom(ir.Display, "display", "flex"))
    "inline_flex" -> Some(ir.Atom(ir.Display, "display", "inline-flex"))
    "grid" -> Some(ir.Atom(ir.Display, "display", "grid"))
    "inline_grid" -> Some(ir.Atom(ir.Display, "display", "inline-grid"))
    "contents" -> Some(ir.Atom(ir.Display, "display", "contents"))
    "hidden" -> Some(ir.Atom(ir.Display, "display", "none"))
    "box_border" -> Some(ir.Atom(ir.BoxSizing, "box-sizing", "border-box"))
    "box_content" -> Some(ir.Atom(ir.BoxSizing, "box-sizing", "content-box"))
    "flex_row" -> Some(ir.Atom(ir.FlexDir, "flex-direction", "row"))
    "flex_row_reverse" ->
      Some(ir.Atom(ir.FlexDir, "flex-direction", "row-reverse"))
    "flex_col" -> Some(ir.Atom(ir.FlexDir, "flex-direction", "column"))
    "flex_col_reverse" ->
      Some(ir.Atom(ir.FlexDir, "flex-direction", "column-reverse"))
    "flex_wrap" -> Some(ir.Atom(ir.FlexWrap, "flex-wrap", "wrap"))
    "flex_nowrap" -> Some(ir.Atom(ir.FlexWrap, "flex-wrap", "nowrap"))
    "flex_1" -> Some(ir.Atom(ir.Flex, "flex", "1 1 0%"))
    "flex_auto" -> Some(ir.Atom(ir.Flex, "flex", "1 1 auto"))
    "flex_none" -> Some(ir.Atom(ir.Flex, "flex", "none"))
    "grow" -> Some(ir.Atom(ir.FlexGrow, "flex-grow", "1"))
    "grow_0" -> Some(ir.Atom(ir.FlexGrow, "flex-grow", "0"))
    "shrink" -> Some(ir.Atom(ir.FlexShrink, "flex-shrink", "1"))
    "shrink_0" -> Some(ir.Atom(ir.FlexShrink, "flex-shrink", "0"))
    "items_start" -> Some(ir.Atom(ir.Items, "align-items", "flex-start"))
    "items_center" -> Some(ir.Atom(ir.Items, "align-items", "center"))
    "items_end" -> Some(ir.Atom(ir.Items, "align-items", "flex-end"))
    "items_stretch" -> Some(ir.Atom(ir.Items, "align-items", "stretch"))
    "items_baseline" -> Some(ir.Atom(ir.Items, "align-items", "baseline"))
    "self_auto" -> Some(ir.Atom(ir.Self, "align-self", "auto"))
    "self_start" -> Some(ir.Atom(ir.Self, "align-self", "flex-start"))
    "self_center" -> Some(ir.Atom(ir.Self, "align-self", "center"))
    "self_end" -> Some(ir.Atom(ir.Self, "align-self", "flex-end"))
    "self_stretch" -> Some(ir.Atom(ir.Self, "align-self", "stretch"))
    "justify_start" ->
      Some(ir.Atom(ir.Justify, "justify-content", "flex-start"))
    "justify_center" -> Some(ir.Atom(ir.Justify, "justify-content", "center"))
    "justify_end" -> Some(ir.Atom(ir.Justify, "justify-content", "flex-end"))
    "justify_between" ->
      Some(ir.Atom(ir.Justify, "justify-content", "space-between"))
    "justify_around" ->
      Some(ir.Atom(ir.Justify, "justify-content", "space-around"))
    "justify_evenly" ->
      Some(ir.Atom(ir.Justify, "justify-content", "space-evenly"))
    "relative" -> Some(ir.Atom(ir.Pos, "position", "relative"))
    "absolute" -> Some(ir.Atom(ir.Pos, "position", "absolute"))
    "fixed" -> Some(ir.Atom(ir.Pos, "position", "fixed"))
    "sticky" -> Some(ir.Atom(ir.Pos, "position", "sticky"))
    "m_auto" ->
      Some(
        ir.Many([
          ir.Atom(ir.Mt, "margin-top", "auto"),
          ir.Atom(ir.Mr, "margin-right", "auto"),
          ir.Atom(ir.Mb, "margin-bottom", "auto"),
          ir.Atom(ir.Ml, "margin-left", "auto"),
        ]),
      )
    "mx_auto" ->
      Some(
        ir.Many([
          ir.Atom(ir.Ml, "margin-left", "auto"),
          ir.Atom(ir.Mr, "margin-right", "auto"),
        ]),
      )
    "ml_auto" -> Some(ir.Atom(ir.Ml, "margin-left", "auto"))
    "mr_auto" -> Some(ir.Atom(ir.Mr, "margin-right", "auto"))
    "w_full" -> Some(ir.Atom(ir.W, "width", "100%"))
    "w_screen" -> Some(ir.Atom(ir.W, "width", "100vw"))
    "w_auto" -> Some(ir.Atom(ir.W, "width", "auto"))
    "w_fit" -> Some(ir.Atom(ir.W, "width", "fit-content"))
    "w_min" -> Some(ir.Atom(ir.W, "width", "min-content"))
    "w_max" -> Some(ir.Atom(ir.W, "width", "max-content"))
    "h_full" -> Some(ir.Atom(ir.H, "height", "100%"))
    "h_screen" -> Some(ir.Atom(ir.H, "height", "100vh"))
    "h_dvh" -> Some(ir.Atom(ir.H, "height", "100dvh"))
    "h_auto" -> Some(ir.Atom(ir.H, "height", "auto"))
    "h_fit" -> Some(ir.Atom(ir.H, "height", "fit-content"))
    "max_w_md" -> Some(ir.Atom(ir.MaxW, "max-width", "28rem"))
    "max_w_lg" -> Some(ir.Atom(ir.MaxW, "max-width", "32rem"))
    "max_w_xl" -> Some(ir.Atom(ir.MaxW, "max-width", "36rem"))
    "max_w_full" -> Some(ir.Atom(ir.MaxW, "max-width", "100%"))
    "text_xs" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "0.75rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(1 / 0.75)"),
        ]),
      )
    "text_sm" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "0.875rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(1.25 / 0.875)"),
        ]),
      )
    "text_base" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "1rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(1.5 / 1)"),
        ]),
      )
    "text_lg" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "1.125rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(1.75 / 1.125)"),
        ]),
      )
    "text_xl" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "1.25rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(1.75 / 1.25)"),
        ]),
      )
    "text_2xl" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "1.5rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(2 / 1.5)"),
        ]),
      )
    "text_3xl" ->
      Some(
        ir.Many([
          ir.Atom(ir.FontSize, "font-size", "1.875rem"),
          ir.Atom(ir.LineHeight, "line-height", "calc(2.25 / 1.875)"),
        ]),
      )
    "leading_none" -> Some(ir.Atom(ir.LineHeight, "line-height", "1"))
    "leading_tight" -> Some(ir.Atom(ir.LineHeight, "line-height", "1.25"))
    "leading_normal" -> Some(ir.Atom(ir.LineHeight, "line-height", "1.5"))
    "leading_relaxed" -> Some(ir.Atom(ir.LineHeight, "line-height", "1.625"))
    "font_normal" -> Some(ir.Atom(ir.FontWeight, "font-weight", "400"))
    "font_medium" -> Some(ir.Atom(ir.FontWeight, "font-weight", "500"))
    "font_semibold" -> Some(ir.Atom(ir.FontWeight, "font-weight", "600"))
    "font_bold" -> Some(ir.Atom(ir.FontWeight, "font-weight", "700"))
    "text_left" -> Some(ir.Atom(ir.TextAlign, "text-align", "left"))
    "text_center" -> Some(ir.Atom(ir.TextAlign, "text-align", "center"))
    "text_right" -> Some(ir.Atom(ir.TextAlign, "text-align", "right"))
    "text_justify" -> Some(ir.Atom(ir.TextAlign, "text-align", "justify"))
    "underline" ->
      Some(ir.Atom(ir.TextDecor, "text-decoration-line", "underline"))
    "no_underline" ->
      Some(ir.Atom(ir.TextDecor, "text-decoration-line", "none"))
    "tracking_tight" -> Some(ir.Atom(ir.Tracking, "letter-spacing", "-0.025em"))
    "tracking_normal" -> Some(ir.Atom(ir.Tracking, "letter-spacing", "0em"))
    "tracking_wide" -> Some(ir.Atom(ir.Tracking, "letter-spacing", "0.025em"))
    "truncate" ->
      Some(
        ir.Many([
          ir.Atom(ir.Overflow, "overflow", "hidden"),
          ir.Atom(ir.TextOverflow, "text-overflow", "ellipsis"),
          ir.Atom(ir.WhiteSpace, "white-space", "nowrap"),
        ]),
      )
    "border" ->
      Some(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", "1px"),
          ir.Atom(ir.Brw, "border-right-width", "1px"),
          ir.Atom(ir.Bbw, "border-bottom-width", "1px"),
          ir.Atom(ir.Blw, "border-left-width", "1px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_0" ->
      Some(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", "0"),
          ir.Atom(ir.Brw, "border-right-width", "0"),
          ir.Atom(ir.Bbw, "border-bottom-width", "0"),
          ir.Atom(ir.Blw, "border-left-width", "0"),
        ]),
      )
    "border_2" ->
      Some(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", "2px"),
          ir.Atom(ir.Brw, "border-right-width", "2px"),
          ir.Atom(ir.Bbw, "border-bottom-width", "2px"),
          ir.Atom(ir.Blw, "border-left-width", "2px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_4" ->
      Some(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", "4px"),
          ir.Atom(ir.Brw, "border-right-width", "4px"),
          ir.Atom(ir.Bbw, "border-bottom-width", "4px"),
          ir.Atom(ir.Blw, "border-left-width", "4px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_t" ->
      Some(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", "1px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_r" ->
      Some(
        ir.Many([
          ir.Atom(ir.Brw, "border-right-width", "1px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_b" ->
      Some(
        ir.Many([
          ir.Atom(ir.Bbw, "border-bottom-width", "1px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "border_l" ->
      Some(
        ir.Many([
          ir.Atom(ir.Blw, "border-left-width", "1px"),
          ir.Atom(ir.BorderStyle, "border-style", "solid"),
        ]),
      )
    "rounded_none" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0"),
        ]),
      )
    "rounded_sm" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0.25rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0.25rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.25rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.25rem"),
        ]),
      )
    "rounded" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0.25rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0.25rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.25rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.25rem"),
        ]),
      )
    "rounded_md" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0.375rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0.375rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.375rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.375rem"),
        ]),
      )
    "rounded_lg" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0.5rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0.5rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.5rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.5rem"),
        ]),
      )
    "rounded_xl" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "0.75rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "0.75rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.75rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.75rem"),
        ]),
      )
    "rounded_2xl" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "1rem"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "1rem"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "1rem"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "1rem"),
        ]),
      )
    "rounded_full" ->
      Some(
        ir.Many([
          ir.Atom(ir.Rtl, "border-top-left-radius", "9999px"),
          ir.Atom(ir.Rtr, "border-top-right-radius", "9999px"),
          ir.Atom(ir.Rbr, "border-bottom-right-radius", "9999px"),
          ir.Atom(ir.Rbl, "border-bottom-left-radius", "9999px"),
        ]),
      )
    "shadow_none" -> Some(ir.Atom(ir.Shadow, "box-shadow", "none"))
    "shadow_sm" ->
      Some(ir.Atom(
        ir.Shadow,
        "box-shadow",
        "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
      ))
    "shadow" ->
      Some(ir.Atom(
        ir.Shadow,
        "box-shadow",
        "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
      ))
    "shadow_md" ->
      Some(ir.Atom(
        ir.Shadow,
        "box-shadow",
        "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
      ))
    "shadow_lg" ->
      Some(ir.Atom(
        ir.Shadow,
        "box-shadow",
        "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)",
      ))
    "shadow_xl" ->
      Some(ir.Atom(
        ir.Shadow,
        "box-shadow",
        "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)",
      ))
    "overflow_hidden" -> Some(ir.Atom(ir.Overflow, "overflow", "hidden"))
    "overflow_auto" -> Some(ir.Atom(ir.Overflow, "overflow", "auto"))
    "overflow_scroll" -> Some(ir.Atom(ir.Overflow, "overflow", "scroll"))
    "overflow_visible" -> Some(ir.Atom(ir.Overflow, "overflow", "visible"))
    "overflow_x_auto" -> Some(ir.Atom(ir.OverflowX, "overflow-x", "auto"))
    "overflow_y_auto" -> Some(ir.Atom(ir.OverflowY, "overflow-y", "auto"))
    "cursor_pointer" -> Some(ir.Atom(ir.Cursor, "cursor", "pointer"))
    "cursor_default" -> Some(ir.Atom(ir.Cursor, "cursor", "default"))
    "cursor_not_allowed" -> Some(ir.Atom(ir.Cursor, "cursor", "not-allowed"))
    "select_none" -> Some(ir.Atom(ir.UserSelect, "user-select", "none"))
    "pointer_events_none" ->
      Some(ir.Atom(ir.PointerEvents, "pointer-events", "none"))
    "pointer_events_auto" ->
      Some(ir.Atom(ir.PointerEvents, "pointer-events", "auto"))
    "transition" ->
      Some(
        ir.Many([
          ir.Atom(
            ir.TransProp,
            "transition-property",
            "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter",
          ),
          ir.Atom(
            ir.TransEase,
            "transition-timing-function",
            "cubic-bezier(0.4, 0, 0.2, 1)",
          ),
          ir.Atom(ir.TransDur, "transition-duration", "150ms"),
        ]),
      )
    "transition_colors" ->
      Some(
        ir.Many([
          ir.Atom(
            ir.TransProp,
            "transition-property",
            "color, background-color, border-color, text-decoration-color, fill, stroke",
          ),
          ir.Atom(
            ir.TransEase,
            "transition-timing-function",
            "cubic-bezier(0.4, 0, 0.2, 1)",
          ),
          ir.Atom(ir.TransDur, "transition-duration", "150ms"),
        ]),
      )
    _ -> None
  }
}

pub fn eval_unset(name: String) -> Option(ir.Decl) {
  case name {
    "unset_p" -> Some(ir.Unset([ir.Pt, ir.Pr, ir.Pb, ir.Pl]))
    "unset_px" -> Some(ir.Unset([ir.Pl, ir.Pr]))
    "unset_py" -> Some(ir.Unset([ir.Pt, ir.Pb]))
    "unset_pt" -> Some(ir.Unset([ir.Pt]))
    "unset_pr" -> Some(ir.Unset([ir.Pr]))
    "unset_pb" -> Some(ir.Unset([ir.Pb]))
    "unset_pl" -> Some(ir.Unset([ir.Pl]))
    "unset_m" -> Some(ir.Unset([ir.Mt, ir.Mr, ir.Mb, ir.Ml]))
    "unset_mx" -> Some(ir.Unset([ir.Ml, ir.Mr]))
    "unset_my" -> Some(ir.Unset([ir.Mt, ir.Mb]))
    "unset_mt" -> Some(ir.Unset([ir.Mt]))
    "unset_mr" -> Some(ir.Unset([ir.Mr]))
    "unset_mb" -> Some(ir.Unset([ir.Mb]))
    "unset_ml" -> Some(ir.Unset([ir.Ml]))
    "unset_w" -> Some(ir.Unset([ir.W]))
    "unset_h" -> Some(ir.Unset([ir.H]))
    "unset_bg" -> Some(ir.Unset([ir.Bg]))
    "unset_color" -> Some(ir.Unset([ir.Color]))
    "unset_border" ->
      Some(ir.Unset([ir.Btw, ir.Brw, ir.Bbw, ir.Blw, ir.BorderStyle]))
    "unset_rounded" -> Some(ir.Unset([ir.Rtl, ir.Rtr, ir.Rbr, ir.Rbl]))
    "unset_shadow" -> Some(ir.Unset([ir.Shadow]))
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
  [
    #("block", [AtomSpec("display", "display", "block")]),
    #("inline_block", [AtomSpec("display", "display", "inline-block")]),
    #("inline", [AtomSpec("display", "display", "inline")]),
    #("flex", [AtomSpec("display", "display", "flex")]),
    #("inline_flex", [AtomSpec("display", "display", "inline-flex")]),
    #("grid", [AtomSpec("display", "display", "grid")]),
    #("inline_grid", [AtomSpec("display", "display", "inline-grid")]),
    #("contents", [AtomSpec("display", "display", "contents")]),
    #("hidden", [AtomSpec("display", "display", "none")]),
    #("box_border", [AtomSpec("box_sizing", "box-sizing", "border-box")]),
    #("box_content", [AtomSpec("box_sizing", "box-sizing", "content-box")]),
    #("flex_row", [AtomSpec("flex_dir", "flex-direction", "row")]),
    #("flex_row_reverse", [
      AtomSpec("flex_dir", "flex-direction", "row-reverse"),
    ]),
    #("flex_col", [AtomSpec("flex_dir", "flex-direction", "column")]),
    #("flex_col_reverse", [
      AtomSpec("flex_dir", "flex-direction", "column-reverse"),
    ]),
    #("flex_wrap", [AtomSpec("flex_wrap", "flex-wrap", "wrap")]),
    #("flex_nowrap", [AtomSpec("flex_wrap", "flex-wrap", "nowrap")]),
    #("flex_1", [AtomSpec("flex", "flex", "1 1 0%")]),
    #("flex_auto", [AtomSpec("flex", "flex", "1 1 auto")]),
    #("flex_none", [AtomSpec("flex", "flex", "none")]),
    #("grow", [AtomSpec("flex_grow", "flex-grow", "1")]),
    #("grow_0", [AtomSpec("flex_grow", "flex-grow", "0")]),
    #("shrink", [AtomSpec("flex_shrink", "flex-shrink", "1")]),
    #("shrink_0", [AtomSpec("flex_shrink", "flex-shrink", "0")]),
    #("items_start", [AtomSpec("items", "align-items", "flex-start")]),
    #("items_center", [AtomSpec("items", "align-items", "center")]),
    #("items_end", [AtomSpec("items", "align-items", "flex-end")]),
    #("items_stretch", [AtomSpec("items", "align-items", "stretch")]),
    #("items_baseline", [AtomSpec("items", "align-items", "baseline")]),
    #("self_auto", [AtomSpec("self", "align-self", "auto")]),
    #("self_start", [AtomSpec("self", "align-self", "flex-start")]),
    #("self_center", [AtomSpec("self", "align-self", "center")]),
    #("self_end", [AtomSpec("self", "align-self", "flex-end")]),
    #("self_stretch", [AtomSpec("self", "align-self", "stretch")]),
    #("justify_start", [AtomSpec("justify", "justify-content", "flex-start")]),
    #("justify_center", [AtomSpec("justify", "justify-content", "center")]),
    #("justify_end", [AtomSpec("justify", "justify-content", "flex-end")]),
    #("justify_between", [
      AtomSpec("justify", "justify-content", "space-between"),
    ]),
    #("justify_around", [AtomSpec("justify", "justify-content", "space-around")]),
    #("justify_evenly", [AtomSpec("justify", "justify-content", "space-evenly")]),
    #("relative", [AtomSpec("pos", "position", "relative")]),
    #("absolute", [AtomSpec("pos", "position", "absolute")]),
    #("fixed", [AtomSpec("pos", "position", "fixed")]),
    #("sticky", [AtomSpec("pos", "position", "sticky")]),
    #("m_auto", [
      AtomSpec("mt", "margin-top", "auto"),
      AtomSpec("mr", "margin-right", "auto"),
      AtomSpec("mb", "margin-bottom", "auto"),
      AtomSpec("ml", "margin-left", "auto"),
    ]),
    #("mx_auto", [
      AtomSpec("ml", "margin-left", "auto"),
      AtomSpec("mr", "margin-right", "auto"),
    ]),
    #("ml_auto", [AtomSpec("ml", "margin-left", "auto")]),
    #("mr_auto", [AtomSpec("mr", "margin-right", "auto")]),
    #("w_full", [AtomSpec("w", "width", "100%")]),
    #("w_screen", [AtomSpec("w", "width", "100vw")]),
    #("w_auto", [AtomSpec("w", "width", "auto")]),
    #("w_fit", [AtomSpec("w", "width", "fit-content")]),
    #("w_min", [AtomSpec("w", "width", "min-content")]),
    #("w_max", [AtomSpec("w", "width", "max-content")]),
    #("h_full", [AtomSpec("h", "height", "100%")]),
    #("h_screen", [AtomSpec("h", "height", "100vh")]),
    #("h_dvh", [AtomSpec("h", "height", "100dvh")]),
    #("h_auto", [AtomSpec("h", "height", "auto")]),
    #("h_fit", [AtomSpec("h", "height", "fit-content")]),
    #("max_w_md", [AtomSpec("max_w", "max-width", "28rem")]),
    #("max_w_lg", [AtomSpec("max_w", "max-width", "32rem")]),
    #("max_w_xl", [AtomSpec("max_w", "max-width", "36rem")]),
    #("max_w_full", [AtomSpec("max_w", "max-width", "100%")]),
    #("text_xs", [
      AtomSpec("font_size", "font-size", "0.75rem"),
      AtomSpec("line_height", "line-height", "calc(1 / 0.75)"),
    ]),
    #("text_sm", [
      AtomSpec("font_size", "font-size", "0.875rem"),
      AtomSpec("line_height", "line-height", "calc(1.25 / 0.875)"),
    ]),
    #("text_base", [
      AtomSpec("font_size", "font-size", "1rem"),
      AtomSpec("line_height", "line-height", "calc(1.5 / 1)"),
    ]),
    #("text_lg", [
      AtomSpec("font_size", "font-size", "1.125rem"),
      AtomSpec("line_height", "line-height", "calc(1.75 / 1.125)"),
    ]),
    #("text_xl", [
      AtomSpec("font_size", "font-size", "1.25rem"),
      AtomSpec("line_height", "line-height", "calc(1.75 / 1.25)"),
    ]),
    #("text_2xl", [
      AtomSpec("font_size", "font-size", "1.5rem"),
      AtomSpec("line_height", "line-height", "calc(2 / 1.5)"),
    ]),
    #("text_3xl", [
      AtomSpec("font_size", "font-size", "1.875rem"),
      AtomSpec("line_height", "line-height", "calc(2.25 / 1.875)"),
    ]),
    #("leading_none", [AtomSpec("line_height", "line-height", "1")]),
    #("leading_tight", [AtomSpec("line_height", "line-height", "1.25")]),
    #("leading_normal", [AtomSpec("line_height", "line-height", "1.5")]),
    #("leading_relaxed", [AtomSpec("line_height", "line-height", "1.625")]),
    #("font_normal", [AtomSpec("font_weight", "font-weight", "400")]),
    #("font_medium", [AtomSpec("font_weight", "font-weight", "500")]),
    #("font_semibold", [AtomSpec("font_weight", "font-weight", "600")]),
    #("font_bold", [AtomSpec("font_weight", "font-weight", "700")]),
    #("text_left", [AtomSpec("text_align", "text-align", "left")]),
    #("text_center", [AtomSpec("text_align", "text-align", "center")]),
    #("text_right", [AtomSpec("text_align", "text-align", "right")]),
    #("text_justify", [AtomSpec("text_align", "text-align", "justify")]),
    #("underline", [AtomSpec("text_decor", "text-decoration-line", "underline")]),
    #("no_underline", [AtomSpec("text_decor", "text-decoration-line", "none")]),
    #("tracking_tight", [AtomSpec("tracking", "letter-spacing", "-0.025em")]),
    #("tracking_normal", [AtomSpec("tracking", "letter-spacing", "0em")]),
    #("tracking_wide", [AtomSpec("tracking", "letter-spacing", "0.025em")]),
    #("truncate", [
      AtomSpec("overflow", "overflow", "hidden"),
      AtomSpec("text_overflow", "text-overflow", "ellipsis"),
      AtomSpec("white_space", "white-space", "nowrap"),
    ]),
    #("border", [
      AtomSpec("btw", "border-top-width", "1px"),
      AtomSpec("brw", "border-right-width", "1px"),
      AtomSpec("bbw", "border-bottom-width", "1px"),
      AtomSpec("blw", "border-left-width", "1px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_0", [
      AtomSpec("btw", "border-top-width", "0"),
      AtomSpec("brw", "border-right-width", "0"),
      AtomSpec("bbw", "border-bottom-width", "0"),
      AtomSpec("blw", "border-left-width", "0"),
    ]),
    #("border_2", [
      AtomSpec("btw", "border-top-width", "2px"),
      AtomSpec("brw", "border-right-width", "2px"),
      AtomSpec("bbw", "border-bottom-width", "2px"),
      AtomSpec("blw", "border-left-width", "2px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_4", [
      AtomSpec("btw", "border-top-width", "4px"),
      AtomSpec("brw", "border-right-width", "4px"),
      AtomSpec("bbw", "border-bottom-width", "4px"),
      AtomSpec("blw", "border-left-width", "4px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_t", [
      AtomSpec("btw", "border-top-width", "1px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_r", [
      AtomSpec("brw", "border-right-width", "1px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_b", [
      AtomSpec("bbw", "border-bottom-width", "1px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("border_l", [
      AtomSpec("blw", "border-left-width", "1px"),
      AtomSpec("border_style", "border-style", "solid"),
    ]),
    #("rounded_none", [
      AtomSpec("rtl", "border-top-left-radius", "0"),
      AtomSpec("rtr", "border-top-right-radius", "0"),
      AtomSpec("rbr", "border-bottom-right-radius", "0"),
      AtomSpec("rbl", "border-bottom-left-radius", "0"),
    ]),
    #("rounded_sm", [
      AtomSpec("rtl", "border-top-left-radius", "0.25rem"),
      AtomSpec("rtr", "border-top-right-radius", "0.25rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "0.25rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "0.25rem"),
    ]),
    #("rounded", [
      AtomSpec("rtl", "border-top-left-radius", "0.25rem"),
      AtomSpec("rtr", "border-top-right-radius", "0.25rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "0.25rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "0.25rem"),
    ]),
    #("rounded_md", [
      AtomSpec("rtl", "border-top-left-radius", "0.375rem"),
      AtomSpec("rtr", "border-top-right-radius", "0.375rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "0.375rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "0.375rem"),
    ]),
    #("rounded_lg", [
      AtomSpec("rtl", "border-top-left-radius", "0.5rem"),
      AtomSpec("rtr", "border-top-right-radius", "0.5rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "0.5rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "0.5rem"),
    ]),
    #("rounded_xl", [
      AtomSpec("rtl", "border-top-left-radius", "0.75rem"),
      AtomSpec("rtr", "border-top-right-radius", "0.75rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "0.75rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "0.75rem"),
    ]),
    #("rounded_2xl", [
      AtomSpec("rtl", "border-top-left-radius", "1rem"),
      AtomSpec("rtr", "border-top-right-radius", "1rem"),
      AtomSpec("rbr", "border-bottom-right-radius", "1rem"),
      AtomSpec("rbl", "border-bottom-left-radius", "1rem"),
    ]),
    #("rounded_full", [
      AtomSpec("rtl", "border-top-left-radius", "9999px"),
      AtomSpec("rtr", "border-top-right-radius", "9999px"),
      AtomSpec("rbr", "border-bottom-right-radius", "9999px"),
      AtomSpec("rbl", "border-bottom-left-radius", "9999px"),
    ]),
    #("shadow_none", [AtomSpec("shadow", "box-shadow", "none")]),
    #("shadow_sm", [
      AtomSpec(
        "shadow",
        "box-shadow",
        "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
      ),
    ]),
    #("shadow", [
      AtomSpec(
        "shadow",
        "box-shadow",
        "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
      ),
    ]),
    #("shadow_md", [
      AtomSpec(
        "shadow",
        "box-shadow",
        "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
      ),
    ]),
    #("shadow_lg", [
      AtomSpec(
        "shadow",
        "box-shadow",
        "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)",
      ),
    ]),
    #("shadow_xl", [
      AtomSpec(
        "shadow",
        "box-shadow",
        "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)",
      ),
    ]),
    #("overflow_hidden", [AtomSpec("overflow", "overflow", "hidden")]),
    #("overflow_auto", [AtomSpec("overflow", "overflow", "auto")]),
    #("overflow_scroll", [AtomSpec("overflow", "overflow", "scroll")]),
    #("overflow_visible", [AtomSpec("overflow", "overflow", "visible")]),
    #("overflow_x_auto", [AtomSpec("overflow_x", "overflow-x", "auto")]),
    #("overflow_y_auto", [AtomSpec("overflow_y", "overflow-y", "auto")]),
    #("cursor_pointer", [AtomSpec("cursor", "cursor", "pointer")]),
    #("cursor_default", [AtomSpec("cursor", "cursor", "default")]),
    #("cursor_not_allowed", [AtomSpec("cursor", "cursor", "not-allowed")]),
    #("select_none", [AtomSpec("user_select", "user-select", "none")]),
    #("pointer_events_none", [
      AtomSpec("pointer_events", "pointer-events", "none"),
    ]),
    #("pointer_events_auto", [
      AtomSpec("pointer_events", "pointer-events", "auto"),
    ]),
    #("transition", [
      AtomSpec(
        "trans_prop",
        "transition-property",
        "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter",
      ),
      AtomSpec(
        "trans_ease",
        "transition-timing-function",
        "cubic-bezier(0.4, 0, 0.2, 1)",
      ),
      AtomSpec("trans_dur", "transition-duration", "150ms"),
    ]),
    #("transition_colors", [
      AtomSpec(
        "trans_prop",
        "transition-property",
        "color, background-color, border-color, text-decoration-color, fill, stroke",
      ),
      AtomSpec(
        "trans_ease",
        "transition-timing-function",
        "cubic-bezier(0.4, 0, 0.2, 1)",
      ),
      AtomSpec("trans_dur", "transition-duration", "150ms"),
    ]),
  ]
}

pub fn lookup_unset(name: String) -> Option(List(String)) {
  case name {
    "unset_p" -> Some(["pt", "pr", "pb", "pl"])
    "unset_px" -> Some(["pl", "pr"])
    "unset_py" -> Some(["pt", "pb"])
    "unset_pt" -> Some(["pt"])
    "unset_pr" -> Some(["pr"])
    "unset_pb" -> Some(["pb"])
    "unset_pl" -> Some(["pl"])
    "unset_m" -> Some(["mt", "mr", "mb", "ml"])
    "unset_mx" -> Some(["ml", "mr"])
    "unset_my" -> Some(["mt", "mb"])
    "unset_mt" -> Some(["mt"])
    "unset_mr" -> Some(["mr"])
    "unset_mb" -> Some(["mb"])
    "unset_ml" -> Some(["ml"])
    "unset_w" -> Some(["w"])
    "unset_h" -> Some(["h"])
    "unset_bg" -> Some(["bg"])
    "unset_color" -> Some(["color"])
    "unset_border" -> Some(["btw", "brw", "bbw", "blw", "border_style"])
    "unset_rounded" -> Some(["rtl", "rtr", "rbr", "rbl"])
    "unset_shadow" -> Some(["shadow"])
    _ -> None
  }
}

pub fn lookup_unset_slots(name: String) -> Option(List(ir.Slot)) {
  case name {
    "unset_p" -> Some([ir.Pt, ir.Pr, ir.Pb, ir.Pl])
    "unset_px" -> Some([ir.Pl, ir.Pr])
    "unset_py" -> Some([ir.Pt, ir.Pb])
    "unset_pt" -> Some([ir.Pt])
    "unset_pr" -> Some([ir.Pr])
    "unset_pb" -> Some([ir.Pb])
    "unset_pl" -> Some([ir.Pl])
    "unset_m" -> Some([ir.Mt, ir.Mr, ir.Mb, ir.Ml])
    "unset_mx" -> Some([ir.Ml, ir.Mr])
    "unset_my" -> Some([ir.Mt, ir.Mb])
    "unset_mt" -> Some([ir.Mt])
    "unset_mr" -> Some([ir.Mr])
    "unset_mb" -> Some([ir.Mb])
    "unset_ml" -> Some([ir.Ml])
    "unset_w" -> Some([ir.W])
    "unset_h" -> Some([ir.H])
    "unset_bg" -> Some([ir.Bg])
    "unset_color" -> Some([ir.Color])
    "unset_border" -> Some([ir.Btw, ir.Brw, ir.Bbw, ir.Blw, ir.BorderStyle])
    "unset_rounded" -> Some([ir.Rtl, ir.Rtr, ir.Rbr, ir.Rbl])
    "unset_shadow" -> Some([ir.Shadow])
    _ -> None
  }
}

pub fn all_unsets() -> List(#(String, List(String))) {
  [
    #("unset_p", ["pt", "pr", "pb", "pl"]),
    #("unset_px", ["pl", "pr"]),
    #("unset_py", ["pt", "pb"]),
    #("unset_pt", ["pt"]),
    #("unset_pr", ["pr"]),
    #("unset_pb", ["pb"]),
    #("unset_pl", ["pl"]),
    #("unset_m", ["mt", "mr", "mb", "ml"]),
    #("unset_mx", ["ml", "mr"]),
    #("unset_my", ["mt", "mb"]),
    #("unset_mt", ["mt"]),
    #("unset_mr", ["mr"]),
    #("unset_mb", ["mb"]),
    #("unset_ml", ["ml"]),
    #("unset_w", ["w"]),
    #("unset_h", ["h"]),
    #("unset_bg", ["bg"]),
    #("unset_color", ["color"]),
    #("unset_border", ["btw", "brw", "bbw", "blw", "border_style"]),
    #("unset_rounded", ["rtl", "rtr", "rbr", "rbl"]),
    #("unset_shadow", ["shadow"]),
  ]
}

pub fn lookup_param_util(name: String) -> Option(ParamUtilSpec) {
  case name {
    "grid_cols" ->
      Some(ParamUtilSpec(
        "grid_cols",
        [ParamInt],
        FmtGrid,
        [TargetSpec("grid_cols", "grid-template-columns", None)],
        True,
        None,
      ))
    "grid_rows" ->
      Some(ParamUtilSpec(
        "grid_rows",
        [ParamInt],
        FmtGrid,
        [TargetSpec("grid_rows", "grid-template-rows", None)],
        True,
        None,
      ))
    "col_span" ->
      Some(ParamUtilSpec(
        "col_span",
        [ParamInt],
        FmtSpan,
        [TargetSpec("col_span", "grid-column", None)],
        True,
        None,
      ))
    "row_span" ->
      Some(ParamUtilSpec(
        "row_span",
        [ParamInt],
        FmtSpan,
        [TargetSpec("row_span", "grid-row", None)],
        True,
        None,
      ))
    "inset" ->
      Some(ParamUtilSpec(
        "inset",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("top", "top", None),
          TargetSpec("right", "right", None),
          TargetSpec("bottom", "bottom", None),
          TargetSpec("left", "left", None),
        ],
        True,
        None,
      ))
    "inset_x" ->
      Some(ParamUtilSpec(
        "inset_x",
        [ParamInt],
        FmtSpace,
        [TargetSpec("left", "left", None), TargetSpec("right", "right", None)],
        True,
        None,
      ))
    "inset_y" ->
      Some(ParamUtilSpec(
        "inset_y",
        [ParamInt],
        FmtSpace,
        [TargetSpec("top", "top", None), TargetSpec("bottom", "bottom", None)],
        True,
        None,
      ))
    "top" ->
      Some(ParamUtilSpec(
        "top",
        [ParamInt],
        FmtSpace,
        [TargetSpec("top", "top", None)],
        True,
        None,
      ))
    "right" ->
      Some(ParamUtilSpec(
        "right",
        [ParamInt],
        FmtSpace,
        [TargetSpec("right", "right", None)],
        True,
        None,
      ))
    "bottom" ->
      Some(ParamUtilSpec(
        "bottom",
        [ParamInt],
        FmtSpace,
        [TargetSpec("bottom", "bottom", None)],
        True,
        None,
      ))
    "left" ->
      Some(ParamUtilSpec(
        "left",
        [ParamInt],
        FmtSpace,
        [TargetSpec("left", "left", None)],
        True,
        None,
      ))
    "top_px" ->
      Some(ParamUtilSpec(
        "top_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("top", "top", None)],
        True,
        None,
      ))
    "right_px" ->
      Some(ParamUtilSpec(
        "right_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("right", "right", None)],
        True,
        None,
      ))
    "bottom_px" ->
      Some(ParamUtilSpec(
        "bottom_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("bottom", "bottom", None)],
        True,
        None,
      ))
    "left_px" ->
      Some(ParamUtilSpec(
        "left_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("left", "left", None)],
        True,
        None,
      ))
    "z" ->
      Some(ParamUtilSpec(
        "z",
        [ParamInt],
        FmtInt,
        [TargetSpec("z", "z-index", None)],
        True,
        None,
      ))
    "p" ->
      Some(ParamUtilSpec(
        "p",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pr", "padding-right", None),
          TargetSpec("pb", "padding-bottom", None),
          TargetSpec("pl", "padding-left", None),
        ],
        True,
        None,
      ))
    "px" ->
      Some(ParamUtilSpec(
        "px",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("pl", "padding-left", None),
          TargetSpec("pr", "padding-right", None),
        ],
        True,
        None,
      ))
    "py" ->
      Some(ParamUtilSpec(
        "py",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pb", "padding-bottom", None),
        ],
        True,
        None,
      ))
    "pt" ->
      Some(ParamUtilSpec(
        "pt",
        [ParamInt],
        FmtSpace,
        [TargetSpec("pt", "padding-top", None)],
        True,
        None,
      ))
    "pr" ->
      Some(ParamUtilSpec(
        "pr",
        [ParamInt],
        FmtSpace,
        [TargetSpec("pr", "padding-right", None)],
        True,
        None,
      ))
    "pb" ->
      Some(ParamUtilSpec(
        "pb",
        [ParamInt],
        FmtSpace,
        [TargetSpec("pb", "padding-bottom", None)],
        True,
        None,
      ))
    "pl" ->
      Some(ParamUtilSpec(
        "pl",
        [ParamInt],
        FmtSpace,
        [TargetSpec("pl", "padding-left", None)],
        True,
        None,
      ))
    "p_px" ->
      Some(ParamUtilSpec(
        "p_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pr", "padding-right", None),
          TargetSpec("pb", "padding-bottom", None),
          TargetSpec("pl", "padding-left", None),
        ],
        True,
        None,
      ))
    "px_px" ->
      Some(ParamUtilSpec(
        "px_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("pl", "padding-left", None),
          TargetSpec("pr", "padding-right", None),
        ],
        True,
        None,
      ))
    "py_px" ->
      Some(ParamUtilSpec(
        "py_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pb", "padding-bottom", None),
        ],
        True,
        None,
      ))
    "pt_px" ->
      Some(ParamUtilSpec(
        "pt_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("pt", "padding-top", None)],
        True,
        None,
      ))
    "pr_px" ->
      Some(ParamUtilSpec(
        "pr_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("pr", "padding-right", None)],
        True,
        None,
      ))
    "pb_px" ->
      Some(ParamUtilSpec(
        "pb_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("pb", "padding-bottom", None)],
        True,
        None,
      ))
    "pl_px" ->
      Some(ParamUtilSpec(
        "pl_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("pl", "padding-left", None)],
        True,
        None,
      ))
    "p_rem" ->
      Some(ParamUtilSpec(
        "p_rem",
        [ParamFloat],
        FmtRem,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pr", "padding-right", None),
          TargetSpec("pb", "padding-bottom", None),
          TargetSpec("pl", "padding-left", None),
        ],
        True,
        None,
      ))
    "p_raw" ->
      Some(ParamUtilSpec(
        "p_raw",
        [ParamString],
        FmtRaw,
        [
          TargetSpec("pt", "padding-top", None),
          TargetSpec("pr", "padding-right", None),
          TargetSpec("pb", "padding-bottom", None),
          TargetSpec("pl", "padding-left", None),
        ],
        True,
        None,
      ))
    "m" ->
      Some(ParamUtilSpec(
        "m",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("mt", "margin-top", None),
          TargetSpec("mr", "margin-right", None),
          TargetSpec("mb", "margin-bottom", None),
          TargetSpec("ml", "margin-left", None),
        ],
        True,
        None,
      ))
    "mx" ->
      Some(ParamUtilSpec(
        "mx",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("ml", "margin-left", None),
          TargetSpec("mr", "margin-right", None),
        ],
        True,
        None,
      ))
    "my" ->
      Some(ParamUtilSpec(
        "my",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("mt", "margin-top", None),
          TargetSpec("mb", "margin-bottom", None),
        ],
        True,
        None,
      ))
    "mt" ->
      Some(ParamUtilSpec(
        "mt",
        [ParamInt],
        FmtSpace,
        [TargetSpec("mt", "margin-top", None)],
        True,
        None,
      ))
    "mr" ->
      Some(ParamUtilSpec(
        "mr",
        [ParamInt],
        FmtSpace,
        [TargetSpec("mr", "margin-right", None)],
        True,
        None,
      ))
    "mb" ->
      Some(ParamUtilSpec(
        "mb",
        [ParamInt],
        FmtSpace,
        [TargetSpec("mb", "margin-bottom", None)],
        True,
        None,
      ))
    "ml" ->
      Some(ParamUtilSpec(
        "ml",
        [ParamInt],
        FmtSpace,
        [TargetSpec("ml", "margin-left", None)],
        True,
        None,
      ))
    "m_px" ->
      Some(ParamUtilSpec(
        "m_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("mt", "margin-top", None),
          TargetSpec("mr", "margin-right", None),
          TargetSpec("mb", "margin-bottom", None),
          TargetSpec("ml", "margin-left", None),
        ],
        True,
        None,
      ))
    "mt_px" ->
      Some(ParamUtilSpec(
        "mt_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("mt", "margin-top", None)],
        True,
        None,
      ))
    "mr_px" ->
      Some(ParamUtilSpec(
        "mr_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("mr", "margin-right", None)],
        True,
        None,
      ))
    "mb_px" ->
      Some(ParamUtilSpec(
        "mb_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("mb", "margin-bottom", None)],
        True,
        None,
      ))
    "ml_px" ->
      Some(ParamUtilSpec(
        "ml_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("ml", "margin-left", None)],
        True,
        None,
      ))
    "gap" ->
      Some(ParamUtilSpec(
        "gap",
        [ParamInt],
        FmtSpace,
        [
          TargetSpec("row_gap", "row-gap", None),
          TargetSpec("col_gap", "column-gap", None),
        ],
        True,
        None,
      ))
    "gap_x" ->
      Some(ParamUtilSpec(
        "gap_x",
        [ParamInt],
        FmtSpace,
        [TargetSpec("col_gap", "column-gap", None)],
        True,
        None,
      ))
    "gap_y" ->
      Some(ParamUtilSpec(
        "gap_y",
        [ParamInt],
        FmtSpace,
        [TargetSpec("row_gap", "row-gap", None)],
        True,
        None,
      ))
    "gap_px" ->
      Some(ParamUtilSpec(
        "gap_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("row_gap", "row-gap", None),
          TargetSpec("col_gap", "column-gap", None),
        ],
        True,
        None,
      ))
    "w" ->
      Some(ParamUtilSpec(
        "w",
        [ParamInt],
        FmtSpace,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h" ->
      Some(ParamUtilSpec(
        "h",
        [ParamInt],
        FmtSpace,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "size" ->
      Some(ParamUtilSpec(
        "size",
        [ParamInt],
        FmtSpace,
        [TargetSpec("w", "width", None), TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_px" ->
      Some(ParamUtilSpec(
        "w_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h_px" ->
      Some(ParamUtilSpec(
        "h_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_rem" ->
      Some(ParamUtilSpec(
        "w_rem",
        [ParamFloat],
        FmtRem,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h_rem" ->
      Some(ParamUtilSpec(
        "h_rem",
        [ParamFloat],
        FmtRem,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_pct" ->
      Some(ParamUtilSpec(
        "w_pct",
        [ParamFloat],
        FmtPct,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h_pct" ->
      Some(ParamUtilSpec(
        "h_pct",
        [ParamFloat],
        FmtPct,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_frac" ->
      Some(ParamUtilSpec(
        "w_frac",
        [ParamInt, ParamInt],
        FmtFrac,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h_frac" ->
      Some(ParamUtilSpec(
        "h_frac",
        [ParamInt, ParamInt],
        FmtFrac,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_raw" ->
      Some(ParamUtilSpec(
        "w_raw",
        [ParamString],
        FmtRaw,
        [TargetSpec("w", "width", None)],
        True,
        None,
      ))
    "h_raw" ->
      Some(ParamUtilSpec(
        "h_raw",
        [ParamString],
        FmtRaw,
        [TargetSpec("h", "height", None)],
        True,
        None,
      ))
    "w_var" ->
      Some(ParamUtilSpec(
        "w_var",
        [ParamLenVar],
        FmtLenVar,
        [TargetSpec("w", "width", None)],
        False,
        Some("len_var_token_must_be_static_const"),
      ))
    "h_var" ->
      Some(ParamUtilSpec(
        "h_var",
        [ParamLenVar],
        FmtLenVar,
        [TargetSpec("h", "height", None)],
        False,
        Some("len_var_token_must_be_static_const"),
      ))
    "min_w" ->
      Some(ParamUtilSpec(
        "min_w",
        [ParamInt],
        FmtSpace,
        [TargetSpec("min_w", "min-width", None)],
        True,
        None,
      ))
    "min_h" ->
      Some(ParamUtilSpec(
        "min_h",
        [ParamInt],
        FmtSpace,
        [TargetSpec("min_h", "min-height", None)],
        True,
        None,
      ))
    "max_w" ->
      Some(ParamUtilSpec(
        "max_w",
        [ParamInt],
        FmtSpace,
        [TargetSpec("max_w", "max-width", None)],
        True,
        None,
      ))
    "max_h" ->
      Some(ParamUtilSpec(
        "max_h",
        [ParamInt],
        FmtSpace,
        [TargetSpec("max_h", "max-height", None)],
        True,
        None,
      ))
    "max_w_px" ->
      Some(ParamUtilSpec(
        "max_w_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("max_w", "max-width", None)],
        True,
        None,
      ))
    "color" ->
      Some(ParamUtilSpec(
        "color",
        [ParamColor],
        FmtColor,
        [TargetSpec("color", "color", None)],
        True,
        None,
      ))
    "text_px" ->
      Some(ParamUtilSpec(
        "text_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("font_size", "font-size", None)],
        True,
        None,
      ))
    "bg" ->
      Some(ParamUtilSpec(
        "bg",
        [ParamColor],
        FmtColor,
        [TargetSpec("bg", "background-color", None)],
        True,
        None,
      ))
    "border_color" ->
      Some(ParamUtilSpec(
        "border_color",
        [ParamColor],
        FmtColor,
        [TargetSpec("border_color", "border-color", None)],
        True,
        None,
      ))
    "border_w" ->
      Some(ParamUtilSpec(
        "border_w",
        [ParamInt],
        FmtBorderW,
        [
          TargetSpec("btw", "border-top-width", None),
          TargetSpec("brw", "border-right-width", None),
          TargetSpec("bbw", "border-bottom-width", None),
          TargetSpec("blw", "border-left-width", None),
          TargetSpec("border_style", "border-style", Some("solid")),
        ],
        False,
        Some("conditional_border_style_depends_on_zero_check"),
      ))
    "rounded_px" ->
      Some(ParamUtilSpec(
        "rounded_px",
        [ParamInt],
        FmtPx,
        [
          TargetSpec("rtl", "border-top-left-radius", None),
          TargetSpec("rtr", "border-top-right-radius", None),
          TargetSpec("rbr", "border-bottom-right-radius", None),
          TargetSpec("rbl", "border-bottom-left-radius", None),
        ],
        True,
        None,
      ))
    "rounded_var" ->
      Some(ParamUtilSpec(
        "rounded_var",
        [ParamLenVar],
        FmtLenVar,
        [
          TargetSpec("rtl", "border-top-left-radius", None),
          TargetSpec("rtr", "border-top-right-radius", None),
          TargetSpec("rbr", "border-bottom-right-radius", None),
          TargetSpec("rbl", "border-bottom-left-radius", None),
        ],
        False,
        Some("len_var_token_must_be_static_const"),
      ))
    "rounded_tl_px" ->
      Some(ParamUtilSpec(
        "rounded_tl_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("rtl", "border-top-left-radius", None)],
        True,
        None,
      ))
    "rounded_tr_px" ->
      Some(ParamUtilSpec(
        "rounded_tr_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("rtr", "border-top-right-radius", None)],
        True,
        None,
      ))
    "rounded_br_px" ->
      Some(ParamUtilSpec(
        "rounded_br_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("rbr", "border-bottom-right-radius", None)],
        True,
        None,
      ))
    "rounded_bl_px" ->
      Some(ParamUtilSpec(
        "rounded_bl_px",
        [ParamInt],
        FmtPx,
        [TargetSpec("rbl", "border-bottom-left-radius", None)],
        True,
        None,
      ))
    "opacity" ->
      Some(ParamUtilSpec(
        "opacity",
        [ParamInt],
        FmtOpacity,
        [TargetSpec("opacity", "opacity", None)],
        True,
        None,
      ))
    "duration" ->
      Some(ParamUtilSpec(
        "duration",
        [ParamInt],
        FmtMs,
        [TargetSpec("trans_dur", "transition-duration", None)],
        True,
        None,
      ))
    "content" ->
      Some(ParamUtilSpec(
        "content",
        [ParamString],
        FmtContent,
        [TargetSpec("content", "content", None)],
        True,
        None,
      ))
    _ -> None
  }
}

pub fn all_param_utils() -> List(ParamUtilSpec) {
  [
    ParamUtilSpec(
      "grid_cols",
      [ParamInt],
      FmtGrid,
      [TargetSpec("grid_cols", "grid-template-columns", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "grid_rows",
      [ParamInt],
      FmtGrid,
      [TargetSpec("grid_rows", "grid-template-rows", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "col_span",
      [ParamInt],
      FmtSpan,
      [TargetSpec("col_span", "grid-column", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "row_span",
      [ParamInt],
      FmtSpan,
      [TargetSpec("row_span", "grid-row", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "inset",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("top", "top", None),
        TargetSpec("right", "right", None),
        TargetSpec("bottom", "bottom", None),
        TargetSpec("left", "left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "inset_x",
      [ParamInt],
      FmtSpace,
      [TargetSpec("left", "left", None), TargetSpec("right", "right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "inset_y",
      [ParamInt],
      FmtSpace,
      [TargetSpec("top", "top", None), TargetSpec("bottom", "bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "top",
      [ParamInt],
      FmtSpace,
      [TargetSpec("top", "top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "right",
      [ParamInt],
      FmtSpace,
      [TargetSpec("right", "right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "bottom",
      [ParamInt],
      FmtSpace,
      [TargetSpec("bottom", "bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "left",
      [ParamInt],
      FmtSpace,
      [TargetSpec("left", "left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "top_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("top", "top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "right_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("right", "right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "bottom_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("bottom", "bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "left_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("left", "left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "z",
      [ParamInt],
      FmtInt,
      [TargetSpec("z", "z-index", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "p",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pr", "padding-right", None),
        TargetSpec("pb", "padding-bottom", None),
        TargetSpec("pl", "padding-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "px",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("pl", "padding-left", None),
        TargetSpec("pr", "padding-right", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "py",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pb", "padding-bottom", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "pt",
      [ParamInt],
      FmtSpace,
      [TargetSpec("pt", "padding-top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pr",
      [ParamInt],
      FmtSpace,
      [TargetSpec("pr", "padding-right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pb",
      [ParamInt],
      FmtSpace,
      [TargetSpec("pb", "padding-bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pl",
      [ParamInt],
      FmtSpace,
      [TargetSpec("pl", "padding-left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "p_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pr", "padding-right", None),
        TargetSpec("pb", "padding-bottom", None),
        TargetSpec("pl", "padding-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "px_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("pl", "padding-left", None),
        TargetSpec("pr", "padding-right", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "py_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pb", "padding-bottom", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "pt_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("pt", "padding-top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pr_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("pr", "padding-right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pb_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("pb", "padding-bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "pl_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("pl", "padding-left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "p_rem",
      [ParamFloat],
      FmtRem,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pr", "padding-right", None),
        TargetSpec("pb", "padding-bottom", None),
        TargetSpec("pl", "padding-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "p_raw",
      [ParamString],
      FmtRaw,
      [
        TargetSpec("pt", "padding-top", None),
        TargetSpec("pr", "padding-right", None),
        TargetSpec("pb", "padding-bottom", None),
        TargetSpec("pl", "padding-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "m",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("mt", "margin-top", None),
        TargetSpec("mr", "margin-right", None),
        TargetSpec("mb", "margin-bottom", None),
        TargetSpec("ml", "margin-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "mx",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("ml", "margin-left", None),
        TargetSpec("mr", "margin-right", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "my",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("mt", "margin-top", None),
        TargetSpec("mb", "margin-bottom", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "mt",
      [ParamInt],
      FmtSpace,
      [TargetSpec("mt", "margin-top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "mr",
      [ParamInt],
      FmtSpace,
      [TargetSpec("mr", "margin-right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "mb",
      [ParamInt],
      FmtSpace,
      [TargetSpec("mb", "margin-bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "ml",
      [ParamInt],
      FmtSpace,
      [TargetSpec("ml", "margin-left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "m_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("mt", "margin-top", None),
        TargetSpec("mr", "margin-right", None),
        TargetSpec("mb", "margin-bottom", None),
        TargetSpec("ml", "margin-left", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "mt_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("mt", "margin-top", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "mr_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("mr", "margin-right", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "mb_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("mb", "margin-bottom", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "ml_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("ml", "margin-left", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "gap",
      [ParamInt],
      FmtSpace,
      [
        TargetSpec("row_gap", "row-gap", None),
        TargetSpec("col_gap", "column-gap", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "gap_x",
      [ParamInt],
      FmtSpace,
      [TargetSpec("col_gap", "column-gap", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "gap_y",
      [ParamInt],
      FmtSpace,
      [TargetSpec("row_gap", "row-gap", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "gap_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("row_gap", "row-gap", None),
        TargetSpec("col_gap", "column-gap", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "w",
      [ParamInt],
      FmtSpace,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h",
      [ParamInt],
      FmtSpace,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "size",
      [ParamInt],
      FmtSpace,
      [TargetSpec("w", "width", None), TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_rem",
      [ParamFloat],
      FmtRem,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h_rem",
      [ParamFloat],
      FmtRem,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_pct",
      [ParamFloat],
      FmtPct,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h_pct",
      [ParamFloat],
      FmtPct,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_frac",
      [ParamInt, ParamInt],
      FmtFrac,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h_frac",
      [ParamInt, ParamInt],
      FmtFrac,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_raw",
      [ParamString],
      FmtRaw,
      [TargetSpec("w", "width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "h_raw",
      [ParamString],
      FmtRaw,
      [TargetSpec("h", "height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "w_var",
      [ParamLenVar],
      FmtLenVar,
      [TargetSpec("w", "width", None)],
      False,
      Some("len_var_token_must_be_static_const"),
    ),
    ParamUtilSpec(
      "h_var",
      [ParamLenVar],
      FmtLenVar,
      [TargetSpec("h", "height", None)],
      False,
      Some("len_var_token_must_be_static_const"),
    ),
    ParamUtilSpec(
      "min_w",
      [ParamInt],
      FmtSpace,
      [TargetSpec("min_w", "min-width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "min_h",
      [ParamInt],
      FmtSpace,
      [TargetSpec("min_h", "min-height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "max_w",
      [ParamInt],
      FmtSpace,
      [TargetSpec("max_w", "max-width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "max_h",
      [ParamInt],
      FmtSpace,
      [TargetSpec("max_h", "max-height", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "max_w_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("max_w", "max-width", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "color",
      [ParamColor],
      FmtColor,
      [TargetSpec("color", "color", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "text_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("font_size", "font-size", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "bg",
      [ParamColor],
      FmtColor,
      [TargetSpec("bg", "background-color", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "border_color",
      [ParamColor],
      FmtColor,
      [TargetSpec("border_color", "border-color", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "border_w",
      [ParamInt],
      FmtBorderW,
      [
        TargetSpec("btw", "border-top-width", None),
        TargetSpec("brw", "border-right-width", None),
        TargetSpec("bbw", "border-bottom-width", None),
        TargetSpec("blw", "border-left-width", None),
        TargetSpec("border_style", "border-style", Some("solid")),
      ],
      False,
      Some("conditional_border_style_depends_on_zero_check"),
    ),
    ParamUtilSpec(
      "rounded_px",
      [ParamInt],
      FmtPx,
      [
        TargetSpec("rtl", "border-top-left-radius", None),
        TargetSpec("rtr", "border-top-right-radius", None),
        TargetSpec("rbr", "border-bottom-right-radius", None),
        TargetSpec("rbl", "border-bottom-left-radius", None),
      ],
      True,
      None,
    ),
    ParamUtilSpec(
      "rounded_var",
      [ParamLenVar],
      FmtLenVar,
      [
        TargetSpec("rtl", "border-top-left-radius", None),
        TargetSpec("rtr", "border-top-right-radius", None),
        TargetSpec("rbr", "border-bottom-right-radius", None),
        TargetSpec("rbl", "border-bottom-left-radius", None),
      ],
      False,
      Some("len_var_token_must_be_static_const"),
    ),
    ParamUtilSpec(
      "rounded_tl_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("rtl", "border-top-left-radius", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "rounded_tr_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("rtr", "border-top-right-radius", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "rounded_br_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("rbr", "border-bottom-right-radius", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "rounded_bl_px",
      [ParamInt],
      FmtPx,
      [TargetSpec("rbl", "border-bottom-left-radius", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "opacity",
      [ParamInt],
      FmtOpacity,
      [TargetSpec("opacity", "opacity", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "duration",
      [ParamInt],
      FmtMs,
      [TargetSpec("trans_dur", "transition-duration", None)],
      True,
      None,
    ),
    ParamUtilSpec(
      "content",
      [ParamString],
      FmtContent,
      [TargetSpec("content", "content", None)],
      True,
      None,
    ),
  ]
}

pub fn lookup_dynamic_recipe(name: String) -> Option(DynamicRecipe) {
  case name {
    "grid_cols" ->
      Some(
        DynamicRecipe("grid_cols", [ParamInt], FmtGrid, [
          DynTargetSpec(ir.GridCols, "grid-template-columns"),
        ]),
      )
    "grid_rows" ->
      Some(
        DynamicRecipe("grid_rows", [ParamInt], FmtGrid, [
          DynTargetSpec(ir.GridRows, "grid-template-rows"),
        ]),
      )
    "col_span" ->
      Some(
        DynamicRecipe("col_span", [ParamInt], FmtSpan, [
          DynTargetSpec(ir.ColSpan, "grid-column"),
        ]),
      )
    "row_span" ->
      Some(
        DynamicRecipe("row_span", [ParamInt], FmtSpan, [
          DynTargetSpec(ir.RowSpan, "grid-row"),
        ]),
      )
    "inset" ->
      Some(
        DynamicRecipe("inset", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Top, "top"),
          DynTargetSpec(ir.Right, "right"),
          DynTargetSpec(ir.Bottom, "bottom"),
          DynTargetSpec(ir.Left, "left"),
        ]),
      )
    "inset_x" ->
      Some(
        DynamicRecipe("inset_x", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Left, "left"),
          DynTargetSpec(ir.Right, "right"),
        ]),
      )
    "inset_y" ->
      Some(
        DynamicRecipe("inset_y", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Top, "top"),
          DynTargetSpec(ir.Bottom, "bottom"),
        ]),
      )
    "top" ->
      Some(
        DynamicRecipe("top", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Top, "top"),
        ]),
      )
    "right" ->
      Some(
        DynamicRecipe("right", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Right, "right"),
        ]),
      )
    "bottom" ->
      Some(
        DynamicRecipe("bottom", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Bottom, "bottom"),
        ]),
      )
    "left" ->
      Some(
        DynamicRecipe("left", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Left, "left"),
        ]),
      )
    "top_px" ->
      Some(
        DynamicRecipe("top_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Top, "top"),
        ]),
      )
    "right_px" ->
      Some(
        DynamicRecipe("right_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Right, "right"),
        ]),
      )
    "bottom_px" ->
      Some(
        DynamicRecipe("bottom_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Bottom, "bottom"),
        ]),
      )
    "left_px" ->
      Some(
        DynamicRecipe("left_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Left, "left"),
        ]),
      )
    "z" ->
      Some(
        DynamicRecipe("z", [ParamInt], FmtInt, [DynTargetSpec(ir.Z, "z-index")]),
      )
    "p" ->
      Some(
        DynamicRecipe("p", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pr, "padding-right"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "px" ->
      Some(
        DynamicRecipe("px", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pl, "padding-left"),
          DynTargetSpec(ir.Pr, "padding-right"),
        ]),
      )
    "py" ->
      Some(
        DynamicRecipe("py", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
        ]),
      )
    "pt" ->
      Some(
        DynamicRecipe("pt", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pt, "padding-top"),
        ]),
      )
    "pr" ->
      Some(
        DynamicRecipe("pr", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pr, "padding-right"),
        ]),
      )
    "pb" ->
      Some(
        DynamicRecipe("pb", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pb, "padding-bottom"),
        ]),
      )
    "pl" ->
      Some(
        DynamicRecipe("pl", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "p_px" ->
      Some(
        DynamicRecipe("p_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pr, "padding-right"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "px_px" ->
      Some(
        DynamicRecipe("px_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pl, "padding-left"),
          DynTargetSpec(ir.Pr, "padding-right"),
        ]),
      )
    "py_px" ->
      Some(
        DynamicRecipe("py_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
        ]),
      )
    "pt_px" ->
      Some(
        DynamicRecipe("pt_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pt, "padding-top"),
        ]),
      )
    "pr_px" ->
      Some(
        DynamicRecipe("pr_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pr, "padding-right"),
        ]),
      )
    "pb_px" ->
      Some(
        DynamicRecipe("pb_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pb, "padding-bottom"),
        ]),
      )
    "pl_px" ->
      Some(
        DynamicRecipe("pl_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "p_rem" ->
      Some(
        DynamicRecipe("p_rem", [ParamFloat], FmtRem, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pr, "padding-right"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "p_raw" ->
      Some(
        DynamicRecipe("p_raw", [ParamString], FmtRaw, [
          DynTargetSpec(ir.Pt, "padding-top"),
          DynTargetSpec(ir.Pr, "padding-right"),
          DynTargetSpec(ir.Pb, "padding-bottom"),
          DynTargetSpec(ir.Pl, "padding-left"),
        ]),
      )
    "m" ->
      Some(
        DynamicRecipe("m", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Mt, "margin-top"),
          DynTargetSpec(ir.Mr, "margin-right"),
          DynTargetSpec(ir.Mb, "margin-bottom"),
          DynTargetSpec(ir.Ml, "margin-left"),
        ]),
      )
    "mx" ->
      Some(
        DynamicRecipe("mx", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Ml, "margin-left"),
          DynTargetSpec(ir.Mr, "margin-right"),
        ]),
      )
    "my" ->
      Some(
        DynamicRecipe("my", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Mt, "margin-top"),
          DynTargetSpec(ir.Mb, "margin-bottom"),
        ]),
      )
    "mt" ->
      Some(
        DynamicRecipe("mt", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Mt, "margin-top"),
        ]),
      )
    "mr" ->
      Some(
        DynamicRecipe("mr", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Mr, "margin-right"),
        ]),
      )
    "mb" ->
      Some(
        DynamicRecipe("mb", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Mb, "margin-bottom"),
        ]),
      )
    "ml" ->
      Some(
        DynamicRecipe("ml", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.Ml, "margin-left"),
        ]),
      )
    "m_px" ->
      Some(
        DynamicRecipe("m_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Mt, "margin-top"),
          DynTargetSpec(ir.Mr, "margin-right"),
          DynTargetSpec(ir.Mb, "margin-bottom"),
          DynTargetSpec(ir.Ml, "margin-left"),
        ]),
      )
    "mt_px" ->
      Some(
        DynamicRecipe("mt_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Mt, "margin-top"),
        ]),
      )
    "mr_px" ->
      Some(
        DynamicRecipe("mr_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Mr, "margin-right"),
        ]),
      )
    "mb_px" ->
      Some(
        DynamicRecipe("mb_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Mb, "margin-bottom"),
        ]),
      )
    "ml_px" ->
      Some(
        DynamicRecipe("ml_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Ml, "margin-left"),
        ]),
      )
    "gap" ->
      Some(
        DynamicRecipe("gap", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.RowGap, "row-gap"),
          DynTargetSpec(ir.ColGap, "column-gap"),
        ]),
      )
    "gap_x" ->
      Some(
        DynamicRecipe("gap_x", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.ColGap, "column-gap"),
        ]),
      )
    "gap_y" ->
      Some(
        DynamicRecipe("gap_y", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.RowGap, "row-gap"),
        ]),
      )
    "gap_px" ->
      Some(
        DynamicRecipe("gap_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.RowGap, "row-gap"),
          DynTargetSpec(ir.ColGap, "column-gap"),
        ]),
      )
    "w" ->
      Some(
        DynamicRecipe("w", [ParamInt], FmtSpace, [DynTargetSpec(ir.W, "width")]),
      )
    "h" ->
      Some(
        DynamicRecipe("h", [ParamInt], FmtSpace, [DynTargetSpec(ir.H, "height")]),
      )
    "size" ->
      Some(
        DynamicRecipe("size", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.W, "width"),
          DynTargetSpec(ir.H, "height"),
        ]),
      )
    "w_px" ->
      Some(
        DynamicRecipe("w_px", [ParamInt], FmtPx, [DynTargetSpec(ir.W, "width")]),
      )
    "h_px" ->
      Some(
        DynamicRecipe("h_px", [ParamInt], FmtPx, [DynTargetSpec(ir.H, "height")]),
      )
    "w_rem" ->
      Some(
        DynamicRecipe("w_rem", [ParamFloat], FmtRem, [
          DynTargetSpec(ir.W, "width"),
        ]),
      )
    "h_rem" ->
      Some(
        DynamicRecipe("h_rem", [ParamFloat], FmtRem, [
          DynTargetSpec(ir.H, "height"),
        ]),
      )
    "w_pct" ->
      Some(
        DynamicRecipe("w_pct", [ParamFloat], FmtPct, [
          DynTargetSpec(ir.W, "width"),
        ]),
      )
    "h_pct" ->
      Some(
        DynamicRecipe("h_pct", [ParamFloat], FmtPct, [
          DynTargetSpec(ir.H, "height"),
        ]),
      )
    "w_frac" ->
      Some(
        DynamicRecipe("w_frac", [ParamInt, ParamInt], FmtFrac, [
          DynTargetSpec(ir.W, "width"),
        ]),
      )
    "h_frac" ->
      Some(
        DynamicRecipe("h_frac", [ParamInt, ParamInt], FmtFrac, [
          DynTargetSpec(ir.H, "height"),
        ]),
      )
    "w_raw" ->
      Some(
        DynamicRecipe("w_raw", [ParamString], FmtRaw, [
          DynTargetSpec(ir.W, "width"),
        ]),
      )
    "h_raw" ->
      Some(
        DynamicRecipe("h_raw", [ParamString], FmtRaw, [
          DynTargetSpec(ir.H, "height"),
        ]),
      )
    "min_w" ->
      Some(
        DynamicRecipe("min_w", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.MinW, "min-width"),
        ]),
      )
    "min_h" ->
      Some(
        DynamicRecipe("min_h", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.MinH, "min-height"),
        ]),
      )
    "max_w" ->
      Some(
        DynamicRecipe("max_w", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.MaxW, "max-width"),
        ]),
      )
    "max_h" ->
      Some(
        DynamicRecipe("max_h", [ParamInt], FmtSpace, [
          DynTargetSpec(ir.MaxH, "max-height"),
        ]),
      )
    "max_w_px" ->
      Some(
        DynamicRecipe("max_w_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.MaxW, "max-width"),
        ]),
      )
    "color" ->
      Some(
        DynamicRecipe("color", [ParamColor], FmtColor, [
          DynTargetSpec(ir.Color, "color"),
        ]),
      )
    "text_px" ->
      Some(
        DynamicRecipe("text_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.FontSize, "font-size"),
        ]),
      )
    "bg" ->
      Some(
        DynamicRecipe("bg", [ParamColor], FmtColor, [
          DynTargetSpec(ir.Bg, "background-color"),
        ]),
      )
    "border_color" ->
      Some(
        DynamicRecipe("border_color", [ParamColor], FmtColor, [
          DynTargetSpec(ir.BorderColor, "border-color"),
        ]),
      )
    "rounded_px" ->
      Some(
        DynamicRecipe("rounded_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Rtl, "border-top-left-radius"),
          DynTargetSpec(ir.Rtr, "border-top-right-radius"),
          DynTargetSpec(ir.Rbr, "border-bottom-right-radius"),
          DynTargetSpec(ir.Rbl, "border-bottom-left-radius"),
        ]),
      )
    "rounded_tl_px" ->
      Some(
        DynamicRecipe("rounded_tl_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Rtl, "border-top-left-radius"),
        ]),
      )
    "rounded_tr_px" ->
      Some(
        DynamicRecipe("rounded_tr_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Rtr, "border-top-right-radius"),
        ]),
      )
    "rounded_br_px" ->
      Some(
        DynamicRecipe("rounded_br_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Rbr, "border-bottom-right-radius"),
        ]),
      )
    "rounded_bl_px" ->
      Some(
        DynamicRecipe("rounded_bl_px", [ParamInt], FmtPx, [
          DynTargetSpec(ir.Rbl, "border-bottom-left-radius"),
        ]),
      )
    "opacity" ->
      Some(
        DynamicRecipe("opacity", [ParamInt], FmtOpacity, [
          DynTargetSpec(ir.Opacity, "opacity"),
        ]),
      )
    "duration" ->
      Some(
        DynamicRecipe("duration", [ParamInt], FmtMs, [
          DynTargetSpec(ir.TransDur, "transition-duration"),
        ]),
      )
    "content" ->
      Some(
        DynamicRecipe("content", [ParamString], FmtContent, [
          DynTargetSpec(ir.Content, "content"),
        ]),
      )
    _ -> None
  }
}

pub fn lookup_dynamic_exclusion(name: String) -> Option(String) {
  case name {
    "w_var" -> Some("len_var_token_must_be_static_const")
    "h_var" -> Some("len_var_token_must_be_static_const")
    "border_w" -> Some("conditional_border_style_depends_on_zero_check")
    "rounded_var" -> Some("len_var_token_must_be_static_const")
    _ -> None
  }
}

pub fn lookup_var_setter(name: String) -> Option(VarSetterSpec) {
  case name {
    "set_color" -> Some(VarSetterSpec("set_color", "ColorVar", FmtColor))
    "set_len_px" -> Some(VarSetterSpec("set_len_px", "LenVar", FmtPx))
    "set_len_rem" -> Some(VarSetterSpec("set_len_rem", "LenVar", FmtRem))
    "set_len_raw" -> Some(VarSetterSpec("set_len_raw", "LenVar", FmtRaw))
    _ -> None
  }
}

pub fn eval_static_param(
  name: String,
  args: List(ParamArg),
) -> Result(ir.Decl, String) {
  case name {
    "grid_cols" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.GridCols, "grid-template-columns", fmt.fmt_grid(a0)))
        _ -> Error("Invalid arguments for s.grid_cols")
      }
    "grid_rows" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.GridRows, "grid-template-rows", fmt.fmt_grid(a0)))
        _ -> Error("Invalid arguments for s.grid_rows")
      }
    "col_span" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.ColSpan, "grid-column", fmt.fmt_span(a0)))
        _ -> Error("Invalid arguments for s.col_span")
      }
    "row_span" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.RowSpan, "grid-row", fmt.fmt_span(a0)))
        _ -> Error("Invalid arguments for s.row_span")
      }
    "inset" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Top, "top", v),
              ir.Atom(ir.Right, "right", v),
              ir.Atom(ir.Bottom, "bottom", v),
              ir.Atom(ir.Left, "left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.inset")
      }
    "inset_x" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([ir.Atom(ir.Left, "left", v), ir.Atom(ir.Right, "right", v)]),
          )
        }
        _ -> Error("Invalid arguments for s.inset_x")
      }
    "inset_y" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([ir.Atom(ir.Top, "top", v), ir.Atom(ir.Bottom, "bottom", v)]),
          )
        }
        _ -> Error("Invalid arguments for s.inset_y")
      }
    "top" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Top, "top", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.top")
      }
    "right" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Right, "right", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.right")
      }
    "bottom" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Bottom, "bottom", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.bottom")
      }
    "left" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Left, "left", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.left")
      }
    "top_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Top, "top", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.top_px")
      }
    "right_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Right, "right", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.right_px")
      }
    "bottom_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Bottom, "bottom", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.bottom_px")
      }
    "left_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Left, "left", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.left_px")
      }
    "z" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Z, "z-index", int.to_string(a0)))
        _ -> Error("Invalid arguments for s.z")
      }
    "p" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pr, "padding-right", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
              ir.Atom(ir.Pl, "padding-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.p")
      }
    "px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pl, "padding-left", v),
              ir.Atom(ir.Pr, "padding-right", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.px")
      }
    "py" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.py")
      }
    "pt" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pt, "padding-top", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.pt")
      }
    "pr" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pr, "padding-right", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.pr")
      }
    "pb" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pb, "padding-bottom", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.pb")
      }
    "pl" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pl, "padding-left", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.pl")
      }
    "p_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pr, "padding-right", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
              ir.Atom(ir.Pl, "padding-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.p_px")
      }
    "px_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pl, "padding-left", v),
              ir.Atom(ir.Pr, "padding-right", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.px_px")
      }
    "py_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.py_px")
      }
    "pt_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pt, "padding-top", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.pt_px")
      }
    "pr_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pr, "padding-right", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.pr_px")
      }
    "pb_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pb, "padding-bottom", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.pb_px")
      }
    "pl_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Pl, "padding-left", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.pl_px")
      }
    "p_rem" ->
      case args {
        [ArgFloat(a0)] -> {
          let v = fmt.fmt_rem(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pr, "padding-right", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
              ir.Atom(ir.Pl, "padding-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.p_rem")
      }
    "p_raw" ->
      case args {
        [ArgString(a0)] -> {
          let v = a0
          Ok(
            ir.Many([
              ir.Atom(ir.Pt, "padding-top", v),
              ir.Atom(ir.Pr, "padding-right", v),
              ir.Atom(ir.Pb, "padding-bottom", v),
              ir.Atom(ir.Pl, "padding-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.p_raw")
      }
    "m" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Mt, "margin-top", v),
              ir.Atom(ir.Mr, "margin-right", v),
              ir.Atom(ir.Mb, "margin-bottom", v),
              ir.Atom(ir.Ml, "margin-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.m")
      }
    "mx" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Ml, "margin-left", v),
              ir.Atom(ir.Mr, "margin-right", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.mx")
      }
    "my" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Mt, "margin-top", v),
              ir.Atom(ir.Mb, "margin-bottom", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.my")
      }
    "mt" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mt, "margin-top", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.mt")
      }
    "mr" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mr, "margin-right", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.mr")
      }
    "mb" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mb, "margin-bottom", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.mb")
      }
    "ml" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Ml, "margin-left", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.ml")
      }
    "m_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Mt, "margin-top", v),
              ir.Atom(ir.Mr, "margin-right", v),
              ir.Atom(ir.Mb, "margin-bottom", v),
              ir.Atom(ir.Ml, "margin-left", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.m_px")
      }
    "mt_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mt, "margin-top", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.mt_px")
      }
    "mr_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mr, "margin-right", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.mr_px")
      }
    "mb_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Mb, "margin-bottom", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.mb_px")
      }
    "ml_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Ml, "margin-left", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.ml_px")
      }
    "gap" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.RowGap, "row-gap", v),
              ir.Atom(ir.ColGap, "column-gap", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.gap")
      }
    "gap_x" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.ColGap, "column-gap", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.gap_x")
      }
    "gap_y" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.RowGap, "row-gap", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.gap_y")
      }
    "gap_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.RowGap, "row-gap", v),
              ir.Atom(ir.ColGap, "column-gap", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.gap_px")
      }
    "w" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.W, "width", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.w")
      }
    "h" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.H, "height", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.h")
      }
    "size" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_space(a0)
          Ok(ir.Many([ir.Atom(ir.W, "width", v), ir.Atom(ir.H, "height", v)]))
        }
        _ -> Error("Invalid arguments for s.size")
      }
    "w_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.W, "width", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.w_px")
      }
    "h_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.H, "height", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.h_px")
      }
    "w_rem" ->
      case args {
        [ArgFloat(a0)] -> Ok(ir.Atom(ir.W, "width", fmt.fmt_rem(a0)))
        _ -> Error("Invalid arguments for s.w_rem")
      }
    "h_rem" ->
      case args {
        [ArgFloat(a0)] -> Ok(ir.Atom(ir.H, "height", fmt.fmt_rem(a0)))
        _ -> Error("Invalid arguments for s.h_rem")
      }
    "w_pct" ->
      case args {
        [ArgFloat(a0)] -> Ok(ir.Atom(ir.W, "width", fmt.fmt_pct(a0)))
        _ -> Error("Invalid arguments for s.w_pct")
      }
    "h_pct" ->
      case args {
        [ArgFloat(a0)] -> Ok(ir.Atom(ir.H, "height", fmt.fmt_pct(a0)))
        _ -> Error("Invalid arguments for s.h_pct")
      }
    "w_frac" ->
      case args {
        [ArgInt(a0), ArgInt(a1)] ->
          Ok(ir.Atom(ir.W, "width", fmt.fmt_frac(a0, a1)))
        _ -> Error("Invalid arguments for s.w_frac")
      }
    "h_frac" ->
      case args {
        [ArgInt(a0), ArgInt(a1)] ->
          Ok(ir.Atom(ir.H, "height", fmt.fmt_frac(a0, a1)))
        _ -> Error("Invalid arguments for s.h_frac")
      }
    "w_raw" ->
      case args {
        [ArgString(a0)] -> Ok(ir.Atom(ir.W, "width", a0))
        _ -> Error("Invalid arguments for s.w_raw")
      }
    "h_raw" ->
      case args {
        [ArgString(a0)] -> Ok(ir.Atom(ir.H, "height", a0))
        _ -> Error("Invalid arguments for s.h_raw")
      }
    "w_var" ->
      case args {
        [ArgVarName(a0)] ->
          Ok(ir.Atom(ir.W, "width", "var(" <> fmt.normalize_var_name(a0) <> ")"))
        _ -> Error("Invalid arguments for s.w_var")
      }
    "h_var" ->
      case args {
        [ArgVarName(a0)] ->
          Ok(ir.Atom(
            ir.H,
            "height",
            "var(" <> fmt.normalize_var_name(a0) <> ")",
          ))
        _ -> Error("Invalid arguments for s.h_var")
      }
    "min_w" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.MinW, "min-width", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.min_w")
      }
    "min_h" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.MinH, "min-height", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.min_h")
      }
    "max_w" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.MaxW, "max-width", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.max_w")
      }
    "max_h" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.MaxH, "max-height", fmt.fmt_space(a0)))
        _ -> Error("Invalid arguments for s.max_h")
      }
    "max_w_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.MaxW, "max-width", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.max_w_px")
      }
    "color" ->
      case args {
        [ArgString(a0)] -> Ok(ir.Atom(ir.Color, "color", a0))
        _ -> Error("Invalid arguments for s.color")
      }
    "text_px" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.FontSize, "font-size", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.text_px")
      }
    "bg" ->
      case args {
        [ArgString(a0)] -> Ok(ir.Atom(ir.Bg, "background-color", a0))
        _ -> Error("Invalid arguments for s.bg")
      }
    "border_color" ->
      case args {
        [ArgString(a0)] -> Ok(ir.Atom(ir.BorderColor, "border-color", a0))
        _ -> Error("Invalid arguments for s.border_color")
      }
    "border_w" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          case a0 == 0 {
            True ->
              Ok(
                ir.Many([
                  ir.Atom(ir.Btw, "border-top-width", v),
                  ir.Atom(ir.Brw, "border-right-width", v),
                  ir.Atom(ir.Bbw, "border-bottom-width", v),
                  ir.Atom(ir.Blw, "border-left-width", v),
                ]),
              )
            False ->
              Ok(
                ir.Many([
                  ir.Atom(ir.Btw, "border-top-width", v),
                  ir.Atom(ir.Brw, "border-right-width", v),
                  ir.Atom(ir.Bbw, "border-bottom-width", v),
                  ir.Atom(ir.Blw, "border-left-width", v),
                  ir.Atom(ir.BorderStyle, "border-style", "solid"),
                ]),
              )
          }
        }
        _ -> Error("Invalid arguments for s.border_w")
      }
    "rounded_px" ->
      case args {
        [ArgInt(a0)] -> {
          let v = fmt.fmt_px(a0)
          Ok(
            ir.Many([
              ir.Atom(ir.Rtl, "border-top-left-radius", v),
              ir.Atom(ir.Rtr, "border-top-right-radius", v),
              ir.Atom(ir.Rbr, "border-bottom-right-radius", v),
              ir.Atom(ir.Rbl, "border-bottom-left-radius", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.rounded_px")
      }
    "rounded_var" ->
      case args {
        [ArgVarName(a0)] -> {
          let v = "var(" <> fmt.normalize_var_name(a0) <> ")"
          Ok(
            ir.Many([
              ir.Atom(ir.Rtl, "border-top-left-radius", v),
              ir.Atom(ir.Rtr, "border-top-right-radius", v),
              ir.Atom(ir.Rbr, "border-bottom-right-radius", v),
              ir.Atom(ir.Rbl, "border-bottom-left-radius", v),
            ]),
          )
        }
        _ -> Error("Invalid arguments for s.rounded_var")
      }
    "rounded_tl_px" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.Rtl, "border-top-left-radius", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.rounded_tl_px")
      }
    "rounded_tr_px" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.Rtr, "border-top-right-radius", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.rounded_tr_px")
      }
    "rounded_br_px" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.Rbr, "border-bottom-right-radius", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.rounded_br_px")
      }
    "rounded_bl_px" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(ir.Rbl, "border-bottom-left-radius", fmt.fmt_px(a0)))
        _ -> Error("Invalid arguments for s.rounded_bl_px")
      }
    "opacity" ->
      case args {
        [ArgInt(a0)] -> Ok(ir.Atom(ir.Opacity, "opacity", fmt.fmt_opacity(a0)))
        _ -> Error("Invalid arguments for s.opacity")
      }
    "duration" ->
      case args {
        [ArgInt(a0)] ->
          Ok(ir.Atom(
            ir.TransDur,
            "transition-duration",
            int.to_string(a0) <> "ms",
          ))
        _ -> Error("Invalid arguments for s.duration")
      }
    "content" ->
      case args {
        [ArgString(a0)] ->
          Ok(ir.Atom(ir.Content, "content", fmt.fmt_content(a0)))
        _ -> Error("Invalid arguments for s.content")
      }
    "set_color" ->
      case args {
        [ArgVarName(vn), ArgString(val)] ->
          Ok(ir.VarSet(fmt.normalize_var_name(vn), val))
        _ -> Error("Invalid arguments for s.set_color")
      }
    "set_len_px" ->
      case args {
        [ArgVarName(vn), ArgInt(val)] ->
          Ok(ir.VarSet(fmt.normalize_var_name(vn), fmt.fmt_px(val)))
        _ -> Error("Invalid arguments for s.set_len_px")
      }
    "set_len_rem" ->
      case args {
        [ArgVarName(vn), ArgFloat(val)] ->
          Ok(ir.VarSet(fmt.normalize_var_name(vn), fmt.fmt_rem(val)))
        _ -> Error("Invalid arguments for s.set_len_rem")
      }
    "set_len_raw" ->
      case args {
        [ArgVarName(vn), ArgString(val)] ->
          Ok(ir.VarSet(fmt.normalize_var_name(vn), val))
        _ -> Error("Invalid arguments for s.set_len_raw")
      }
    _ -> Error("Unknown s." <> name <> " utility")
  }
}

pub fn eval_c_const(name: String) -> Option(String) {
  case name {
    "transparent" -> Some("transparent")
    "current" -> Some("currentColor")
    "white" -> Some("#fff")
    "black" -> Some("#000")
    "slate_50" -> Some("oklch(98.4% 0.003 247.858)")
    "slate_100" -> Some("oklch(96.8% 0.007 247.896)")
    "slate_200" -> Some("oklch(92.9% 0.013 255.508)")
    "slate_300" -> Some("oklch(86.9% 0.022 252.894)")
    "slate_400" -> Some("oklch(70.4% 0.04 256.788)")
    "slate_500" -> Some("oklch(55.4% 0.046 257.417)")
    "slate_600" -> Some("oklch(44.6% 0.043 257.281)")
    "slate_700" -> Some("oklch(37.2% 0.044 257.287)")
    "slate_800" -> Some("oklch(27.9% 0.041 260.031)")
    "slate_900" -> Some("oklch(20.8% 0.042 265.755)")
    "slate_950" -> Some("oklch(12.9% 0.042 264.695)")
    "gray_50" -> Some("oklch(98.5% 0.002 247.839)")
    "gray_100" -> Some("oklch(96.7% 0.003 264.542)")
    "gray_200" -> Some("oklch(92.8% 0.006 264.531)")
    "gray_300" -> Some("oklch(87.2% 0.01 258.338)")
    "gray_400" -> Some("oklch(70.7% 0.022 261.325)")
    "gray_500" -> Some("oklch(55.1% 0.027 264.364)")
    "gray_600" -> Some("oklch(44.6% 0.03 256.802)")
    "gray_700" -> Some("oklch(37.3% 0.034 259.733)")
    "gray_800" -> Some("oklch(27.8% 0.033 256.848)")
    "gray_900" -> Some("oklch(21% 0.034 264.665)")
    "gray_950" -> Some("oklch(13% 0.028 261.692)")
    "zinc_50" -> Some("oklch(98.5% 0 none)")
    "zinc_100" -> Some("oklch(96.7% 0.001 286.375)")
    "zinc_200" -> Some("oklch(92% 0.004 286.32)")
    "zinc_300" -> Some("oklch(87.1% 0.006 286.286)")
    "zinc_400" -> Some("oklch(70.5% 0.015 286.067)")
    "zinc_500" -> Some("oklch(55.2% 0.016 285.938)")
    "zinc_600" -> Some("oklch(44.2% 0.017 285.786)")
    "zinc_700" -> Some("oklch(37% 0.013 285.805)")
    "zinc_800" -> Some("oklch(27.4% 0.006 286.033)")
    "zinc_900" -> Some("oklch(21% 0.006 285.885)")
    "zinc_950" -> Some("oklch(14.1% 0.005 285.823)")
    "blue_50" -> Some("oklch(97% 0.014 254.604)")
    "blue_100" -> Some("oklch(93.2% 0.032 255.585)")
    "blue_200" -> Some("oklch(88.2% 0.059 254.128)")
    "blue_300" -> Some("oklch(80.9% 0.105 251.813)")
    "blue_400" -> Some("oklch(70.7% 0.165 254.624)")
    "blue_500" -> Some("oklch(62.3% 0.214 259.815)")
    "blue_600" -> Some("oklch(54.6% 0.245 262.881)")
    "blue_700" -> Some("oklch(48.8% 0.243 264.376)")
    "blue_800" -> Some("oklch(42.4% 0.199 265.638)")
    "blue_900" -> Some("oklch(37.9% 0.146 265.522)")
    "blue_950" -> Some("oklch(28.2% 0.091 267.935)")
    "emerald_50" -> Some("oklch(97.9% 0.021 166.113)")
    "emerald_100" -> Some("oklch(95% 0.052 163.051)")
    "emerald_200" -> Some("oklch(90.5% 0.093 164.15)")
    "emerald_300" -> Some("oklch(84.5% 0.143 164.978)")
    "emerald_400" -> Some("oklch(76.5% 0.177 163.223)")
    "emerald_500" -> Some("oklch(69.6% 0.17 162.48)")
    "emerald_600" -> Some("oklch(59.6% 0.145 163.225)")
    "emerald_700" -> Some("oklch(50.8% 0.118 165.612)")
    "emerald_800" -> Some("oklch(43.2% 0.095 166.913)")
    "emerald_900" -> Some("oklch(37.8% 0.077 168.94)")
    "emerald_950" -> Some("oklch(26.2% 0.051 172.552)")
    "amber_50" -> Some("oklch(98.7% 0.022 95.277)")
    "amber_100" -> Some("oklch(96.2% 0.059 95.617)")
    "amber_200" -> Some("oklch(92.4% 0.12 95.746)")
    "amber_300" -> Some("oklch(87.9% 0.169 91.605)")
    "amber_400" -> Some("oklch(82.8% 0.189 84.429)")
    "amber_500" -> Some("oklch(76.9% 0.188 70.08)")
    "amber_600" -> Some("oklch(66.6% 0.179 58.318)")
    "amber_700" -> Some("oklch(55.5% 0.163 48.998)")
    "amber_800" -> Some("oklch(47.3% 0.137 46.201)")
    "amber_900" -> Some("oklch(41.4% 0.112 45.904)")
    "amber_950" -> Some("oklch(27.9% 0.077 45.635)")
    "red_50" -> Some("oklch(97.1% 0.013 17.38)")
    "red_100" -> Some("oklch(93.6% 0.032 17.717)")
    "red_200" -> Some("oklch(88.5% 0.062 18.334)")
    "red_300" -> Some("oklch(80.8% 0.114 19.571)")
    "red_400" -> Some("oklch(70.4% 0.191 22.216)")
    "red_500" -> Some("oklch(63.7% 0.237 25.331)")
    "red_600" -> Some("oklch(57.7% 0.245 27.325)")
    "red_700" -> Some("oklch(50.5% 0.213 27.518)")
    "red_800" -> Some("oklch(44.4% 0.177 26.899)")
    "red_900" -> Some("oklch(39.6% 0.141 25.723)")
    "red_950" -> Some("oklch(25.8% 0.092 26.042)")
    _ -> None
  }
}

pub fn eval_c_call(name: String, args: List(CArg)) -> Result(String, String) {
  case name, args {
    "hex", [CArgString(v)] -> Ok(v)
    "oklch", [CArgFloat(l), CArgFloat(ch), CArgFloat(h)] ->
      Ok(fmt.fmt_oklch(l, ch, h))
    "alpha", [CArgString(css), CArgInt(pct)] ->
      Ok(fmt.fmt_color_alpha(css, pct))
    "var", [CArgString(vn)] -> Ok("var(" <> fmt.normalize_var_name(vn) <> ")")
    _, _ -> Error("Invalid c." <> name <> " call")
  }
}

pub fn lookup_condition(name: String) -> Option(ConditionSpec) {
  case name {
    "hover" ->
      Some(ConditionSpec(
        "hover",
        "hover",
        PseudoClass,
        ":hover",
        "",
        304,
        0,
        None,
      ))
    "focus" ->
      Some(ConditionSpec(
        "focus",
        "focus",
        PseudoClass,
        ":focus",
        "",
        305,
        0,
        None,
      ))
    "focus_visible" ->
      Some(ConditionSpec(
        "focus_visible",
        "focus_visible",
        PseudoClass,
        ":focus-visible",
        "",
        306,
        0,
        None,
      ))
    "focus_within" ->
      Some(ConditionSpec(
        "focus_within",
        "focus_within",
        PseudoClass,
        ":focus-within",
        "",
        303,
        0,
        None,
      ))
    "active" ->
      Some(ConditionSpec(
        "active",
        "active",
        PseudoClass,
        ":active",
        "",
        307,
        0,
        None,
      ))
    "disabled" ->
      Some(ConditionSpec(
        "disabled",
        "disabled",
        PseudoClass,
        ":disabled",
        "",
        308,
        0,
        None,
      ))
    "checked" ->
      Some(ConditionSpec(
        "checked",
        "checked",
        PseudoClass,
        ":checked",
        "",
        309,
        0,
        None,
      ))
    "before" ->
      Some(ConditionSpec(
        "before",
        "before",
        PseudoElem,
        "::before",
        "",
        401,
        0,
        None,
      ))
    "after" ->
      Some(ConditionSpec(
        "after",
        "after",
        PseudoElem,
        "::after",
        "",
        402,
        0,
        None,
      ))
    "placeholder" ->
      Some(ConditionSpec(
        "placeholder",
        "placeholder",
        PseudoElem,
        "::placeholder",
        "",
        403,
        0,
        None,
      ))
    "dark" ->
      Some(ConditionSpec("dark", "dark", DarkCond, "", "", 505, 0, None))
    "sm" ->
      Some(ConditionSpec(
        "sm",
        "sm",
        BreakpointCond,
        "",
        "(min-width: 40rem)",
        510,
        0,
        None,
      ))
    "md" ->
      Some(ConditionSpec(
        "md",
        "md",
        BreakpointCond,
        "",
        "(min-width: 48rem)",
        520,
        0,
        None,
      ))
    "lg" ->
      Some(ConditionSpec(
        "lg",
        "lg",
        BreakpointCond,
        "",
        "(min-width: 64rem)",
        530,
        0,
        None,
      ))
    "xl" ->
      Some(ConditionSpec(
        "xl",
        "xl",
        BreakpointCond,
        "",
        "(min-width: 80rem)",
        540,
        0,
        None,
      ))
    "xl2" ->
      Some(ConditionSpec(
        "xl2",
        "xl2",
        BreakpointCond,
        "",
        "(min-width: 96rem)",
        550,
        0,
        None,
      ))
    "media" ->
      Some(ConditionSpec("media", "media", AtRuleCond, "", "", 600, 1, None))
    "container" ->
      Some(ConditionSpec(
        "container",
        "container",
        AtRuleCond,
        "",
        "",
        620,
        2,
        None,
      ))
    "data" ->
      Some(ConditionSpec("data", "data", AttrCond, "", "", 350, 2, None))
    "aria" ->
      Some(ConditionSpec("aria", "aria", AttrCond, "", "", 350, 2, None))
    "aria_expanded" ->
      Some(ConditionSpec(
        "aria_expanded",
        "aria",
        AttrPresetCond,
        "",
        "",
        350,
        0,
        Some(#("expanded", "true")),
      ))
    "aria_selected" ->
      Some(ConditionSpec(
        "aria_selected",
        "aria",
        AttrPresetCond,
        "",
        "",
        350,
        0,
        Some(#("selected", "true")),
      ))
    "aria_disabled" ->
      Some(ConditionSpec(
        "aria_disabled",
        "aria",
        AttrPresetCond,
        "",
        "",
        350,
        0,
        Some(#("disabled", "true")),
      ))
    _ -> None
  }
}

pub fn eval_condition(
  name: String,
  args: List(String),
  children: List(ir.Decl),
) -> Result(ir.Decl, String) {
  case name {
    "hover" ->
      case args {
        [] -> Ok(ir.Cond(ir.Hover, children))
        _ -> Error("Invalid arguments for s.hover")
      }
    "focus" ->
      case args {
        [] -> Ok(ir.Cond(ir.Focus, children))
        _ -> Error("Invalid arguments for s.focus")
      }
    "focus_visible" ->
      case args {
        [] -> Ok(ir.Cond(ir.FocusVisible, children))
        _ -> Error("Invalid arguments for s.focus_visible")
      }
    "focus_within" ->
      case args {
        [] -> Ok(ir.Cond(ir.FocusWithin, children))
        _ -> Error("Invalid arguments for s.focus_within")
      }
    "active" ->
      case args {
        [] -> Ok(ir.Cond(ir.Active, children))
        _ -> Error("Invalid arguments for s.active")
      }
    "disabled" ->
      case args {
        [] -> Ok(ir.Cond(ir.Disabled, children))
        _ -> Error("Invalid arguments for s.disabled")
      }
    "checked" ->
      case args {
        [] -> Ok(ir.Cond(ir.Checked, children))
        _ -> Error("Invalid arguments for s.checked")
      }
    "before" ->
      case args {
        [] -> Ok(ir.Cond(ir.Before, children))
        _ -> Error("Invalid arguments for s.before")
      }
    "after" ->
      case args {
        [] -> Ok(ir.Cond(ir.After, children))
        _ -> Error("Invalid arguments for s.after")
      }
    "placeholder" ->
      case args {
        [] -> Ok(ir.Cond(ir.Placeholder, children))
        _ -> Error("Invalid arguments for s.placeholder")
      }
    "dark" ->
      case args {
        [] -> Ok(ir.Cond(ir.Dark, children))
        _ -> Error("Invalid arguments for s.dark")
      }
    "sm" ->
      case args {
        [] -> Ok(ir.Cond(ir.Sm, children))
        _ -> Error("Invalid arguments for s.sm")
      }
    "md" ->
      case args {
        [] -> Ok(ir.Cond(ir.Md, children))
        _ -> Error("Invalid arguments for s.md")
      }
    "lg" ->
      case args {
        [] -> Ok(ir.Cond(ir.Lg, children))
        _ -> Error("Invalid arguments for s.lg")
      }
    "xl" ->
      case args {
        [] -> Ok(ir.Cond(ir.Xl, children))
        _ -> Error("Invalid arguments for s.xl")
      }
    "xl2" ->
      case args {
        [] -> Ok(ir.Cond(ir.Xl2, children))
        _ -> Error("Invalid arguments for s.xl2")
      }
    "media" ->
      case args {
        [a0] -> Ok(ir.Cond(ir.Media(a0), children))
        _ -> Error("Invalid arguments for s.media")
      }
    "container" ->
      case args {
        [a0, a1] -> Ok(ir.Cond(ir.Container(a0, a1), children))
        _ -> Error("Invalid arguments for s.container")
      }
    "data" ->
      case args {
        [a0, a1] -> Ok(ir.Cond(ir.Data(a0, a1), children))
        _ -> Error("Invalid arguments for s.data")
      }
    "aria" ->
      case args {
        [a0, a1] -> Ok(ir.Cond(ir.Aria(a0, a1), children))
        _ -> Error("Invalid arguments for s.aria")
      }
    "aria_expanded" ->
      case args {
        [] -> Ok(ir.Cond(ir.Aria("expanded", "true"), children))
        _ -> Error("Invalid arguments for s.aria_expanded")
      }
    "aria_selected" ->
      case args {
        [] -> Ok(ir.Cond(ir.Aria("selected", "true"), children))
        _ -> Error("Invalid arguments for s.aria_selected")
      }
    "aria_disabled" ->
      case args {
        [] -> Ok(ir.Cond(ir.Aria("disabled", "true"), children))
        _ -> Error("Invalid arguments for s.aria_disabled")
      }
    _ -> Error("Unknown condition s." <> name)
  }
}

pub fn all_conditions() -> List(ConditionSpec) {
  [
    ConditionSpec("hover", "hover", PseudoClass, ":hover", "", 304, 0, None),
    ConditionSpec("focus", "focus", PseudoClass, ":focus", "", 305, 0, None),
    ConditionSpec(
      "focus_visible",
      "focus_visible",
      PseudoClass,
      ":focus-visible",
      "",
      306,
      0,
      None,
    ),
    ConditionSpec(
      "focus_within",
      "focus_within",
      PseudoClass,
      ":focus-within",
      "",
      303,
      0,
      None,
    ),
    ConditionSpec("active", "active", PseudoClass, ":active", "", 307, 0, None),
    ConditionSpec(
      "disabled",
      "disabled",
      PseudoClass,
      ":disabled",
      "",
      308,
      0,
      None,
    ),
    ConditionSpec(
      "checked",
      "checked",
      PseudoClass,
      ":checked",
      "",
      309,
      0,
      None,
    ),
    ConditionSpec("before", "before", PseudoElem, "::before", "", 401, 0, None),
    ConditionSpec("after", "after", PseudoElem, "::after", "", 402, 0, None),
    ConditionSpec(
      "placeholder",
      "placeholder",
      PseudoElem,
      "::placeholder",
      "",
      403,
      0,
      None,
    ),
    ConditionSpec("dark", "dark", DarkCond, "", "", 505, 0, None),
    ConditionSpec(
      "sm",
      "sm",
      BreakpointCond,
      "",
      "(min-width: 40rem)",
      510,
      0,
      None,
    ),
    ConditionSpec(
      "md",
      "md",
      BreakpointCond,
      "",
      "(min-width: 48rem)",
      520,
      0,
      None,
    ),
    ConditionSpec(
      "lg",
      "lg",
      BreakpointCond,
      "",
      "(min-width: 64rem)",
      530,
      0,
      None,
    ),
    ConditionSpec(
      "xl",
      "xl",
      BreakpointCond,
      "",
      "(min-width: 80rem)",
      540,
      0,
      None,
    ),
    ConditionSpec(
      "xl2",
      "xl2",
      BreakpointCond,
      "",
      "(min-width: 96rem)",
      550,
      0,
      None,
    ),
    ConditionSpec("media", "media", AtRuleCond, "", "", 600, 1, None),
    ConditionSpec("container", "container", AtRuleCond, "", "", 620, 2, None),
    ConditionSpec("data", "data", AttrCond, "", "", 350, 2, None),
    ConditionSpec("aria", "aria", AttrCond, "", "", 350, 2, None),
    ConditionSpec(
      "aria_expanded",
      "aria",
      AttrPresetCond,
      "",
      "",
      350,
      0,
      Some(#("expanded", "true")),
    ),
    ConditionSpec(
      "aria_selected",
      "aria",
      AttrPresetCond,
      "",
      "",
      350,
      0,
      Some(#("selected", "true")),
    ),
    ConditionSpec(
      "aria_disabled",
      "aria",
      AttrPresetCond,
      "",
      "",
      350,
      0,
      Some(#("disabled", "true")),
    ),
  ]
}

pub fn breakpoint_query(kind: String) -> Option(String) {
  meta.breakpoint_query(kind)
}

pub fn breakpoint_header(kind: String) -> Option(String) {
  meta.breakpoint_header(kind)
}
