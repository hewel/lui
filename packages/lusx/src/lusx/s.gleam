/// Atomic CSS declarations, conditions, theme variable setters, and `unset_*`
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

pub const block: Decl = Decl(ir.Atom(ir.Display, "display", "block"))

pub const inline_block: Decl =
  Decl(ir.Atom(ir.Display, "display", "inline-block"))

pub const inline: Decl = Decl(ir.Atom(ir.Display, "display", "inline"))

pub const flex: Decl = Decl(ir.Atom(ir.Display, "display", "flex"))

pub const inline_flex: Decl = Decl(ir.Atom(ir.Display, "display", "inline-flex"))

pub const grid: Decl = Decl(ir.Atom(ir.Display, "display", "grid"))

pub const inline_grid: Decl = Decl(ir.Atom(ir.Display, "display", "inline-grid"))

pub const contents: Decl = Decl(ir.Atom(ir.Display, "display", "contents"))

pub const hidden: Decl = Decl(ir.Atom(ir.Display, "display", "none"))

pub const box_border: Decl =
  Decl(ir.Atom(ir.BoxSizing, "box-sizing", "border-box"))

pub const box_content: Decl =
  Decl(ir.Atom(ir.BoxSizing, "box-sizing", "content-box"))

pub const flex_row: Decl = Decl(ir.Atom(ir.FlexDir, "flex-direction", "row"))

pub const flex_row_reverse: Decl =
  Decl(ir.Atom(ir.FlexDir, "flex-direction", "row-reverse"))

pub const flex_col: Decl = Decl(ir.Atom(ir.FlexDir, "flex-direction", "column"))

pub const flex_col_reverse: Decl =
  Decl(ir.Atom(ir.FlexDir, "flex-direction", "column-reverse"))

pub const flex_wrap: Decl = Decl(ir.Atom(ir.FlexWrap, "flex-wrap", "wrap"))

pub const flex_nowrap: Decl = Decl(ir.Atom(ir.FlexWrap, "flex-wrap", "nowrap"))

pub const flex_1: Decl = Decl(ir.Atom(ir.Flex, "flex", "1 1 0%"))

pub const flex_auto: Decl = Decl(ir.Atom(ir.Flex, "flex", "1 1 auto"))

pub const flex_none: Decl = Decl(ir.Atom(ir.Flex, "flex", "none"))

pub const grow: Decl = Decl(ir.Atom(ir.FlexGrow, "flex-grow", "1"))

pub const grow_0: Decl = Decl(ir.Atom(ir.FlexGrow, "flex-grow", "0"))

pub const shrink: Decl = Decl(ir.Atom(ir.FlexShrink, "flex-shrink", "1"))

pub const shrink_0: Decl = Decl(ir.Atom(ir.FlexShrink, "flex-shrink", "0"))

pub const items_start: Decl =
  Decl(ir.Atom(ir.Items, "align-items", "flex-start"))

pub const items_center: Decl = Decl(ir.Atom(ir.Items, "align-items", "center"))

pub const items_end: Decl = Decl(ir.Atom(ir.Items, "align-items", "flex-end"))

pub const items_stretch: Decl = Decl(ir.Atom(ir.Items, "align-items", "stretch"))

pub const items_baseline: Decl =
  Decl(ir.Atom(ir.Items, "align-items", "baseline"))

pub const self_auto: Decl = Decl(ir.Atom(ir.Self, "align-self", "auto"))

pub const self_start: Decl = Decl(ir.Atom(ir.Self, "align-self", "flex-start"))

pub const self_center: Decl = Decl(ir.Atom(ir.Self, "align-self", "center"))

pub const self_end: Decl = Decl(ir.Atom(ir.Self, "align-self", "flex-end"))

pub const self_stretch: Decl = Decl(ir.Atom(ir.Self, "align-self", "stretch"))

pub const justify_start: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "flex-start"))

pub const justify_center: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "center"))

pub const justify_end: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "flex-end"))

pub const justify_between: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "space-between"))

pub const justify_around: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "space-around"))

pub const justify_evenly: Decl =
  Decl(ir.Atom(ir.Justify, "justify-content", "space-evenly"))

pub const relative: Decl = Decl(ir.Atom(ir.Pos, "position", "relative"))

pub const absolute: Decl = Decl(ir.Atom(ir.Pos, "position", "absolute"))

pub const fixed: Decl = Decl(ir.Atom(ir.Pos, "position", "fixed"))

pub const sticky: Decl = Decl(ir.Atom(ir.Pos, "position", "sticky"))

pub const m_auto: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Mt, "margin-top", "auto"),
        ir.Atom(ir.Mr, "margin-right", "auto"),
        ir.Atom(ir.Mb, "margin-bottom", "auto"),
        ir.Atom(ir.Ml, "margin-left", "auto"),
      ],
    ),
  )

pub const mx_auto: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Ml, "margin-left", "auto"),
        ir.Atom(ir.Mr, "margin-right", "auto"),
      ],
    ),
  )

pub const ml_auto: Decl = Decl(ir.Atom(ir.Ml, "margin-left", "auto"))

pub const mr_auto: Decl = Decl(ir.Atom(ir.Mr, "margin-right", "auto"))

pub const w_full: Decl = Decl(ir.Atom(ir.W, "width", "100%"))

pub const w_screen: Decl = Decl(ir.Atom(ir.W, "width", "100vw"))

pub const w_auto: Decl = Decl(ir.Atom(ir.W, "width", "auto"))

pub const w_fit: Decl = Decl(ir.Atom(ir.W, "width", "fit-content"))

pub const w_min: Decl = Decl(ir.Atom(ir.W, "width", "min-content"))

pub const w_max: Decl = Decl(ir.Atom(ir.W, "width", "max-content"))

pub const h_full: Decl = Decl(ir.Atom(ir.H, "height", "100%"))

pub const h_screen: Decl = Decl(ir.Atom(ir.H, "height", "100vh"))

pub const h_dvh: Decl = Decl(ir.Atom(ir.H, "height", "100dvh"))

pub const h_auto: Decl = Decl(ir.Atom(ir.H, "height", "auto"))

pub const h_fit: Decl = Decl(ir.Atom(ir.H, "height", "fit-content"))

pub const max_w_md: Decl = Decl(ir.Atom(ir.MaxW, "max-width", "28rem"))

pub const max_w_lg: Decl = Decl(ir.Atom(ir.MaxW, "max-width", "32rem"))

pub const max_w_xl: Decl = Decl(ir.Atom(ir.MaxW, "max-width", "36rem"))

pub const max_w_full: Decl = Decl(ir.Atom(ir.MaxW, "max-width", "100%"))

pub const text_xs: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "0.75rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(1 / 0.75)"),
      ],
    ),
  )

pub const text_sm: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "0.875rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(1.25 / 0.875)"),
      ],
    ),
  )

pub const text_base: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "1rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(1.5 / 1)"),
      ],
    ),
  )

pub const text_lg: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "1.125rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(1.75 / 1.125)"),
      ],
    ),
  )

pub const text_xl: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "1.25rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(1.75 / 1.25)"),
      ],
    ),
  )

pub const text_2xl: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "1.5rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(2 / 1.5)"),
      ],
    ),
  )

pub const text_3xl: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.FontSize, "font-size", "1.875rem"),
        ir.Atom(ir.LineHeight, "line-height", "calc(2.25 / 1.875)"),
      ],
    ),
  )

pub const leading_none: Decl = Decl(ir.Atom(ir.LineHeight, "line-height", "1"))

pub const leading_tight: Decl =
  Decl(ir.Atom(ir.LineHeight, "line-height", "1.25"))

pub const leading_normal: Decl =
  Decl(ir.Atom(ir.LineHeight, "line-height", "1.5"))

pub const leading_relaxed: Decl =
  Decl(ir.Atom(ir.LineHeight, "line-height", "1.625"))

pub const font_normal: Decl = Decl(ir.Atom(ir.FontWeight, "font-weight", "400"))

pub const font_medium: Decl = Decl(ir.Atom(ir.FontWeight, "font-weight", "500"))

pub const font_semibold: Decl =
  Decl(ir.Atom(ir.FontWeight, "font-weight", "600"))

pub const font_bold: Decl = Decl(ir.Atom(ir.FontWeight, "font-weight", "700"))

pub const text_left: Decl = Decl(ir.Atom(ir.TextAlign, "text-align", "left"))

pub const text_center: Decl = Decl(ir.Atom(ir.TextAlign, "text-align", "center"))

pub const text_right: Decl = Decl(ir.Atom(ir.TextAlign, "text-align", "right"))

pub const text_justify: Decl =
  Decl(ir.Atom(ir.TextAlign, "text-align", "justify"))

pub const underline: Decl =
  Decl(ir.Atom(ir.TextDecor, "text-decoration-line", "underline"))

pub const no_underline: Decl =
  Decl(ir.Atom(ir.TextDecor, "text-decoration-line", "none"))

pub const tracking_tight: Decl =
  Decl(ir.Atom(ir.Tracking, "letter-spacing", "-0.025em"))

pub const tracking_normal: Decl =
  Decl(ir.Atom(ir.Tracking, "letter-spacing", "0em"))

pub const tracking_wide: Decl =
  Decl(ir.Atom(ir.Tracking, "letter-spacing", "0.025em"))

pub const truncate: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Overflow, "overflow", "hidden"),
        ir.Atom(ir.TextOverflow, "text-overflow", "ellipsis"),
        ir.Atom(ir.WhiteSpace, "white-space", "nowrap"),
      ],
    ),
  )

pub const border: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Btw, "border-top-width", "1px"),
        ir.Atom(ir.Brw, "border-right-width", "1px"),
        ir.Atom(ir.Bbw, "border-bottom-width", "1px"),
        ir.Atom(ir.Blw, "border-left-width", "1px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_0: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Btw, "border-top-width", "0"),
        ir.Atom(ir.Brw, "border-right-width", "0"),
        ir.Atom(ir.Bbw, "border-bottom-width", "0"),
        ir.Atom(ir.Blw, "border-left-width", "0"),
      ],
    ),
  )

pub const border_2: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Btw, "border-top-width", "2px"),
        ir.Atom(ir.Brw, "border-right-width", "2px"),
        ir.Atom(ir.Bbw, "border-bottom-width", "2px"),
        ir.Atom(ir.Blw, "border-left-width", "2px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_4: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Btw, "border-top-width", "4px"),
        ir.Atom(ir.Brw, "border-right-width", "4px"),
        ir.Atom(ir.Bbw, "border-bottom-width", "4px"),
        ir.Atom(ir.Blw, "border-left-width", "4px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_t: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Btw, "border-top-width", "1px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_r: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Brw, "border-right-width", "1px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_b: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Bbw, "border-bottom-width", "1px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const border_l: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Blw, "border-left-width", "1px"),
        ir.Atom(ir.BorderStyle, "border-style", "solid"),
      ],
    ),
  )

pub const rounded_none: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0"),
      ],
    ),
  )

pub const rounded_sm: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0.25rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0.25rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.25rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.25rem"),
      ],
    ),
  )

pub const rounded: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0.25rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0.25rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.25rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.25rem"),
      ],
    ),
  )

pub const rounded_md: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0.375rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0.375rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.375rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.375rem"),
      ],
    ),
  )

pub const rounded_lg: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0.5rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0.5rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.5rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.5rem"),
      ],
    ),
  )

pub const rounded_xl: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "0.75rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "0.75rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "0.75rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "0.75rem"),
      ],
    ),
  )

pub const rounded_2xl: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "1rem"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "1rem"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "1rem"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "1rem"),
      ],
    ),
  )

pub const rounded_full: Decl =
  Decl(
    ir.Many(
      [
        ir.Atom(ir.Rtl, "border-top-left-radius", "9999px"),
        ir.Atom(ir.Rtr, "border-top-right-radius", "9999px"),
        ir.Atom(ir.Rbr, "border-bottom-right-radius", "9999px"),
        ir.Atom(ir.Rbl, "border-bottom-left-radius", "9999px"),
      ],
    ),
  )

pub const shadow_none: Decl = Decl(ir.Atom(ir.Shadow, "box-shadow", "none"))

pub const shadow_sm: Decl =
  Decl(
    ir.Atom(
      ir.Shadow,
      "box-shadow",
      "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
    ),
  )

pub const shadow: Decl =
  Decl(
    ir.Atom(
      ir.Shadow,
      "box-shadow",
      "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
    ),
  )

pub const shadow_md: Decl =
  Decl(
    ir.Atom(
      ir.Shadow,
      "box-shadow",
      "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
    ),
  )

pub const shadow_lg: Decl =
  Decl(
    ir.Atom(
      ir.Shadow,
      "box-shadow",
      "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)",
    ),
  )

pub const shadow_xl: Decl =
  Decl(
    ir.Atom(
      ir.Shadow,
      "box-shadow",
      "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)",
    ),
  )

pub const overflow_hidden: Decl =
  Decl(ir.Atom(ir.Overflow, "overflow", "hidden"))

pub const overflow_auto: Decl = Decl(ir.Atom(ir.Overflow, "overflow", "auto"))

pub const overflow_scroll: Decl =
  Decl(ir.Atom(ir.Overflow, "overflow", "scroll"))

pub const overflow_visible: Decl =
  Decl(ir.Atom(ir.Overflow, "overflow", "visible"))

pub const overflow_x_auto: Decl =
  Decl(ir.Atom(ir.OverflowX, "overflow-x", "auto"))

pub const overflow_y_auto: Decl =
  Decl(ir.Atom(ir.OverflowY, "overflow-y", "auto"))

pub const cursor_pointer: Decl = Decl(ir.Atom(ir.Cursor, "cursor", "pointer"))

pub const cursor_default: Decl = Decl(ir.Atom(ir.Cursor, "cursor", "default"))

pub const cursor_not_allowed: Decl =
  Decl(ir.Atom(ir.Cursor, "cursor", "not-allowed"))

pub const select_none: Decl = Decl(ir.Atom(ir.UserSelect, "user-select", "none"))

pub const pointer_events_none: Decl =
  Decl(ir.Atom(ir.PointerEvents, "pointer-events", "none"))

pub const pointer_events_auto: Decl =
  Decl(ir.Atom(ir.PointerEvents, "pointer-events", "auto"))

pub const transition: Decl =
  Decl(
    ir.Many(
      [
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
      ],
    ),
  )

pub const transition_colors: Decl =
  Decl(
    ir.Many(
      [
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
      ],
    ),
  )

pub fn grid_cols(n: Int) -> Decl {
  Decl(ir.Atom(ir.GridCols, "grid-template-columns", fmt.fmt_grid(n)))
}

pub fn grid_rows(n: Int) -> Decl {
  Decl(ir.Atom(ir.GridRows, "grid-template-rows", fmt.fmt_grid(n)))
}

pub fn col_span(n: Int) -> Decl {
  Decl(ir.Atom(ir.ColSpan, "grid-column", fmt.fmt_span(n)))
}

pub fn row_span(n: Int) -> Decl {
  Decl(ir.Atom(ir.RowSpan, "grid-row", fmt.fmt_span(n)))
}

pub fn inset(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Top, "top", v),
      ir.Atom(ir.Right, "right", v),
      ir.Atom(ir.Bottom, "bottom", v),
      ir.Atom(ir.Left, "left", v),
    ]),
  )
}

pub fn inset_x(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(ir.Many([ir.Atom(ir.Left, "left", v), ir.Atom(ir.Right, "right", v)]))
}

pub fn inset_y(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(ir.Many([ir.Atom(ir.Top, "top", v), ir.Atom(ir.Bottom, "bottom", v)]))
}

pub fn top(n: Int) -> Decl {
  Decl(ir.Atom(ir.Top, "top", fmt.fmt_space(n)))
}

pub fn right(n: Int) -> Decl {
  Decl(ir.Atom(ir.Right, "right", fmt.fmt_space(n)))
}

pub fn bottom(n: Int) -> Decl {
  Decl(ir.Atom(ir.Bottom, "bottom", fmt.fmt_space(n)))
}

pub fn left(n: Int) -> Decl {
  Decl(ir.Atom(ir.Left, "left", fmt.fmt_space(n)))
}

pub fn top_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Top, "top", fmt.fmt_px(n)))
}

pub fn right_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Right, "right", fmt.fmt_px(n)))
}

pub fn bottom_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Bottom, "bottom", fmt.fmt_px(n)))
}

pub fn left_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Left, "left", fmt.fmt_px(n)))
}

pub fn z(n: Int) -> Decl {
  Decl(ir.Atom(ir.Z, "z-index", int.to_string(n)))
}

pub fn p(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pr, "padding-right", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
      ir.Atom(ir.Pl, "padding-left", v),
    ]),
  )
}

pub fn px(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pl, "padding-left", v),
      ir.Atom(ir.Pr, "padding-right", v),
    ]),
  )
}

pub fn py(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
    ]),
  )
}

pub fn pt(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pt, "padding-top", fmt.fmt_space(n)))
}

pub fn pr(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pr, "padding-right", fmt.fmt_space(n)))
}

pub fn pb(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pb, "padding-bottom", fmt.fmt_space(n)))
}

pub fn pl(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pl, "padding-left", fmt.fmt_space(n)))
}

pub fn p_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pr, "padding-right", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
      ir.Atom(ir.Pl, "padding-left", v),
    ]),
  )
}

pub fn px_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pl, "padding-left", v),
      ir.Atom(ir.Pr, "padding-right", v),
    ]),
  )
}

pub fn py_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
    ]),
  )
}

pub fn pt_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pt, "padding-top", fmt.fmt_px(n)))
}

pub fn pr_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pr, "padding-right", fmt.fmt_px(n)))
}

pub fn pb_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pb, "padding-bottom", fmt.fmt_px(n)))
}

pub fn pl_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Pl, "padding-left", fmt.fmt_px(n)))
}

pub fn p_rem(n: Float) -> Decl {
  let v = fmt.fmt_rem(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pr, "padding-right", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
      ir.Atom(ir.Pl, "padding-left", v),
    ]),
  )
}

pub fn p_raw(raw: String) -> Decl {
  let v = raw
  Decl(
    ir.Many([
      ir.Atom(ir.Pt, "padding-top", v),
      ir.Atom(ir.Pr, "padding-right", v),
      ir.Atom(ir.Pb, "padding-bottom", v),
      ir.Atom(ir.Pl, "padding-left", v),
    ]),
  )
}

pub fn m(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Mt, "margin-top", v),
      ir.Atom(ir.Mr, "margin-right", v),
      ir.Atom(ir.Mb, "margin-bottom", v),
      ir.Atom(ir.Ml, "margin-left", v),
    ]),
  )
}

pub fn mx(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Ml, "margin-left", v),
      ir.Atom(ir.Mr, "margin-right", v),
    ]),
  )
}

pub fn my(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Mt, "margin-top", v),
      ir.Atom(ir.Mb, "margin-bottom", v),
    ]),
  )
}

pub fn mt(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mt, "margin-top", fmt.fmt_space(n)))
}

pub fn mr(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mr, "margin-right", fmt.fmt_space(n)))
}

pub fn mb(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mb, "margin-bottom", fmt.fmt_space(n)))
}

pub fn ml(n: Int) -> Decl {
  Decl(ir.Atom(ir.Ml, "margin-left", fmt.fmt_space(n)))
}

pub fn m_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Mt, "margin-top", v),
      ir.Atom(ir.Mr, "margin-right", v),
      ir.Atom(ir.Mb, "margin-bottom", v),
      ir.Atom(ir.Ml, "margin-left", v),
    ]),
  )
}

pub fn mt_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mt, "margin-top", fmt.fmt_px(n)))
}

pub fn mr_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mr, "margin-right", fmt.fmt_px(n)))
}

pub fn mb_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Mb, "margin-bottom", fmt.fmt_px(n)))
}

pub fn ml_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Ml, "margin-left", fmt.fmt_px(n)))
}

pub fn gap(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(
    ir.Many([
      ir.Atom(ir.RowGap, "row-gap", v),
      ir.Atom(ir.ColGap, "column-gap", v),
    ]),
  )
}

pub fn gap_x(n: Int) -> Decl {
  Decl(ir.Atom(ir.ColGap, "column-gap", fmt.fmt_space(n)))
}

pub fn gap_y(n: Int) -> Decl {
  Decl(ir.Atom(ir.RowGap, "row-gap", fmt.fmt_space(n)))
}

pub fn gap_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.RowGap, "row-gap", v),
      ir.Atom(ir.ColGap, "column-gap", v),
    ]),
  )
}

pub fn w(n: Int) -> Decl {
  Decl(ir.Atom(ir.W, "width", fmt.fmt_space(n)))
}

pub fn h(n: Int) -> Decl {
  Decl(ir.Atom(ir.H, "height", fmt.fmt_space(n)))
}

pub fn size(n: Int) -> Decl {
  let v = fmt.fmt_space(n)
  Decl(ir.Many([ir.Atom(ir.W, "width", v), ir.Atom(ir.H, "height", v)]))
}

pub fn w_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.W, "width", fmt.fmt_px(n)))
}

pub fn h_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.H, "height", fmt.fmt_px(n)))
}

pub fn w_rem(n: Float) -> Decl {
  Decl(ir.Atom(ir.W, "width", fmt.fmt_rem(n)))
}

pub fn h_rem(n: Float) -> Decl {
  Decl(ir.Atom(ir.H, "height", fmt.fmt_rem(n)))
}

pub fn w_pct(n: Float) -> Decl {
  Decl(ir.Atom(ir.W, "width", fmt.fmt_pct(n)))
}

pub fn h_pct(n: Float) -> Decl {
  Decl(ir.Atom(ir.H, "height", fmt.fmt_pct(n)))
}

pub fn w_frac(num: Int, den: Int) -> Decl {
  Decl(ir.Atom(ir.W, "width", fmt.fmt_frac(num, den)))
}

pub fn h_frac(num: Int, den: Int) -> Decl {
  Decl(ir.Atom(ir.H, "height", fmt.fmt_frac(num, den)))
}

pub fn w_raw(raw: String) -> Decl {
  Decl(ir.Atom(ir.W, "width", raw))
}

pub fn h_raw(raw: String) -> Decl {
  Decl(ir.Atom(ir.H, "height", raw))
}

pub fn w_var(token: LenVar) -> Decl {
  Decl(ir.Atom(ir.W, "width", "var(" <> var.len_var_name(token) <> ")"))
}

pub fn h_var(token: LenVar) -> Decl {
  Decl(ir.Atom(ir.H, "height", "var(" <> var.len_var_name(token) <> ")"))
}

pub fn min_w(n: Int) -> Decl {
  Decl(ir.Atom(ir.MinW, "min-width", fmt.fmt_space(n)))
}

pub fn min_h(n: Int) -> Decl {
  Decl(ir.Atom(ir.MinH, "min-height", fmt.fmt_space(n)))
}

pub fn max_w(n: Int) -> Decl {
  Decl(ir.Atom(ir.MaxW, "max-width", fmt.fmt_space(n)))
}

pub fn max_h(n: Int) -> Decl {
  Decl(ir.Atom(ir.MaxH, "max-height", fmt.fmt_space(n)))
}

pub fn max_w_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.MaxW, "max-width", fmt.fmt_px(n)))
}

pub fn color(val: Color) -> Decl {
  Decl(ir.Atom(ir.Color, "color", c.to_css(val)))
}

pub fn text_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.FontSize, "font-size", fmt.fmt_px(n)))
}

pub fn bg(val: Color) -> Decl {
  Decl(ir.Atom(ir.Bg, "background-color", c.to_css(val)))
}

pub fn border_color(val: Color) -> Decl {
  Decl(ir.Atom(ir.BorderColor, "border-color", c.to_css(val)))
}

pub fn border_w(px: Int) -> Decl {
  let v = fmt.fmt_px(px)
  case px == 0 {
    True ->
      Decl(
        ir.Many([
          ir.Atom(ir.Btw, "border-top-width", v),
          ir.Atom(ir.Brw, "border-right-width", v),
          ir.Atom(ir.Bbw, "border-bottom-width", v),
          ir.Atom(ir.Blw, "border-left-width", v),
        ]),
      )
    False ->
      Decl(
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

pub fn rounded_px(n: Int) -> Decl {
  let v = fmt.fmt_px(n)
  Decl(
    ir.Many([
      ir.Atom(ir.Rtl, "border-top-left-radius", v),
      ir.Atom(ir.Rtr, "border-top-right-radius", v),
      ir.Atom(ir.Rbr, "border-bottom-right-radius", v),
      ir.Atom(ir.Rbl, "border-bottom-left-radius", v),
    ]),
  )
}

pub fn rounded_var(token: LenVar) -> Decl {
  let v = "var(" <> var.len_var_name(token) <> ")"
  Decl(
    ir.Many([
      ir.Atom(ir.Rtl, "border-top-left-radius", v),
      ir.Atom(ir.Rtr, "border-top-right-radius", v),
      ir.Atom(ir.Rbr, "border-bottom-right-radius", v),
      ir.Atom(ir.Rbl, "border-bottom-left-radius", v),
    ]),
  )
}

pub fn rounded_tl_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Rtl, "border-top-left-radius", fmt.fmt_px(n)))
}

pub fn rounded_tr_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Rtr, "border-top-right-radius", fmt.fmt_px(n)))
}

pub fn rounded_br_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Rbr, "border-bottom-right-radius", fmt.fmt_px(n)))
}

pub fn rounded_bl_px(n: Int) -> Decl {
  Decl(ir.Atom(ir.Rbl, "border-bottom-left-radius", fmt.fmt_px(n)))
}

pub fn opacity(n: Int) -> Decl {
  Decl(ir.Atom(ir.Opacity, "opacity", fmt.fmt_opacity(n)))
}

pub fn duration(ms: Int) -> Decl {
  Decl(ir.Atom(ir.TransDur, "transition-duration", int.to_string(ms) <> "ms"))
}

pub fn content(text: String) -> Decl {
  Decl(ir.Atom(ir.Content, "content", fmt.fmt_content(text)))
}

pub const unset_p: Decl = Decl(ir.Unset([ir.Pt, ir.Pr, ir.Pb, ir.Pl]))

pub const unset_px: Decl = Decl(ir.Unset([ir.Pl, ir.Pr]))

pub const unset_py: Decl = Decl(ir.Unset([ir.Pt, ir.Pb]))

pub const unset_pt: Decl = Decl(ir.Unset([ir.Pt]))

pub const unset_pr: Decl = Decl(ir.Unset([ir.Pr]))

pub const unset_pb: Decl = Decl(ir.Unset([ir.Pb]))

pub const unset_pl: Decl = Decl(ir.Unset([ir.Pl]))

pub const unset_m: Decl = Decl(ir.Unset([ir.Mt, ir.Mr, ir.Mb, ir.Ml]))

pub const unset_mx: Decl = Decl(ir.Unset([ir.Ml, ir.Mr]))

pub const unset_my: Decl = Decl(ir.Unset([ir.Mt, ir.Mb]))

pub const unset_mt: Decl = Decl(ir.Unset([ir.Mt]))

pub const unset_mr: Decl = Decl(ir.Unset([ir.Mr]))

pub const unset_mb: Decl = Decl(ir.Unset([ir.Mb]))

pub const unset_ml: Decl = Decl(ir.Unset([ir.Ml]))

pub const unset_w: Decl = Decl(ir.Unset([ir.W]))

pub const unset_h: Decl = Decl(ir.Unset([ir.H]))

pub const unset_bg: Decl = Decl(ir.Unset([ir.Bg]))

pub const unset_color: Decl = Decl(ir.Unset([ir.Color]))

pub const unset_border: Decl =
  Decl(ir.Unset([ir.Btw, ir.Brw, ir.Bbw, ir.Blw, ir.BorderStyle]))

pub const unset_rounded: Decl = Decl(ir.Unset([ir.Rtl, ir.Rtr, ir.Rbr, ir.Rbl]))

pub const unset_shadow: Decl = Decl(ir.Unset([ir.Shadow]))

pub fn set_color(token: ColorVar, val: Color) -> Decl {
  Decl(ir.VarSet(var.color_var_name(token), c.to_css(val)))
}

pub fn set_len_px(token: LenVar, px: Int) -> Decl {
  Decl(ir.VarSet(var.len_var_name(token), fmt.fmt_px(px)))
}

pub fn set_len_rem(token: LenVar, rem: Float) -> Decl {
  Decl(ir.VarSet(var.len_var_name(token), fmt.fmt_rem(rem)))
}

pub fn set_len_raw(token: LenVar, raw: String) -> Decl {
  Decl(ir.VarSet(var.len_var_name(token), raw))
}

pub fn hover(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Hover, list.map(decls, to_ir)))
}

pub fn focus(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Focus, list.map(decls, to_ir)))
}

pub fn focus_visible(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.FocusVisible, list.map(decls, to_ir)))
}

pub fn focus_within(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.FocusWithin, list.map(decls, to_ir)))
}

pub fn active(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Active, list.map(decls, to_ir)))
}

pub fn disabled(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Disabled, list.map(decls, to_ir)))
}

pub fn checked(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Checked, list.map(decls, to_ir)))
}

pub fn before(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Before, list.map(decls, to_ir)))
}

pub fn after(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.After, list.map(decls, to_ir)))
}

pub fn placeholder(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Placeholder, list.map(decls, to_ir)))
}

pub fn dark(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Dark, list.map(decls, to_ir)))
}

pub fn sm(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Sm, list.map(decls, to_ir)))
}

pub fn md(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Md, list.map(decls, to_ir)))
}

pub fn lg(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Lg, list.map(decls, to_ir)))
}

pub fn xl(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Xl, list.map(decls, to_ir)))
}

pub fn xl2(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Xl2, list.map(decls, to_ir)))
}

pub fn media(query: String, decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Media(query), list.map(decls, to_ir)))
}

pub fn container(name: String, query: String, decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Container(name, query), list.map(decls, to_ir)))
}

pub fn data(name: String, value: String, decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Data(name, value), list.map(decls, to_ir)))
}

pub fn aria(name: String, value: String, decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Aria(name, value), list.map(decls, to_ir)))
}

pub fn aria_expanded(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Aria("expanded", "true"), list.map(decls, to_ir)))
}

pub fn aria_selected(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Aria("selected", "true"), list.map(decls, to_ir)))
}

pub fn aria_disabled(decls: List(Decl)) -> Decl {
  Decl(ir.Cond(ir.Aria("disabled", "true"), list.map(decls, to_ir)))
}
