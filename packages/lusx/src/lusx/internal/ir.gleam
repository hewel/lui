/// Internal typed intermediate representation for `lusx` declarations,
/// conditions, slots, dark-mode config, and compiled CSS rule metadata.
pub type Slot {
  Display
  BoxSizing
  FlexDir
  FlexWrap
  Flex
  FlexGrow
  FlexShrink
  Items
  Self
  Justify
  GridCols
  GridRows
  ColSpan
  RowSpan
  RowGap
  ColGap
  Pos
  Top
  Right
  Bottom
  Left
  Z
  Pt
  Pr
  Pb
  Pl
  Mt
  Mr
  Mb
  Ml
  W
  H
  MinW
  MinH
  MaxW
  MaxH
  Color
  FontSize
  LineHeight
  FontWeight
  TextAlign
  TextDecor
  Tracking
  TextOverflow
  WhiteSpace
  Bg
  Btw
  Brw
  Bbw
  Blw
  BorderStyle
  BorderColor
  Rtl
  Rtr
  Rbr
  Rbl
  Shadow
  Opacity
  Overflow
  OverflowX
  OverflowY
  Cursor
  UserSelect
  PointerEvents
  TransProp
  TransEase
  TransDur
  Content
  VarSlot(name: String)
}

pub type Condition {
  Link
  Visited
  FocusWithin
  Hover
  Focus
  FocusVisible
  Active
  Disabled
  Checked
  Before
  After
  Placeholder
  Dark
  Sm
  Md
  Lg
  Xl
  Xl2
  Media(query: String)
  Container(name: String, query: String)
  Data(name: String, value: String)
  Aria(name: String, value: String)
}

pub type Decl {
  Atom(slot: Slot, prop: String, value: String)
  Many(items: List(Decl))
  Unset(slots: List(Slot))
  Cond(cond: Condition, decls: List(Decl))
  VarSet(name: String, value: String)
}

pub type DarkMode {
  DarkMedia
  DarkClass
  DarkSelector(selector: String)
}

pub type RuleMeta {
  RuleMeta(
    canonical_key: String,
    cls: String,
    slot_key: String,
    outer_tier: Int,
    sub_tier: Int,
    slot_order: Int,
    css: String,
  )
}

pub fn slot_to_id(slot: Slot) -> String {
  case slot {
    Display -> "display"
    BoxSizing -> "box_sizing"
    FlexDir -> "flex_dir"
    FlexWrap -> "flex_wrap"
    Flex -> "flex"
    FlexGrow -> "flex_grow"
    FlexShrink -> "flex_shrink"
    Items -> "items"
    Self -> "self"
    Justify -> "justify"
    GridCols -> "grid_cols"
    GridRows -> "grid_rows"
    ColSpan -> "col_span"
    RowSpan -> "row_span"
    RowGap -> "row_gap"
    ColGap -> "col_gap"
    Pos -> "pos"
    Top -> "top"
    Right -> "right"
    Bottom -> "bottom"
    Left -> "left"
    Z -> "z"
    Pt -> "pt"
    Pr -> "pr"
    Pb -> "pb"
    Pl -> "pl"
    Mt -> "mt"
    Mr -> "mr"
    Mb -> "mb"
    Ml -> "ml"
    W -> "w"
    H -> "h"
    MinW -> "min_w"
    MinH -> "min_h"
    MaxW -> "max_w"
    MaxH -> "max_h"
    Color -> "color"
    FontSize -> "font_size"
    LineHeight -> "line_height"
    FontWeight -> "font_weight"
    TextAlign -> "text_align"
    TextDecor -> "text_decor"
    Tracking -> "tracking"
    TextOverflow -> "text_overflow"
    WhiteSpace -> "white_space"
    Bg -> "bg"
    Btw -> "btw"
    Brw -> "brw"
    Bbw -> "bbw"
    Blw -> "blw"
    BorderStyle -> "border_style"
    BorderColor -> "border_color"
    Rtl -> "rtl"
    Rtr -> "rtr"
    Rbr -> "rbr"
    Rbl -> "rbl"
    Shadow -> "shadow"
    Opacity -> "opacity"
    Overflow -> "overflow"
    OverflowX -> "overflow_x"
    OverflowY -> "overflow_y"
    Cursor -> "cursor"
    UserSelect -> "user_select"
    PointerEvents -> "pointer_events"
    TransProp -> "trans_prop"
    TransEase -> "trans_ease"
    TransDur -> "trans_dur"
    Content -> "content"
    VarSlot(name) -> "var:" <> name
  }
}

pub fn slot_from_id(id: String) -> Result(Slot, Nil) {
  case id {
    "display" -> Ok(Display)
    "box_sizing" -> Ok(BoxSizing)
    "flex_dir" -> Ok(FlexDir)
    "flex_wrap" -> Ok(FlexWrap)
    "flex" -> Ok(Flex)
    "flex_grow" -> Ok(FlexGrow)
    "flex_shrink" -> Ok(FlexShrink)
    "items" -> Ok(Items)
    "self" -> Ok(Self)
    "justify" -> Ok(Justify)
    "grid_cols" -> Ok(GridCols)
    "grid_rows" -> Ok(GridRows)
    "col_span" -> Ok(ColSpan)
    "row_span" -> Ok(RowSpan)
    "row_gap" -> Ok(RowGap)
    "col_gap" -> Ok(ColGap)
    "pos" -> Ok(Pos)
    "top" -> Ok(Top)
    "right" -> Ok(Right)
    "bottom" -> Ok(Bottom)
    "left" -> Ok(Left)
    "z" -> Ok(Z)
    "pt" -> Ok(Pt)
    "pr" -> Ok(Pr)
    "pb" -> Ok(Pb)
    "pl" -> Ok(Pl)
    "mt" -> Ok(Mt)
    "mr" -> Ok(Mr)
    "mb" -> Ok(Mb)
    "ml" -> Ok(Ml)
    "w" -> Ok(W)
    "h" -> Ok(H)
    "min_w" -> Ok(MinW)
    "min_h" -> Ok(MinH)
    "max_w" -> Ok(MaxW)
    "max_h" -> Ok(MaxH)
    "color" -> Ok(Color)
    "font_size" -> Ok(FontSize)
    "line_height" -> Ok(LineHeight)
    "font_weight" -> Ok(FontWeight)
    "text_align" -> Ok(TextAlign)
    "text_decor" -> Ok(TextDecor)
    "tracking" -> Ok(Tracking)
    "text_overflow" -> Ok(TextOverflow)
    "white_space" -> Ok(WhiteSpace)
    "bg" -> Ok(Bg)
    "btw" -> Ok(Btw)
    "brw" -> Ok(Brw)
    "bbw" -> Ok(Bbw)
    "blw" -> Ok(Blw)
    "border_style" -> Ok(BorderStyle)
    "border_color" -> Ok(BorderColor)
    "rtl" -> Ok(Rtl)
    "rtr" -> Ok(Rtr)
    "rbr" -> Ok(Rbr)
    "rbl" -> Ok(Rbl)
    "shadow" -> Ok(Shadow)
    "opacity" -> Ok(Opacity)
    "overflow" -> Ok(Overflow)
    "overflow_x" -> Ok(OverflowX)
    "overflow_y" -> Ok(OverflowY)
    "cursor" -> Ok(Cursor)
    "user_select" -> Ok(UserSelect)
    "pointer_events" -> Ok(PointerEvents)
    "trans_prop" -> Ok(TransProp)
    "trans_ease" -> Ok(TransEase)
    "trans_dur" -> Ok(TransDur)
    "content" -> Ok(Content)
    "var:" <> name -> Ok(VarSlot(name))
    _ -> Error(Nil)
  }
}

pub fn slot_order_index(slot: Slot) -> Int {
  case slot {
    Display -> 1
    BoxSizing -> 2
    FlexDir -> 3
    FlexWrap -> 4
    Flex -> 5
    FlexGrow -> 6
    FlexShrink -> 7
    Items -> 8
    Self -> 9
    Justify -> 10
    GridCols -> 11
    GridRows -> 12
    ColSpan -> 13
    RowSpan -> 14
    RowGap -> 15
    ColGap -> 16
    Pos -> 17
    Top -> 18
    Right -> 19
    Bottom -> 20
    Left -> 21
    Z -> 22
    Pt -> 23
    Pr -> 24
    Pb -> 25
    Pl -> 26
    Mt -> 27
    Mr -> 28
    Mb -> 29
    Ml -> 30
    W -> 31
    H -> 32
    MinW -> 33
    MinH -> 34
    MaxW -> 35
    MaxH -> 36
    Color -> 37
    FontSize -> 38
    LineHeight -> 39
    FontWeight -> 40
    TextAlign -> 41
    TextDecor -> 42
    Tracking -> 43
    TextOverflow -> 44
    WhiteSpace -> 45
    Bg -> 46
    Btw -> 47
    Brw -> 48
    Bbw -> 49
    Blw -> 50
    BorderStyle -> 51
    BorderColor -> 52
    Rtl -> 53
    Rtr -> 54
    Rbr -> 55
    Rbl -> 56
    Shadow -> 57
    Opacity -> 58
    Overflow -> 59
    OverflowX -> 60
    OverflowY -> 61
    Cursor -> 62
    UserSelect -> 63
    PointerEvents -> 64
    TransProp -> 65
    TransEase -> 66
    TransDur -> 67
    Content -> 68
    VarSlot(_) -> 9999
  }
}

pub fn slot_is_shorthand(slot: Slot) -> Bool {
  case slot {
    Flex | Overflow -> True
    _ -> False
  }
}
