/// Typed color palette and color constructors for `lusx`.
import gleam/float
import gleam/int
import lusx/var.{type ColorVar}

/// An opaque CSS color value.
pub opaque type Color {
  Color(css: String)
}

/// Extract the underlying CSS color string.
pub fn to_css(color: Color) -> String {
  color.css
}

/// Construct a color from a raw CSS hex or color string (e.g. `"#0f172a"`).
pub fn hex(value: String) -> Color {
  Color(value)
}

/// Construct a color in the OKLCH color space (`l` in `0.0..1.0`, chroma `ch`, hue `h`).
pub fn oklch(l: Float, ch: Float, h: Float) -> Color {
  Color(
    "oklch("
    <> float.to_string(l)
    <> " "
    <> float.to_string(ch)
    <> " "
    <> float.to_string(h)
    <> ")",
  )
}

/// Apply an opacity percentage (`0..100`) to any color using `color-mix`.
pub fn alpha(color: Color, pct: Int) -> Color {
  let clamped = case pct < 0 {
    True -> 0
    False ->
      case pct > 100 {
        True -> 100
        False -> pct
      }
  }
  Color(
    "color-mix(in oklab, "
    <> color.css
    <> " "
    <> int.to_string(clamped)
    <> "%, transparent)",
  )
}

/// Reference a typed `ColorVar` CSS custom property (`var(--...)`).
pub fn var(token: ColorVar) -> Color {
  Color("var(" <> var.color_var_name(token) <> ")")
}

// ---------------------------------------------------------------------------
// Base Keywords
// ---------------------------------------------------------------------------

pub const transparent: Color = Color("transparent")

pub const current: Color = Color("currentColor")

pub const white: Color = Color("#ffffff")

pub const black: Color = Color("#000000")

// ---------------------------------------------------------------------------
// Slate
// ---------------------------------------------------------------------------

pub const slate_50: Color = Color("#f8fafc")

pub const slate_100: Color = Color("#f1f5f9")

pub const slate_200: Color = Color("#e2e8f0")

pub const slate_300: Color = Color("#cbd5e1")

pub const slate_400: Color = Color("#94a3b8")

pub const slate_500: Color = Color("#64748b")

pub const slate_600: Color = Color("#475569")

pub const slate_700: Color = Color("#334155")

pub const slate_800: Color = Color("#1e293b")

pub const slate_900: Color = Color("#0f172a")

pub const slate_950: Color = Color("#020617")

// ---------------------------------------------------------------------------
// Gray
// ---------------------------------------------------------------------------

pub const gray_50: Color = Color("#f9fafb")

pub const gray_100: Color = Color("#f3f4f6")

pub const gray_200: Color = Color("#e5e7eb")

pub const gray_300: Color = Color("#d1d5db")

pub const gray_400: Color = Color("#9ca3af")

pub const gray_500: Color = Color("#6b7280")

pub const gray_600: Color = Color("#4b5563")

pub const gray_700: Color = Color("#374151")

pub const gray_800: Color = Color("#1f2937")

pub const gray_900: Color = Color("#111827")

pub const gray_950: Color = Color("#030712")

// ---------------------------------------------------------------------------
// Zinc
// ---------------------------------------------------------------------------

pub const zinc_50: Color = Color("#fafafa")

pub const zinc_100: Color = Color("#f4f4f5")

pub const zinc_200: Color = Color("#e4e4e7")

pub const zinc_300: Color = Color("#d4d4d8")

pub const zinc_400: Color = Color("#a1a1aa")

pub const zinc_500: Color = Color("#71717a")

pub const zinc_600: Color = Color("#52525b")

pub const zinc_700: Color = Color("#3f3f46")

pub const zinc_800: Color = Color("#27272a")

pub const zinc_900: Color = Color("#18181b")

pub const zinc_950: Color = Color("#09090b")

// ---------------------------------------------------------------------------
// Blue
// ---------------------------------------------------------------------------

pub const blue_50: Color = Color("#eff6ff")

pub const blue_100: Color = Color("#dbeafe")

pub const blue_200: Color = Color("#bfdbfe")

pub const blue_300: Color = Color("#93c5fd")

pub const blue_400: Color = Color("#60a5fa")

pub const blue_500: Color = Color("#3b82f6")

pub const blue_600: Color = Color("#2563eb")

pub const blue_700: Color = Color("#1d4ed8")

pub const blue_800: Color = Color("#1e40af")

pub const blue_900: Color = Color("#1e3a8a")

pub const blue_950: Color = Color("#172554")

// ---------------------------------------------------------------------------
// Emerald
// ---------------------------------------------------------------------------

pub const emerald_50: Color = Color("#ecfdf5")

pub const emerald_100: Color = Color("#d1fae5")

pub const emerald_200: Color = Color("#a7f3d0")

pub const emerald_300: Color = Color("#6ee7b7")

pub const emerald_400: Color = Color("#34d399")

pub const emerald_500: Color = Color("#10b981")

pub const emerald_600: Color = Color("#059669")

pub const emerald_700: Color = Color("#047857")

pub const emerald_800: Color = Color("#065f46")

pub const emerald_900: Color = Color("#064e3b")

pub const emerald_950: Color = Color("#022c22")

// ---------------------------------------------------------------------------
// Amber
// ---------------------------------------------------------------------------

pub const amber_50: Color = Color("#fffbeb")

pub const amber_100: Color = Color("#fef3c7")

pub const amber_200: Color = Color("#fde68a")

pub const amber_300: Color = Color("#fcd34d")

pub const amber_400: Color = Color("#fbbf24")

pub const amber_500: Color = Color("#f59e0b")

pub const amber_600: Color = Color("#d97706")

pub const amber_700: Color = Color("#b45309")

pub const amber_800: Color = Color("#92400e")

pub const amber_900: Color = Color("#78350f")

pub const amber_950: Color = Color("#451a03")

// ---------------------------------------------------------------------------
// Red
// ---------------------------------------------------------------------------

pub const red_50: Color = Color("#fef2f2")

pub const red_100: Color = Color("#fee2e2")

pub const red_200: Color = Color("#fecaca")

pub const red_300: Color = Color("#fca5a5")

pub const red_400: Color = Color("#f87171")

pub const red_500: Color = Color("#ef4444")

pub const red_600: Color = Color("#dc2626")

pub const red_700: Color = Color("#b91c1c")

pub const red_800: Color = Color("#991b1b")

pub const red_900: Color = Color("#7f1d1d")

pub const red_950: Color = Color("#450a0a")
