/// StyleX-style compile-time atomic CSS for `lui`.
///
/// Build styles with `lusx.style([...])`, compose them with `lusx.merge`,
/// `lusx.when`, and `lusx.opt`, and attach them to `lui` views via
/// `lusx.apply` / `lusx.inline` (or `lusx.part` / `lusx.part_inline`).
import gleam/option.{type Option, None, Some}
import lui/part.{type PartBuilder}
import lui/view.{type Node}
import lusx/internal/uncompiled
import lusx/s.{type Decl as SDecl}
import lusx/var.{type ColorVar as VarColor, type LenVar as VarLen}

/// Re-exported declaration type constructed by `lusx/s`.
pub type Decl =
  SDecl

/// Re-exported typed color CSS custom property token.
pub type ColorVar =
  VarColor

/// Re-exported typed length CSS custom property token.
pub type LenVar =
  VarLen

/// An opaque compiled StyleX slot map.
pub opaque type Style {
  Empty
}

/// Create a typed color CSS custom property token (e.g. `"--ui-surface"`).
pub fn color_var(name: String) -> ColorVar {
  var.color_var(name)
}

/// Create a typed length CSS custom property token (e.g. `"--ui-radius"`).
pub fn len_var(name: String) -> LenVar {
  var.len_var(name)
}

/// An empty style with no declarations.
pub const empty: Style = Empty

/// Construct a reusable `Style` from atomic declarations.
/// Folded at compile time by the `lusx` Rolldown plugin.
pub fn style(decls: List(Decl)) -> Style {
  from_fold_slots_ffi(uncompiled.fold_to_slot_entries(decls))
}

/// Merge multiple styles left-to-right (last-wins per `(condition, slot)`).
/// Preserves `s.unset_*` tombstones so merged styles compose cleanly downstream.
pub fn merge(styles: List(Style)) -> Style {
  merge_styles_ffi(styles)
}

/// Include `s` when `cond` is `True`, otherwise return an empty style.
pub fn when(cond: Bool, s: Style) -> Style {
  case cond {
    True -> s
    False -> empty
  }
}

/// Unwrap an `Option(Style)` for caller-provided style overrides.
pub fn opt(s: Option(Style)) -> Style {
  case s {
    Some(inner) -> inner
    None -> empty
  }
}

/// Merge `styles` left-to-right and apply the resolved atomic classes and
/// dynamic CSS variables to a `lui` `Node(msg)`.
pub fn apply(node: Node(msg), styles: List(Style)) -> Node(msg) {
  apply_styles_ffi(node, styles, view.with_class, view.with_style)
}

/// Apply atomic declarations directly to a `lui` `Node(msg)`.
/// When all declarations are static, the Rolldown plugin collapses this call
/// directly to `html.class(node, "...")` with zero runtime merge overhead.
pub fn inline(node: Node(msg), decls: List(Decl)) -> Node(msg) {
  apply(node, [style(decls)])
}

/// Merge `styles` left-to-right and apply the resolved atomic classes and
/// dynamic CSS variables to a `lui` `PartBuilder(msg)`.
pub fn part(
  builder: PartBuilder(msg),
  styles: List(Style),
) -> PartBuilder(msg) {
  apply_styles_ffi(builder, styles, part.class, part.style)
}

/// Apply atomic declarations directly to a `lui` `PartBuilder(msg)`.
/// When all declarations are static, the Rolldown plugin collapses this call
/// directly to `part.class(builder, "...")` with zero runtime merge overhead.
pub fn part_inline(
  builder: PartBuilder(msg),
  decls: List(Decl),
) -> PartBuilder(msg) {
  part(builder, [style(decls)])
}

// ---------------------------------------------------------------------------
// Inspection Helpers (useful for unit tests & diagnostics)
// ---------------------------------------------------------------------------

/// Resolve the space-separated atomic class string for `styles`.
pub fn to_class_string(styles: List(Style)) -> String {
  resolve_classes_str_ffi(styles)
}

/// Count active (non-unset) slots after merging `styles`.
pub fn active_slot_count(styles: List(Style)) -> Int {
  resolve_slot_count_ffi(styles)
}

/// Look up the resolved class name for a specific slot key (or `""` if absent/unset).
pub fn slot_class(styles: List(Style), slot_key: String) -> String {
  resolve_slot_class_ffi(styles, slot_key)
}

/// Look up the dynamic CSS variable binding `"--x-...=val"` for a slot key (or `""`).
pub fn slot_var(styles: List(Style), slot_key: String) -> String {
  resolve_slot_var_ffi(styles, slot_key)
}

// ---------------------------------------------------------------------------
// FFI Bindings
// ---------------------------------------------------------------------------

@external(javascript, "./lusx_runtime_ffi.mjs", "__from_fold_slots")
fn from_fold_slots_ffi(entries: List(#(String, Bool, String))) -> Style

@external(javascript, "./lusx_runtime_ffi.mjs", "merge_styles")
fn merge_styles_ffi(styles: List(Style)) -> Style

@external(javascript, "./lusx_runtime_ffi.mjs", "apply_styles")
fn apply_styles_ffi(
  target: t,
  styles: List(Style),
  add_class: fn(t, String) -> t,
  add_style: fn(t, String, String) -> t,
) -> t

@external(javascript, "./lusx_runtime_ffi.mjs", "resolve_classes_str")
fn resolve_classes_str_ffi(styles: List(Style)) -> String

@external(javascript, "./lusx_runtime_ffi.mjs", "resolve_slot_count")
fn resolve_slot_count_ffi(styles: List(Style)) -> Int

@external(javascript, "./lusx_runtime_ffi.mjs", "resolve_slot_class")
fn resolve_slot_class_ffi(styles: List(Style), slot_key: String) -> String

@external(javascript, "./lusx_runtime_ffi.mjs", "resolve_slot_var")
fn resolve_slot_var_ffi(styles: List(Style), slot_key: String) -> String
