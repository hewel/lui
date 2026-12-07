/// Typed CSS custom property token definitions for `lusx`.
/// A typed CSS custom property token holding a color value (e.g. `"--ui-surface"`).
/// Exposed as a public constructor so tokens can be declared as Gleam `pub const` values:
/// `pub const surface = var.ColorVar("--ui-surface")`.
pub type ColorVar {
  ColorVar(name: String)
}

/// A typed CSS custom property token holding a length/dimension value (e.g. `"--ui-radius"`).
pub type LenVar {
  LenVar(name: String)
}

/// Create a typed color CSS custom property token.
/// Automatically normalizes a leading `"--"` prefix if omitted.
pub fn color_var(name: String) -> ColorVar {
  ColorVar(normalize_var_name(name))
}

/// Create a typed length CSS custom property token.
/// Automatically normalizes a leading `"--"` prefix if omitted.
pub fn len_var(name: String) -> LenVar {
  LenVar(normalize_var_name(name))
}

/// Return the normalized CSS custom property name (including leading `"--"`).
pub fn color_var_name(token: ColorVar) -> String {
  normalize_var_name(token.name)
}

/// Return the normalized CSS custom property name (including leading `"--"`).
pub fn len_var_name(token: LenVar) -> String {
  normalize_var_name(token.name)
}

fn normalize_var_name(name: String) -> String {
  case name {
    "--" <> _ -> name
    _ -> "--" <> name
  }
}
