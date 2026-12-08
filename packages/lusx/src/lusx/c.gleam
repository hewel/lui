/// Typed color palette and color constructors for `lusx`.
/// GENERATED FROM `spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import lusx/var.{type ColorVar}

@external(javascript, "../lusx_runtime_ffi.mjs", "__fmt_oklch")
fn fmt_oklch(l: Float, ch: Float, h: Float) -> String

@external(javascript, "../lusx_runtime_ffi.mjs", "__fmt_color_alpha")
fn fmt_color_alpha(css: String, pct: Int) -> String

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
  Color(fmt_oklch(l, ch, h))
}

/// Apply an opacity percentage (`0..100`) to any color using `color-mix`.
pub fn alpha(color: Color, pct: Int) -> Color {
  Color(fmt_color_alpha(color.css, pct))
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

pub const white: Color = Color("#fff")

pub const black: Color = Color("#000")

// ---------------------------------------------------------------------------
// Slate
// ---------------------------------------------------------------------------

pub const slate_50: Color = Color("oklch(98.4% 0.003 247.858)")

pub const slate_100: Color = Color("oklch(96.8% 0.007 247.896)")

pub const slate_200: Color = Color("oklch(92.9% 0.013 255.508)")

pub const slate_300: Color = Color("oklch(86.9% 0.022 252.894)")

pub const slate_400: Color = Color("oklch(70.4% 0.04 256.788)")

pub const slate_500: Color = Color("oklch(55.4% 0.046 257.417)")

pub const slate_600: Color = Color("oklch(44.6% 0.043 257.281)")

pub const slate_700: Color = Color("oklch(37.2% 0.044 257.287)")

pub const slate_800: Color = Color("oklch(27.9% 0.041 260.031)")

pub const slate_900: Color = Color("oklch(20.8% 0.042 265.755)")

pub const slate_950: Color = Color("oklch(12.9% 0.042 264.695)")

// ---------------------------------------------------------------------------
// Gray
// ---------------------------------------------------------------------------

pub const gray_50: Color = Color("oklch(98.5% 0.002 247.839)")

pub const gray_100: Color = Color("oklch(96.7% 0.003 264.542)")

pub const gray_200: Color = Color("oklch(92.8% 0.006 264.531)")

pub const gray_300: Color = Color("oklch(87.2% 0.01 258.338)")

pub const gray_400: Color = Color("oklch(70.7% 0.022 261.325)")

pub const gray_500: Color = Color("oklch(55.1% 0.027 264.364)")

pub const gray_600: Color = Color("oklch(44.6% 0.03 256.802)")

pub const gray_700: Color = Color("oklch(37.3% 0.034 259.733)")

pub const gray_800: Color = Color("oklch(27.8% 0.033 256.848)")

pub const gray_900: Color = Color("oklch(21% 0.034 264.665)")

pub const gray_950: Color = Color("oklch(13% 0.028 261.692)")

// ---------------------------------------------------------------------------
// Zinc
// ---------------------------------------------------------------------------

pub const zinc_50: Color = Color("oklch(98.5% 0 none)")

pub const zinc_100: Color = Color("oklch(96.7% 0.001 286.375)")

pub const zinc_200: Color = Color("oklch(92% 0.004 286.32)")

pub const zinc_300: Color = Color("oklch(87.1% 0.006 286.286)")

pub const zinc_400: Color = Color("oklch(70.5% 0.015 286.067)")

pub const zinc_500: Color = Color("oklch(55.2% 0.016 285.938)")

pub const zinc_600: Color = Color("oklch(44.2% 0.017 285.786)")

pub const zinc_700: Color = Color("oklch(37% 0.013 285.805)")

pub const zinc_800: Color = Color("oklch(27.4% 0.006 286.033)")

pub const zinc_900: Color = Color("oklch(21% 0.006 285.885)")

pub const zinc_950: Color = Color("oklch(14.1% 0.005 285.823)")

// ---------------------------------------------------------------------------
// Blue
// ---------------------------------------------------------------------------

pub const blue_50: Color = Color("oklch(97% 0.014 254.604)")

pub const blue_100: Color = Color("oklch(93.2% 0.032 255.585)")

pub const blue_200: Color = Color("oklch(88.2% 0.059 254.128)")

pub const blue_300: Color = Color("oklch(80.9% 0.105 251.813)")

pub const blue_400: Color = Color("oklch(70.7% 0.165 254.624)")

pub const blue_500: Color = Color("oklch(62.3% 0.214 259.815)")

pub const blue_600: Color = Color("oklch(54.6% 0.245 262.881)")

pub const blue_700: Color = Color("oklch(48.8% 0.243 264.376)")

pub const blue_800: Color = Color("oklch(42.4% 0.199 265.638)")

pub const blue_900: Color = Color("oklch(37.9% 0.146 265.522)")

pub const blue_950: Color = Color("oklch(28.2% 0.091 267.935)")

// ---------------------------------------------------------------------------
// Emerald
// ---------------------------------------------------------------------------

pub const emerald_50: Color = Color("oklch(97.9% 0.021 166.113)")

pub const emerald_100: Color = Color("oklch(95% 0.052 163.051)")

pub const emerald_200: Color = Color("oklch(90.5% 0.093 164.15)")

pub const emerald_300: Color = Color("oklch(84.5% 0.143 164.978)")

pub const emerald_400: Color = Color("oklch(76.5% 0.177 163.223)")

pub const emerald_500: Color = Color("oklch(69.6% 0.17 162.48)")

pub const emerald_600: Color = Color("oklch(59.6% 0.145 163.225)")

pub const emerald_700: Color = Color("oklch(50.8% 0.118 165.612)")

pub const emerald_800: Color = Color("oklch(43.2% 0.095 166.913)")

pub const emerald_900: Color = Color("oklch(37.8% 0.077 168.94)")

pub const emerald_950: Color = Color("oklch(26.2% 0.051 172.552)")

// ---------------------------------------------------------------------------
// Amber
// ---------------------------------------------------------------------------

pub const amber_50: Color = Color("oklch(98.7% 0.022 95.277)")

pub const amber_100: Color = Color("oklch(96.2% 0.059 95.617)")

pub const amber_200: Color = Color("oklch(92.4% 0.12 95.746)")

pub const amber_300: Color = Color("oklch(87.9% 0.169 91.605)")

pub const amber_400: Color = Color("oklch(82.8% 0.189 84.429)")

pub const amber_500: Color = Color("oklch(76.9% 0.188 70.08)")

pub const amber_600: Color = Color("oklch(66.6% 0.179 58.318)")

pub const amber_700: Color = Color("oklch(55.5% 0.163 48.998)")

pub const amber_800: Color = Color("oklch(47.3% 0.137 46.201)")

pub const amber_900: Color = Color("oklch(41.4% 0.112 45.904)")

pub const amber_950: Color = Color("oklch(27.9% 0.077 45.635)")

// ---------------------------------------------------------------------------
// Red
// ---------------------------------------------------------------------------

pub const red_50: Color = Color("oklch(97.1% 0.013 17.38)")

pub const red_100: Color = Color("oklch(93.6% 0.032 17.717)")

pub const red_200: Color = Color("oklch(88.5% 0.062 18.334)")

pub const red_300: Color = Color("oklch(80.8% 0.114 19.571)")

pub const red_400: Color = Color("oklch(70.4% 0.191 22.216)")

pub const red_500: Color = Color("oklch(63.7% 0.237 25.331)")

pub const red_600: Color = Color("oklch(57.7% 0.245 27.325)")

pub const red_700: Color = Color("oklch(50.5% 0.213 27.518)")

pub const red_800: Color = Color("oklch(44.4% 0.177 26.899)")

pub const red_900: Color = Color("oklch(39.6% 0.141 25.723)")

pub const red_950: Color = Color("oklch(25.8% 0.092 26.042)")
