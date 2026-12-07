/// Atomic CSS declarations, conditions, theme variable setters, and `unset_*`
/// tombstones for `lusx`.
import gleam/float
import gleam/int
import lusx/c.{type Color}
import lusx/var.{type ColorVar, type LenVar}

/// An opaque atomic CSS declaration tree.
pub opaque type Decl {
  Atom(slot: String, prop: String, value: String)
  Many(items: List(Decl))
  Unset(slots: List(String))
  Cond(kind: String, arg: String, arg2: String, decls: List(Decl))
  VarSet(name: String, value: String)
}

// ---------------------------------------------------------------------------
// Internal formatting helpers (exact parity with lusx_engine.mjs)
// ---------------------------------------------------------------------------

fn fmt_space(n: Int) -> String {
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

fn fmt_px(n: Int) -> String {
  case n {
    0 -> "0"
    _ -> int.to_string(n) <> "px"
  }
}

fn fmt_rem(n: Float) -> String {
  case n == 0.0 {
    True -> "0"
    False -> float.to_string(n) <> "rem"
  }
}

fn fmt_pct(n: Float) -> String {
  float.to_string(n) <> "%"
}

fn fmt_frac(num: Int, den: Int) -> String {
  case den <= 0 {
    True -> "0%"
    False -> {
      let pct = int.to_float(num) *. 100.0 /. int.to_float(den)
      float.to_string(pct) <> "%"
    }
  }
}

fn fmt_opacity(n: Int) -> String {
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

// ---------------------------------------------------------------------------
// Display & Layout
// ---------------------------------------------------------------------------

pub const block: Decl = Atom("display", "display", "block")

pub const inline_block: Decl = Atom("display", "display", "inline-block")

pub const inline: Decl = Atom("display", "display", "inline")

pub const flex: Decl = Atom("display", "display", "flex")

pub const inline_flex: Decl = Atom("display", "display", "inline-flex")

pub const grid: Decl = Atom("display", "display", "grid")

pub const inline_grid: Decl = Atom("display", "display", "inline-grid")

pub const contents: Decl = Atom("display", "display", "contents")

pub const hidden: Decl = Atom("display", "display", "none")

pub const box_border: Decl = Atom("box_sizing", "box-sizing", "border-box")

pub const box_content: Decl = Atom("box_sizing", "box-sizing", "content-box")

// ---------------------------------------------------------------------------
// Flexbox & Grid Alignment
// ---------------------------------------------------------------------------

pub const flex_row: Decl = Atom("flex_dir", "flex-direction", "row")

pub const flex_row_reverse: Decl =
  Atom("flex_dir", "flex-direction", "row-reverse")

pub const flex_col: Decl = Atom("flex_dir", "flex-direction", "column")

pub const flex_col_reverse: Decl =
  Atom("flex_dir", "flex-direction", "column-reverse")

pub const flex_wrap: Decl = Atom("flex_wrap", "flex-wrap", "wrap")

pub const flex_nowrap: Decl = Atom("flex_wrap", "flex-wrap", "nowrap")

pub const flex_1: Decl = Atom("flex", "flex", "1 1 0%")

pub const flex_auto: Decl = Atom("flex", "flex", "1 1 auto")

pub const flex_none: Decl = Atom("flex", "flex", "none")

pub const grow: Decl = Atom("flex_grow", "flex-grow", "1")

pub const grow_0: Decl = Atom("flex_grow", "flex-grow", "0")

pub const shrink: Decl = Atom("flex_shrink", "flex-shrink", "1")

pub const shrink_0: Decl = Atom("flex_shrink", "flex-shrink", "0")

pub const items_start: Decl = Atom("items", "align-items", "flex-start")

pub const items_center: Decl = Atom("items", "align-items", "center")

pub const items_end: Decl = Atom("items", "align-items", "flex-end")

pub const items_stretch: Decl = Atom("items", "align-items", "stretch")

pub const items_baseline: Decl = Atom("items", "align-items", "baseline")

pub const self_auto: Decl = Atom("self", "align-self", "auto")

pub const self_start: Decl = Atom("self", "align-self", "flex-start")

pub const self_center: Decl = Atom("self", "align-self", "center")

pub const self_end: Decl = Atom("self", "align-self", "flex-end")

pub const self_stretch: Decl = Atom("self", "align-self", "stretch")

pub const justify_start: Decl = Atom("justify", "justify-content", "flex-start")

pub const justify_center: Decl = Atom("justify", "justify-content", "center")

pub const justify_end: Decl = Atom("justify", "justify-content", "flex-end")

pub const justify_between: Decl =
  Atom("justify", "justify-content", "space-between")

pub const justify_around: Decl =
  Atom("justify", "justify-content", "space-around")

pub const justify_evenly: Decl =
  Atom("justify", "justify-content", "space-evenly")

pub fn grid_cols(n: Int) -> Decl {
  Atom(
    "grid_cols",
    "grid-template-columns",
    "repeat(" <> int.to_string(n) <> ", minmax(0, 1fr))",
  )
}

pub fn grid_rows(n: Int) -> Decl {
  Atom(
    "grid_rows",
    "grid-template-rows",
    "repeat(" <> int.to_string(n) <> ", minmax(0, 1fr))",
  )
}

pub fn col_span(n: Int) -> Decl {
  Atom(
    "col_span",
    "grid-column",
    "span " <> int.to_string(n) <> " / span " <> int.to_string(n),
  )
}

pub fn row_span(n: Int) -> Decl {
  Atom(
    "row_span",
    "grid-row",
    "span " <> int.to_string(n) <> " / span " <> int.to_string(n),
  )
}

// ---------------------------------------------------------------------------
// Positioning & Z-Index
// ---------------------------------------------------------------------------

pub const relative: Decl = Atom("pos", "position", "relative")

pub const absolute: Decl = Atom("pos", "position", "absolute")

pub const fixed: Decl = Atom("pos", "position", "fixed")

pub const sticky: Decl = Atom("pos", "position", "sticky")

pub fn inset(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([
    Atom("top", "top", v),
    Atom("right", "right", v),
    Atom("bottom", "bottom", v),
    Atom("left", "left", v),
  ])
}

pub fn inset_x(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("left", "left", v), Atom("right", "right", v)])
}

pub fn inset_y(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("top", "top", v), Atom("bottom", "bottom", v)])
}

pub fn top(n: Int) -> Decl {
  Atom("top", "top", fmt_space(n))
}

pub fn right(n: Int) -> Decl {
  Atom("right", "right", fmt_space(n))
}

pub fn bottom(n: Int) -> Decl {
  Atom("bottom", "bottom", fmt_space(n))
}

pub fn left(n: Int) -> Decl {
  Atom("left", "left", fmt_space(n))
}

pub fn top_px(n: Int) -> Decl {
  Atom("top", "top", fmt_px(n))
}

pub fn right_px(n: Int) -> Decl {
  Atom("right", "right", fmt_px(n))
}

pub fn bottom_px(n: Int) -> Decl {
  Atom("bottom", "bottom", fmt_px(n))
}

pub fn left_px(n: Int) -> Decl {
  Atom("left", "left", fmt_px(n))
}

pub fn z(n: Int) -> Decl {
  Atom("z", "z-index", int.to_string(n))
}

// ---------------------------------------------------------------------------
// Spacing: Padding, Margin, Gap (shorthands expand to longhand slots)
// ---------------------------------------------------------------------------

pub fn p(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([
    Atom("pt", "padding-top", v),
    Atom("pr", "padding-right", v),
    Atom("pb", "padding-bottom", v),
    Atom("pl", "padding-left", v),
  ])
}

pub fn px(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("pl", "padding-left", v), Atom("pr", "padding-right", v)])
}

pub fn py(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("pt", "padding-top", v), Atom("pb", "padding-bottom", v)])
}

pub fn pt(n: Int) -> Decl {
  Atom("pt", "padding-top", fmt_space(n))
}

pub fn pr(n: Int) -> Decl {
  Atom("pr", "padding-right", fmt_space(n))
}

pub fn pb(n: Int) -> Decl {
  Atom("pb", "padding-bottom", fmt_space(n))
}

pub fn pl(n: Int) -> Decl {
  Atom("pl", "padding-left", fmt_space(n))
}

pub fn p_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([
    Atom("pt", "padding-top", v),
    Atom("pr", "padding-right", v),
    Atom("pb", "padding-bottom", v),
    Atom("pl", "padding-left", v),
  ])
}

pub fn px_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([Atom("pl", "padding-left", v), Atom("pr", "padding-right", v)])
}

pub fn py_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([Atom("pt", "padding-top", v), Atom("pb", "padding-bottom", v)])
}

pub fn pt_px(n: Int) -> Decl {
  Atom("pt", "padding-top", fmt_px(n))
}

pub fn pr_px(n: Int) -> Decl {
  Atom("pr", "padding-right", fmt_px(n))
}

pub fn pb_px(n: Int) -> Decl {
  Atom("pb", "padding-bottom", fmt_px(n))
}

pub fn pl_px(n: Int) -> Decl {
  Atom("pl", "padding-left", fmt_px(n))
}

pub fn p_rem(n: Float) -> Decl {
  let v = fmt_rem(n)
  Many([
    Atom("pt", "padding-top", v),
    Atom("pr", "padding-right", v),
    Atom("pb", "padding-bottom", v),
    Atom("pl", "padding-left", v),
  ])
}

pub fn p_raw(raw: String) -> Decl {
  Many([
    Atom("pt", "padding-top", raw),
    Atom("pr", "padding-right", raw),
    Atom("pb", "padding-bottom", raw),
    Atom("pl", "padding-left", raw),
  ])
}

pub fn m(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([
    Atom("mt", "margin-top", v),
    Atom("mr", "margin-right", v),
    Atom("mb", "margin-bottom", v),
    Atom("ml", "margin-left", v),
  ])
}

pub fn mx(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("ml", "margin-left", v), Atom("mr", "margin-right", v)])
}

pub fn my(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("mt", "margin-top", v), Atom("mb", "margin-bottom", v)])
}

pub fn mt(n: Int) -> Decl {
  Atom("mt", "margin-top", fmt_space(n))
}

pub fn mr(n: Int) -> Decl {
  Atom("mr", "margin-right", fmt_space(n))
}

pub fn mb(n: Int) -> Decl {
  Atom("mb", "margin-bottom", fmt_space(n))
}

pub fn ml(n: Int) -> Decl {
  Atom("ml", "margin-left", fmt_space(n))
}

pub fn m_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([
    Atom("mt", "margin-top", v),
    Atom("mr", "margin-right", v),
    Atom("mb", "margin-bottom", v),
    Atom("ml", "margin-left", v),
  ])
}

pub fn mt_px(n: Int) -> Decl {
  Atom("mt", "margin-top", fmt_px(n))
}

pub fn mr_px(n: Int) -> Decl {
  Atom("mr", "margin-right", fmt_px(n))
}

pub fn mb_px(n: Int) -> Decl {
  Atom("mb", "margin-bottom", fmt_px(n))
}

pub fn ml_px(n: Int) -> Decl {
  Atom("ml", "margin-left", fmt_px(n))
}

pub const m_auto: Decl =
  Many(
    [
      Atom("mt", "margin-top", "auto"),
      Atom("mr", "margin-right", "auto"),
      Atom("mb", "margin-bottom", "auto"),
      Atom("ml", "margin-left", "auto"),
    ],
  )

pub const mx_auto: Decl =
  Many(
    [
      Atom("ml", "margin-left", "auto"),
      Atom("mr", "margin-right", "auto"),
    ],
  )

pub const ml_auto: Decl = Atom("ml", "margin-left", "auto")

pub const mr_auto: Decl = Atom("mr", "margin-right", "auto")

pub fn gap(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("row_gap", "row-gap", v), Atom("col_gap", "column-gap", v)])
}

pub fn gap_x(n: Int) -> Decl {
  Atom("col_gap", "column-gap", fmt_space(n))
}

pub fn gap_y(n: Int) -> Decl {
  Atom("row_gap", "row-gap", fmt_space(n))
}

pub fn gap_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([Atom("row_gap", "row-gap", v), Atom("col_gap", "column-gap", v)])
}

// ---------------------------------------------------------------------------
// Sizing
// ---------------------------------------------------------------------------

pub fn w(n: Int) -> Decl {
  Atom("w", "width", fmt_space(n))
}

pub fn h(n: Int) -> Decl {
  Atom("h", "height", fmt_space(n))
}

pub fn size(n: Int) -> Decl {
  let v = fmt_space(n)
  Many([Atom("w", "width", v), Atom("h", "height", v)])
}

pub fn w_px(n: Int) -> Decl {
  Atom("w", "width", fmt_px(n))
}

pub fn h_px(n: Int) -> Decl {
  Atom("h", "height", fmt_px(n))
}

pub fn w_rem(n: Float) -> Decl {
  Atom("w", "width", fmt_rem(n))
}

pub fn h_rem(n: Float) -> Decl {
  Atom("h", "height", fmt_rem(n))
}

pub fn w_pct(n: Float) -> Decl {
  Atom("w", "width", fmt_pct(n))
}

pub fn h_pct(n: Float) -> Decl {
  Atom("h", "height", fmt_pct(n))
}

pub fn w_frac(num: Int, den: Int) -> Decl {
  Atom("w", "width", fmt_frac(num, den))
}

pub fn h_frac(num: Int, den: Int) -> Decl {
  Atom("h", "height", fmt_frac(num, den))
}

pub fn w_raw(raw: String) -> Decl {
  Atom("w", "width", raw)
}

pub fn h_raw(raw: String) -> Decl {
  Atom("h", "height", raw)
}

pub fn w_var(token: LenVar) -> Decl {
  Atom("w", "width", "var(" <> var.len_var_name(token) <> ")")
}

pub fn h_var(token: LenVar) -> Decl {
  Atom("h", "height", "var(" <> var.len_var_name(token) <> ")")
}

pub const w_full: Decl = Atom("w", "width", "100%")

pub const w_screen: Decl = Atom("w", "width", "100vw")

pub const w_auto: Decl = Atom("w", "width", "auto")

pub const w_fit: Decl = Atom("w", "width", "fit-content")

pub const w_min: Decl = Atom("w", "width", "min-content")

pub const w_max: Decl = Atom("w", "width", "max-content")

pub const h_full: Decl = Atom("h", "height", "100%")

pub const h_screen: Decl = Atom("h", "height", "100vh")

pub const h_dvh: Decl = Atom("h", "height", "100dvh")

pub const h_auto: Decl = Atom("h", "height", "auto")

pub const h_fit: Decl = Atom("h", "height", "fit-content")

pub fn min_w(n: Int) -> Decl {
  Atom("min_w", "min-width", fmt_space(n))
}

pub fn min_h(n: Int) -> Decl {
  Atom("min_h", "min-height", fmt_space(n))
}

pub fn max_w(n: Int) -> Decl {
  Atom("max_w", "max-width", fmt_space(n))
}

pub fn max_h(n: Int) -> Decl {
  Atom("max_h", "max-height", fmt_space(n))
}

pub fn max_w_px(n: Int) -> Decl {
  Atom("max_w", "max-width", fmt_px(n))
}

pub const max_w_md: Decl = Atom("max_w", "max-width", "28rem")

pub const max_w_lg: Decl = Atom("max_w", "max-width", "32rem")

pub const max_w_xl: Decl = Atom("max_w", "max-width", "36rem")

pub const max_w_full: Decl = Atom("max_w", "max-width", "100%")

// ---------------------------------------------------------------------------
// Typography
// ---------------------------------------------------------------------------

pub fn color(val: Color) -> Decl {
  Atom("color", "color", c.to_css(val))
}

pub const text_xs: Decl =
  Many(
    [
      Atom("font_size", "font-size", "0.75rem"),
      Atom("line_height", "line-height", "1rem"),
    ],
  )

pub const text_sm: Decl =
  Many(
    [
      Atom("font_size", "font-size", "0.875rem"),
      Atom("line_height", "line-height", "1.25rem"),
    ],
  )

pub const text_base: Decl =
  Many(
    [
      Atom("font_size", "font-size", "1rem"),
      Atom("line_height", "line-height", "1.5rem"),
    ],
  )

pub const text_lg: Decl =
  Many(
    [
      Atom("font_size", "font-size", "1.125rem"),
      Atom("line_height", "line-height", "1.75rem"),
    ],
  )

pub const text_xl: Decl =
  Many(
    [
      Atom("font_size", "font-size", "1.25rem"),
      Atom("line_height", "line-height", "1.75rem"),
    ],
  )

pub const text_2xl: Decl =
  Many(
    [
      Atom("font_size", "font-size", "1.5rem"),
      Atom("line_height", "line-height", "2rem"),
    ],
  )

pub const text_3xl: Decl =
  Many(
    [
      Atom("font_size", "font-size", "1.875rem"),
      Atom("line_height", "line-height", "2.25rem"),
    ],
  )

pub fn text_px(n: Int) -> Decl {
  Atom("font_size", "font-size", fmt_px(n))
}

pub const leading_none: Decl = Atom("line_height", "line-height", "1")

pub const leading_tight: Decl = Atom("line_height", "line-height", "1.25")

pub const leading_normal: Decl = Atom("line_height", "line-height", "1.5")

pub const leading_relaxed: Decl = Atom("line_height", "line-height", "1.625")

pub const font_normal: Decl = Atom("font_weight", "font-weight", "400")

pub const font_medium: Decl = Atom("font_weight", "font-weight", "500")

pub const font_semibold: Decl = Atom("font_weight", "font-weight", "600")

pub const font_bold: Decl = Atom("font_weight", "font-weight", "700")

pub const text_left: Decl = Atom("text_align", "text-align", "left")

pub const text_center: Decl = Atom("text_align", "text-align", "center")

pub const text_right: Decl = Atom("text_align", "text-align", "right")

pub const text_justify: Decl = Atom("text_align", "text-align", "justify")

pub const underline: Decl =
  Atom("text_decor", "text-decoration-line", "underline")

pub const no_underline: Decl = Atom("text_decor", "text-decoration-line", "none")

pub const tracking_tight: Decl = Atom("tracking", "letter-spacing", "-0.025em")

pub const tracking_normal: Decl = Atom("tracking", "letter-spacing", "0em")

pub const tracking_wide: Decl = Atom("tracking", "letter-spacing", "0.025em")

pub const truncate: Decl =
  Many(
    [
      Atom("overflow", "overflow", "hidden"),
      Atom("text_overflow", "text-overflow", "ellipsis"),
      Atom("white_space", "white-space", "nowrap"),
    ],
  )

// ---------------------------------------------------------------------------
// Backgrounds & Borders & Radius
// ---------------------------------------------------------------------------

pub fn bg(val: Color) -> Decl {
  Atom("bg", "background-color", c.to_css(val))
}

pub fn border_color(val: Color) -> Decl {
  Atom("border_color", "border-color", c.to_css(val))
}

pub const border: Decl =
  Many(
    [
      Atom("btw", "border-top-width", "1px"),
      Atom("brw", "border-right-width", "1px"),
      Atom("bbw", "border-bottom-width", "1px"),
      Atom("blw", "border-left-width", "1px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_0: Decl =
  Many(
    [
      Atom("btw", "border-top-width", "0"),
      Atom("brw", "border-right-width", "0"),
      Atom("bbw", "border-bottom-width", "0"),
      Atom("blw", "border-left-width", "0"),
    ],
  )

pub const border_2: Decl =
  Many(
    [
      Atom("btw", "border-top-width", "2px"),
      Atom("brw", "border-right-width", "2px"),
      Atom("bbw", "border-bottom-width", "2px"),
      Atom("blw", "border-left-width", "2px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_4: Decl =
  Many(
    [
      Atom("btw", "border-top-width", "4px"),
      Atom("brw", "border-right-width", "4px"),
      Atom("bbw", "border-bottom-width", "4px"),
      Atom("blw", "border-left-width", "4px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_t: Decl =
  Many(
    [
      Atom("btw", "border-top-width", "1px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_r: Decl =
  Many(
    [
      Atom("brw", "border-right-width", "1px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_b: Decl =
  Many(
    [
      Atom("bbw", "border-bottom-width", "1px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub const border_l: Decl =
  Many(
    [
      Atom("blw", "border-left-width", "1px"),
      Atom("border_style", "border-style", "solid"),
    ],
  )

pub fn border_w(px: Int) -> Decl {
  let v = fmt_px(px)
  case px == 0 {
    True ->
      Many([
        Atom("btw", "border-top-width", v),
        Atom("brw", "border-right-width", v),
        Atom("bbw", "border-bottom-width", v),
        Atom("blw", "border-left-width", v),
      ])
    False ->
      Many([
        Atom("btw", "border-top-width", v),
        Atom("brw", "border-right-width", v),
        Atom("bbw", "border-bottom-width", v),
        Atom("blw", "border-left-width", v),
        Atom("border_style", "border-style", "solid"),
      ])
  }
}

pub const rounded_none: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0"),
      Atom("rtr", "border-top-right-radius", "0"),
      Atom("rbr", "border-bottom-right-radius", "0"),
      Atom("rbl", "border-bottom-left-radius", "0"),
    ],
  )

pub const rounded_sm: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0.125rem"),
      Atom("rtr", "border-top-right-radius", "0.125rem"),
      Atom("rbr", "border-bottom-right-radius", "0.125rem"),
      Atom("rbl", "border-bottom-left-radius", "0.125rem"),
    ],
  )

pub const rounded: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0.25rem"),
      Atom("rtr", "border-top-right-radius", "0.25rem"),
      Atom("rbr", "border-bottom-right-radius", "0.25rem"),
      Atom("rbl", "border-bottom-left-radius", "0.25rem"),
    ],
  )

pub const rounded_md: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0.375rem"),
      Atom("rtr", "border-top-right-radius", "0.375rem"),
      Atom("rbr", "border-bottom-right-radius", "0.375rem"),
      Atom("rbl", "border-bottom-left-radius", "0.375rem"),
    ],
  )

pub const rounded_lg: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0.5rem"),
      Atom("rtr", "border-top-right-radius", "0.5rem"),
      Atom("rbr", "border-bottom-right-radius", "0.5rem"),
      Atom("rbl", "border-bottom-left-radius", "0.5rem"),
    ],
  )

pub const rounded_xl: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "0.75rem"),
      Atom("rtr", "border-top-right-radius", "0.75rem"),
      Atom("rbr", "border-bottom-right-radius", "0.75rem"),
      Atom("rbl", "border-bottom-left-radius", "0.75rem"),
    ],
  )

pub const rounded_2xl: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "1rem"),
      Atom("rtr", "border-top-right-radius", "1rem"),
      Atom("rbr", "border-bottom-right-radius", "1rem"),
      Atom("rbl", "border-bottom-left-radius", "1rem"),
    ],
  )

pub const rounded_full: Decl =
  Many(
    [
      Atom("rtl", "border-top-left-radius", "9999px"),
      Atom("rtr", "border-top-right-radius", "9999px"),
      Atom("rbr", "border-bottom-right-radius", "9999px"),
      Atom("rbl", "border-bottom-left-radius", "9999px"),
    ],
  )

pub fn rounded_px(n: Int) -> Decl {
  let v = fmt_px(n)
  Many([
    Atom("rtl", "border-top-left-radius", v),
    Atom("rtr", "border-top-right-radius", v),
    Atom("rbr", "border-bottom-right-radius", v),
    Atom("rbl", "border-bottom-left-radius", v),
  ])
}

pub fn rounded_var(token: LenVar) -> Decl {
  let v = "var(" <> var.len_var_name(token) <> ")"
  Many([
    Atom("rtl", "border-top-left-radius", v),
    Atom("rtr", "border-top-right-radius", v),
    Atom("rbr", "border-bottom-right-radius", v),
    Atom("rbl", "border-bottom-left-radius", v),
  ])
}

pub fn rounded_tl_px(n: Int) -> Decl {
  Atom("rtl", "border-top-left-radius", fmt_px(n))
}

pub fn rounded_tr_px(n: Int) -> Decl {
  Atom("rtr", "border-top-right-radius", fmt_px(n))
}

pub fn rounded_br_px(n: Int) -> Decl {
  Atom("rbr", "border-bottom-right-radius", fmt_px(n))
}

pub fn rounded_bl_px(n: Int) -> Decl {
  Atom("rbl", "border-bottom-left-radius", fmt_px(n))
}

// ---------------------------------------------------------------------------
// Effects, Overflow, Interactivity & Transitions
// ---------------------------------------------------------------------------

pub const shadow_none: Decl = Atom("shadow", "box-shadow", "none")

pub const shadow_sm: Decl =
  Atom("shadow", "box-shadow", "0 1px 2px 0 rgb(0 0 0 / 0.05)")

pub const shadow: Decl =
  Atom(
    "shadow",
    "box-shadow",
    "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
  )

pub const shadow_md: Decl =
  Atom(
    "shadow",
    "box-shadow",
    "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
  )

pub const shadow_lg: Decl =
  Atom(
    "shadow",
    "box-shadow",
    "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)",
  )

pub const shadow_xl: Decl =
  Atom(
    "shadow",
    "box-shadow",
    "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)",
  )

pub fn opacity(n: Int) -> Decl {
  Atom("opacity", "opacity", fmt_opacity(n))
}

pub const overflow_hidden: Decl = Atom("overflow", "overflow", "hidden")

pub const overflow_auto: Decl = Atom("overflow", "overflow", "auto")

pub const overflow_scroll: Decl = Atom("overflow", "overflow", "scroll")

pub const overflow_visible: Decl = Atom("overflow", "overflow", "visible")

pub const overflow_x_auto: Decl = Atom("overflow_x", "overflow-x", "auto")

pub const overflow_y_auto: Decl = Atom("overflow_y", "overflow-y", "auto")

pub const cursor_pointer: Decl = Atom("cursor", "cursor", "pointer")

pub const cursor_default: Decl = Atom("cursor", "cursor", "default")

pub const cursor_not_allowed: Decl = Atom("cursor", "cursor", "not-allowed")

pub const select_none: Decl = Atom("user_select", "user-select", "none")

pub const pointer_events_none: Decl =
  Atom("pointer_events", "pointer-events", "none")

pub const pointer_events_auto: Decl =
  Atom("pointer_events", "pointer-events", "auto")

pub const transition: Decl =
  Many(
    [
      Atom(
        "trans_prop",
        "transition-property",
        "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter",
      ),
      Atom(
        "trans_ease",
        "transition-timing-function",
        "cubic-bezier(0.4, 0, 0.2, 1)",
      ),
      Atom("trans_dur", "transition-duration", "150ms"),
    ],
  )

pub const transition_colors: Decl =
  Many(
    [
      Atom(
        "trans_prop",
        "transition-property",
        "color, background-color, border-color, text-decoration-color, fill, stroke",
      ),
      Atom(
        "trans_ease",
        "transition-timing-function",
        "cubic-bezier(0.4, 0, 0.2, 1)",
      ),
      Atom("trans_dur", "transition-duration", "150ms"),
    ],
  )

pub fn duration(ms: Int) -> Decl {
  Atom("trans_dur", "transition-duration", int.to_string(ms) <> "ms")
}

pub fn content(text: String) -> Decl {
  Atom("content", "content", "\"" <> text <> "\"")
}

// ---------------------------------------------------------------------------
// Unset Tombstones (StyleX `null` semantics)
// ---------------------------------------------------------------------------

pub const unset_p: Decl = Unset(["pt", "pr", "pb", "pl"])

pub const unset_px: Decl = Unset(["pl", "pr"])

pub const unset_py: Decl = Unset(["pt", "pb"])

pub const unset_pt: Decl = Unset(["pt"])

pub const unset_pr: Decl = Unset(["pr"])

pub const unset_pb: Decl = Unset(["pb"])

pub const unset_pl: Decl = Unset(["pl"])

pub const unset_m: Decl = Unset(["mt", "mr", "mb", "ml"])

pub const unset_mx: Decl = Unset(["ml", "mr"])

pub const unset_my: Decl = Unset(["mt", "mb"])

pub const unset_mt: Decl = Unset(["mt"])

pub const unset_mr: Decl = Unset(["mr"])

pub const unset_mb: Decl = Unset(["mb"])

pub const unset_ml: Decl = Unset(["ml"])

pub const unset_w: Decl = Unset(["w"])

pub const unset_h: Decl = Unset(["h"])

pub const unset_bg: Decl = Unset(["bg"])

pub const unset_color: Decl = Unset(["color"])

pub const unset_border: Decl =
  Unset(["btw", "brw", "bbw", "blw", "border_style"])

pub const unset_rounded: Decl = Unset(["rtl", "rtr", "rbr", "rbl"])

pub const unset_shadow: Decl = Unset(["shadow"])

// ---------------------------------------------------------------------------
// Theme Variable Setters
// ---------------------------------------------------------------------------

pub fn set_color(token: ColorVar, val: Color) -> Decl {
  VarSet(var.color_var_name(token), c.to_css(val))
}

pub fn set_len_px(token: LenVar, px: Int) -> Decl {
  VarSet(var.len_var_name(token), fmt_px(px))
}

pub fn set_len_rem(token: LenVar, rem: Float) -> Decl {
  VarSet(var.len_var_name(token), fmt_rem(rem))
}

pub fn set_len_raw(token: LenVar, raw: String) -> Decl {
  VarSet(var.len_var_name(token), raw)
}

// ---------------------------------------------------------------------------
// Single-Element Condition Modifiers (Nestable)
// ---------------------------------------------------------------------------

pub fn hover(decls: List(Decl)) -> Decl {
  Cond("hover", "", "", decls)
}

pub fn focus(decls: List(Decl)) -> Decl {
  Cond("focus", "", "", decls)
}

pub fn focus_visible(decls: List(Decl)) -> Decl {
  Cond("focus_visible", "", "", decls)
}

pub fn focus_within(decls: List(Decl)) -> Decl {
  Cond("focus_within", "", "", decls)
}

pub fn active(decls: List(Decl)) -> Decl {
  Cond("active", "", "", decls)
}

pub fn disabled(decls: List(Decl)) -> Decl {
  Cond("disabled", "", "", decls)
}

pub fn checked(decls: List(Decl)) -> Decl {
  Cond("checked", "", "", decls)
}

pub fn before(decls: List(Decl)) -> Decl {
  Cond("before", "", "", decls)
}

pub fn after(decls: List(Decl)) -> Decl {
  Cond("after", "", "", decls)
}

pub fn placeholder(decls: List(Decl)) -> Decl {
  Cond("placeholder", "", "", decls)
}

pub fn dark(decls: List(Decl)) -> Decl {
  Cond("dark", "", "", decls)
}

pub fn sm(decls: List(Decl)) -> Decl {
  Cond("sm", "", "", decls)
}

pub fn md(decls: List(Decl)) -> Decl {
  Cond("md", "", "", decls)
}

pub fn lg(decls: List(Decl)) -> Decl {
  Cond("lg", "", "", decls)
}

pub fn xl(decls: List(Decl)) -> Decl {
  Cond("xl", "", "", decls)
}

pub fn xl2(decls: List(Decl)) -> Decl {
  Cond("xl2", "", "", decls)
}

pub fn media(query: String, decls: List(Decl)) -> Decl {
  Cond("media", query, "", decls)
}

pub fn container(name: String, query: String, decls: List(Decl)) -> Decl {
  Cond("container", name, query, decls)
}

pub fn data(name: String, value: String, decls: List(Decl)) -> Decl {
  Cond("data", name, value, decls)
}

pub fn aria(name: String, value: String, decls: List(Decl)) -> Decl {
  Cond("aria", name, value, decls)
}

pub fn aria_expanded(decls: List(Decl)) -> Decl {
  Cond("aria", "expanded", "true", decls)
}

pub fn aria_selected(decls: List(Decl)) -> Decl {
  Cond("aria", "selected", "true", decls)
}

pub fn aria_disabled(decls: List(Decl)) -> Decl {
  Cond("aria", "disabled", "true", decls)
}
