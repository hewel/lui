/// Lightweight generated slot & breakpoint metadata for `fold` and `uncompiled`.
/// GENERATED FROM `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import gleam/option.{type Option, None, Some}
import lusx/internal/ir

pub const catalog_version: Int = 1

pub fn slot_to_id(slot: ir.Slot) -> String {
  case slot {
    ir.Display -> "display"
    ir.BoxSizing -> "box_sizing"
    ir.FlexDir -> "flex_dir"
    ir.FlexWrap -> "flex_wrap"
    ir.Flex -> "flex"
    ir.FlexGrow -> "flex_grow"
    ir.FlexShrink -> "flex_shrink"
    ir.Items -> "items"
    ir.Self -> "self"
    ir.Justify -> "justify"
    ir.GridCols -> "grid_cols"
    ir.GridRows -> "grid_rows"
    ir.ColSpan -> "col_span"
    ir.RowSpan -> "row_span"
    ir.RowGap -> "row_gap"
    ir.ColGap -> "col_gap"
    ir.Pos -> "pos"
    ir.Top -> "top"
    ir.Right -> "right"
    ir.Bottom -> "bottom"
    ir.Left -> "left"
    ir.Z -> "z"
    ir.Pt -> "pt"
    ir.Pr -> "pr"
    ir.Pb -> "pb"
    ir.Pl -> "pl"
    ir.Mt -> "mt"
    ir.Mr -> "mr"
    ir.Mb -> "mb"
    ir.Ml -> "ml"
    ir.W -> "w"
    ir.H -> "h"
    ir.MinW -> "min_w"
    ir.MinH -> "min_h"
    ir.MaxW -> "max_w"
    ir.MaxH -> "max_h"
    ir.Color -> "color"
    ir.FontSize -> "font_size"
    ir.LineHeight -> "line_height"
    ir.FontWeight -> "font_weight"
    ir.TextAlign -> "text_align"
    ir.TextDecor -> "text_decor"
    ir.Tracking -> "tracking"
    ir.TextOverflow -> "text_overflow"
    ir.WhiteSpace -> "white_space"
    ir.Bg -> "bg"
    ir.Btw -> "btw"
    ir.Brw -> "brw"
    ir.Bbw -> "bbw"
    ir.Blw -> "blw"
    ir.BorderStyle -> "border_style"
    ir.BorderColor -> "border_color"
    ir.Rtl -> "rtl"
    ir.Rtr -> "rtr"
    ir.Rbr -> "rbr"
    ir.Rbl -> "rbl"
    ir.Shadow -> "shadow"
    ir.Opacity -> "opacity"
    ir.Overflow -> "overflow"
    ir.OverflowX -> "overflow_x"
    ir.OverflowY -> "overflow_y"
    ir.Cursor -> "cursor"
    ir.UserSelect -> "user_select"
    ir.PointerEvents -> "pointer_events"
    ir.TransProp -> "trans_prop"
    ir.TransEase -> "trans_ease"
    ir.TransDur -> "trans_dur"
    ir.Content -> "content"
    ir.VarSlot(name) -> "var:" <> name
  }
}

pub fn slot_from_id(id: String) -> Result(ir.Slot, Nil) {
  case id {
    "display" -> Ok(ir.Display)
    "box_sizing" -> Ok(ir.BoxSizing)
    "flex_dir" -> Ok(ir.FlexDir)
    "flex_wrap" -> Ok(ir.FlexWrap)
    "flex" -> Ok(ir.Flex)
    "flex_grow" -> Ok(ir.FlexGrow)
    "flex_shrink" -> Ok(ir.FlexShrink)
    "items" -> Ok(ir.Items)
    "self" -> Ok(ir.Self)
    "justify" -> Ok(ir.Justify)
    "grid_cols" -> Ok(ir.GridCols)
    "grid_rows" -> Ok(ir.GridRows)
    "col_span" -> Ok(ir.ColSpan)
    "row_span" -> Ok(ir.RowSpan)
    "row_gap" -> Ok(ir.RowGap)
    "col_gap" -> Ok(ir.ColGap)
    "pos" -> Ok(ir.Pos)
    "top" -> Ok(ir.Top)
    "right" -> Ok(ir.Right)
    "bottom" -> Ok(ir.Bottom)
    "left" -> Ok(ir.Left)
    "z" -> Ok(ir.Z)
    "pt" -> Ok(ir.Pt)
    "pr" -> Ok(ir.Pr)
    "pb" -> Ok(ir.Pb)
    "pl" -> Ok(ir.Pl)
    "mt" -> Ok(ir.Mt)
    "mr" -> Ok(ir.Mr)
    "mb" -> Ok(ir.Mb)
    "ml" -> Ok(ir.Ml)
    "w" -> Ok(ir.W)
    "h" -> Ok(ir.H)
    "min_w" -> Ok(ir.MinW)
    "min_h" -> Ok(ir.MinH)
    "max_w" -> Ok(ir.MaxW)
    "max_h" -> Ok(ir.MaxH)
    "color" -> Ok(ir.Color)
    "font_size" -> Ok(ir.FontSize)
    "line_height" -> Ok(ir.LineHeight)
    "font_weight" -> Ok(ir.FontWeight)
    "text_align" -> Ok(ir.TextAlign)
    "text_decor" -> Ok(ir.TextDecor)
    "tracking" -> Ok(ir.Tracking)
    "text_overflow" -> Ok(ir.TextOverflow)
    "white_space" -> Ok(ir.WhiteSpace)
    "bg" -> Ok(ir.Bg)
    "btw" -> Ok(ir.Btw)
    "brw" -> Ok(ir.Brw)
    "bbw" -> Ok(ir.Bbw)
    "blw" -> Ok(ir.Blw)
    "border_style" -> Ok(ir.BorderStyle)
    "border_color" -> Ok(ir.BorderColor)
    "rtl" -> Ok(ir.Rtl)
    "rtr" -> Ok(ir.Rtr)
    "rbr" -> Ok(ir.Rbr)
    "rbl" -> Ok(ir.Rbl)
    "shadow" -> Ok(ir.Shadow)
    "opacity" -> Ok(ir.Opacity)
    "overflow" -> Ok(ir.Overflow)
    "overflow_x" -> Ok(ir.OverflowX)
    "overflow_y" -> Ok(ir.OverflowY)
    "cursor" -> Ok(ir.Cursor)
    "user_select" -> Ok(ir.UserSelect)
    "pointer_events" -> Ok(ir.PointerEvents)
    "trans_prop" -> Ok(ir.TransProp)
    "trans_ease" -> Ok(ir.TransEase)
    "trans_dur" -> Ok(ir.TransDur)
    "content" -> Ok(ir.Content)
    "var:" <> name -> Ok(ir.VarSlot(name))
    _ -> Error(Nil)
  }
}

pub fn slot_order_index(slot: ir.Slot) -> Int {
  case slot {
    ir.Display -> 1
    ir.BoxSizing -> 2
    ir.FlexDir -> 3
    ir.FlexWrap -> 4
    ir.Flex -> 5
    ir.FlexGrow -> 6
    ir.FlexShrink -> 7
    ir.Items -> 8
    ir.Self -> 9
    ir.Justify -> 10
    ir.GridCols -> 11
    ir.GridRows -> 12
    ir.ColSpan -> 13
    ir.RowSpan -> 14
    ir.RowGap -> 15
    ir.ColGap -> 16
    ir.Pos -> 17
    ir.Top -> 18
    ir.Right -> 19
    ir.Bottom -> 20
    ir.Left -> 21
    ir.Z -> 22
    ir.Pt -> 23
    ir.Pr -> 24
    ir.Pb -> 25
    ir.Pl -> 26
    ir.Mt -> 27
    ir.Mr -> 28
    ir.Mb -> 29
    ir.Ml -> 30
    ir.W -> 31
    ir.H -> 32
    ir.MinW -> 33
    ir.MinH -> 34
    ir.MaxW -> 35
    ir.MaxH -> 36
    ir.Color -> 37
    ir.FontSize -> 38
    ir.LineHeight -> 39
    ir.FontWeight -> 40
    ir.TextAlign -> 41
    ir.TextDecor -> 42
    ir.Tracking -> 43
    ir.TextOverflow -> 44
    ir.WhiteSpace -> 45
    ir.Bg -> 46
    ir.Btw -> 47
    ir.Brw -> 48
    ir.Bbw -> 49
    ir.Blw -> 50
    ir.BorderStyle -> 51
    ir.BorderColor -> 52
    ir.Rtl -> 53
    ir.Rtr -> 54
    ir.Rbr -> 55
    ir.Rbl -> 56
    ir.Shadow -> 57
    ir.Opacity -> 58
    ir.Overflow -> 59
    ir.OverflowX -> 60
    ir.OverflowY -> 61
    ir.Cursor -> 62
    ir.UserSelect -> 63
    ir.PointerEvents -> 64
    ir.TransProp -> 65
    ir.TransEase -> 66
    ir.TransDur -> 67
    ir.Content -> 68
    ir.VarSlot(_) -> 9999
  }
}

pub fn slot_is_shorthand(slot: ir.Slot) -> Bool {
  case slot {
    ir.Flex | ir.Overflow -> True
    _ -> False
  }
}

pub fn breakpoint_query(kind: String) -> Option(String) {
  case kind {
    "sm" -> Some("(min-width: 40rem)")
    "md" -> Some("(min-width: 48rem)")
    "lg" -> Some("(min-width: 64rem)")
    "xl" -> Some("(min-width: 80rem)")
    "xl2" -> Some("(min-width: 96rem)")
    _ -> None
  }
}

pub fn breakpoint_header(kind: String) -> Option(String) {
  case kind {
    "sm" -> Some("@media (min-width: 40rem)")
    "md" -> Some("@media (min-width: 48rem)")
    "lg" -> Some("@media (min-width: 64rem)")
    "xl" -> Some("@media (min-width: 80rem)")
    "xl2" -> Some("@media (min-width: 96rem)")
    _ -> None
  }
}

pub fn pseudo_class_meta(cond: ir.Condition) -> Result(#(String, Int), Nil) {
  case cond {
    ir.Link -> Ok(#(":link", 1))
    ir.Visited -> Ok(#(":visited", 2))
    ir.Hover -> Ok(#(":hover", 4))
    ir.Focus -> Ok(#(":focus", 5))
    ir.FocusVisible -> Ok(#(":focus-visible", 6))
    ir.FocusWithin -> Ok(#(":focus-within", 3))
    ir.Active -> Ok(#(":active", 7))
    ir.Disabled -> Ok(#(":disabled", 8))
    ir.Checked -> Ok(#(":checked", 9))
    _ -> Error(Nil)
  }
}

pub fn pseudo_elem_meta(cond: ir.Condition) -> Result(#(String, Int), Nil) {
  case cond {
    ir.Before -> Ok(#("::before", 1))
    ir.After -> Ok(#("::after", 2))
    ir.Placeholder -> Ok(#("::placeholder", 3))
    _ -> Error(Nil)
  }
}

pub fn breakpoint_meta(
  cond: ir.Condition,
) -> Result(#(String, Int, String), Nil) {
  case cond {
    ir.Sm -> Ok(#("sm", 510, "(min-width: 40rem)"))
    ir.Md -> Ok(#("md", 520, "(min-width: 48rem)"))
    ir.Lg -> Ok(#("lg", 530, "(min-width: 64rem)"))
    ir.Xl -> Ok(#("xl", 540, "(min-width: 80rem)"))
    ir.Xl2 -> Ok(#("xl2", 550, "(min-width: 96rem)"))
    _ -> Error(Nil)
  }
}
