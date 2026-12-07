# `lusx` V1 Syntax & Compile-Time Atomic CSS Contract (FROZEN)

> **Status:** FROZEN for V1 vertical-slice implementation.
> **Package:** Independent companion package `lusx` at `packages/lusx/` (JS managed via `pnpm-workspace.yaml`; Gleam linked via local path dependency `lui = { path = "../.." }`).
> **Scope:** Client-side JavaScript target (`target = "javascript"`), StyleX-style deterministic atomic CSS with Tailwind-like ergonomic utilities, compiled via a JS-side Rolldown plugin.
> **Non-Goals (V1):** SSR and hydration (BEAM SSR / JS SSR) are intentionally out of scope for V1, though canonical hashing is kept target-independent so future SSR support remains straightforward.

---

## 1. Repository & Packaging Layout

Gleam does not have a native workspace feature; monorepo sub-packages live in subdirectories and reference sibling/root packages via Gleam `path` dependencies, while `pnpm-workspace.yaml` manages the JavaScript side (Rolldown plugin, build scripts, and bundling tests).

```text
/
├── gleam.toml                  # Root `lui` package (UNCHANGED: gleam_stdlib + gleam_json only)
├── package.json                # Root `lui` JS package (UNCHANGED public exports & dist/ invariants)
├── pnpm-workspace.yaml         # Workspace config: packages: ["packages/*"]
├── docs/
│   └── lusx-v1-contract.md     # This frozen contract
└── packages/
    └── lusx/
        ├── gleam.toml          # name = "lusx", target = "javascript", lui = { path = "../.." }
        ├── package.json        # Workspace package exporting the Rolldown plugin
        ├── src/
        │   ├── lusx.gleam      # Core types, composition, lui Node/Part mounting, CSS vars
        │   ├── lusx/
        │   │   ├── s.gleam     # Atomic declarations, conditions, unset_* tombstones
        │   │   └── c.gleam     # Color palette constants & color constructors/modifiers
        │   └── lusx_ffi.mjs    # Minimal runtime merge / compiled-style bridge
        ├── plugin/
        │   └── rolldown.mjs    # JS-side compile-time extractor, folder & CSS emitter
        └── test/               # gleeunit + Rolldown E2E bundle verification tests
```

**Hard core-isolation invariant:** `lui` core (`src/lui/**`, root `gleam.toml`, `dist/lui.min.js`) MUST NOT depend on `lusx` or add style-specific kernel hooks for V1.

---

## 2. Public Gleam API & Syntax

> **Gleam Keyword Note:** `use` is a reserved keyword in Gleam (`use x <- ...`). Multi-style mounting uses `lusx.apply` (aligned with `view.apply_part`) rather than `use`.

### 2.1 Module `lusx` (Core & `lui` Integration)

```gleam
// Opaque types
pub opaque type Style
pub opaque type Decl
pub opaque type ColorVar
pub opaque type LenVar

// Theme tokens (public constructors allow `pub const`; helper functions also available)
pub type ColorVar { ColorVar(name: String) }   // in `lusx/var` (type re-exported by `lusx`)
pub type LenVar { LenVar(name: String) }       // in `lusx/var` (type re-exported by `lusx`)
pub fn color_var(name: String) -> ColorVar
pub fn len_var(name: String) -> LenVar

// Style construction & composition
pub const empty: Style
pub fn style(decls: List(Decl)) -> Style
pub fn merge(styles: List(Style)) -> Style
pub fn when(cond: Bool, style: Style) -> Style
pub fn opt(style: Option(Style)) -> Style

// Mounting onto lui `view.Node(msg)` (pipe-first, matching lui/html)
pub fn apply(node: view.Node(msg), styles: List(Style)) -> view.Node(msg)
pub fn inline(node: view.Node(msg), decls: List(Decl)) -> view.Node(msg)

// Mounting onto lui `part.PartBuilder(msg)` (pipe-first, matching lui/part)
pub fn part(builder: part.PartBuilder(msg), styles: List(Style)) -> part.PartBuilder(msg)
pub fn part_inline(builder: part.PartBuilder(msg), decls: List(Decl)) -> part.PartBuilder(msg)
```

### 2.2 Module `lusx/s` (Atomic Utilities & Conditions)

Because Gleam has no function overloading or default arguments, `lusx/s` enforces four uniform naming rules:

1. **Zero-arg enum utilities are `pub const Decl` (no parentheses, zero call allocation):**
   - Display & layout: `s.block`, `s.inline_block`, `s.inline`, `s.flex`, `s.inline_flex`, `s.grid`, `s.inline_grid`, `s.contents`, `s.hidden`
   - Flex & alignment: `s.flex_row`, `s.flex_col`, `s.flex_wrap`, `s.flex_nowrap`, `s.flex_1`, `s.flex_auto`, `s.flex_none`, `s.grow`, `s.grow_0`, `s.shrink`, `s.shrink_0`, `s.items_start`, `s.items_center`, `s.items_end`, `s.items_stretch`, `s.items_baseline`, `s.justify_start`, `s.justify_center`, `s.justify_end`, `s.justify_between`, `s.justify_around`, `s.justify_evenly`
   - Borders, radius & shadow defaults: `s.border` (`1px solid`), `s.border_0`, `s.border_2`, `s.border_4`, `s.border_t`, `s.border_r`, `s.border_b`, `s.border_l`, `s.rounded_none`, `s.rounded_sm`, `s.rounded`, `s.rounded_md`, `s.rounded_lg`, `s.rounded_xl`, `s.rounded_2xl`, `s.rounded_full`, `s.shadow_none`, `s.shadow_sm`, `s.shadow`, `s.shadow_md`, `s.shadow_lg`, `s.shadow_xl`
   - Position, overflow & interactivity: `s.relative`, `s.absolute`, `s.fixed`, `s.sticky`, `s.overflow_hidden`, `s.overflow_auto`, `s.overflow_scroll`, `s.overflow_visible`, `s.cursor_pointer`, `s.cursor_default`, `s.cursor_not_allowed`, `s.select_none`, `s.pointer_events_none`, `s.truncate`, `s.transition`, `s.transition_colors`
2. **Parameterized utilities use Tailwind's `Int` spacing scale (`n * 0.25rem`, natively supporting negatives like `s.mt(-4)`) plus explicit unit escape hatches:**
   - Padding: `s.p(Int)`, `s.px(Int)`, `s.py(Int)`, `s.pt(Int)`, `s.pr(Int)`, `s.pb(Int)`, `s.pl(Int)`
   - Margin: `s.m(Int)`, `s.mx(Int)`, `s.my(Int)`, `s.mt(Int)`, `s.mr(Int)`, `s.mb(Int)`, `s.ml(Int)`, plus `s.m_auto`, `s.mx_auto`, `s.ml_auto`, `s.mr_auto`
   - Gap & inset: `s.gap(Int)`, `s.gap_x(Int)`, `s.gap_y(Int)`, `s.inset(Int)`, `s.inset_x(Int)`, `s.inset_y(Int)`, `s.top(Int)`, `s.right(Int)`, `s.bottom(Int)`, `s.left(Int)`
   - Sizing: `s.w(Int)`, `s.h(Int)`, `s.size(Int)` (sets `w` + `h`), `s.min_w(Int)`, `s.min_h(Int)`, `s.max_w(Int)`, `s.max_h(Int)`, plus constants `s.w_full`, `s.w_screen`, `s.w_auto`, `s.w_fit`, `s.h_full`, `s.h_screen`, `s.h_dvh`, `s.h_auto`, `s.h_fit`
   - Unit suffixes & escape hatches: `*_px(Int)`, `*_rem(Float)`, `*_pct(Float)`, `*_frac(Int, Int)`, `*_raw(String)`, `*_var(LenVar)` (e.g., `s.p_px(13)`, `s.w_pct(50.0)`, `s.w_frac(1, 2)`, `s.p_raw("clamp(1rem, 2vw, 2rem)")`, `s.rounded_var(tokens.radius)`)
   - Grid / z-index / opacity / duration: `s.grid_cols(Int)`, `s.grid_rows(Int)`, `s.col_span(Int)`, `s.z(Int)`, `s.opacity(Int)` (`0..100`), `s.duration(Int)` (`ms`)
3. **Disambiguated typography (replacing Tailwind's overloaded `text-*`):**
   - Text color: `s.color(c.Color)` (parallel to `s.bg(c.Color)`, `s.border_color(c.Color)`)
   - Font size: `s.text_xs`, `s.text_sm`, `s.text_base`, `s.text_lg`, `s.text_xl`, `s.text_2xl`, `s.text_3xl` (`pub const Decl`) + `s.text_px(Int)`
   - Alignment: `s.text_left`, `s.text_center`, `s.text_right`, `s.text_justify` (`pub const Decl`)
   - Weight: `s.font_normal`, `s.font_medium`, `s.font_semibold`, `s.font_bold` (`pub const Decl`)
4. **Property unsetting (StyleX `null` semantics) & theme variable setters:**
   - `s.unset_p`, `s.unset_pt`, `s.unset_pr`, `s.unset_pb`, `s.unset_pl`, `s.unset_m`, `s.unset_mt`, ..., `s.unset_w`, `s.unset_h`, `s.unset_bg`, `s.unset_color`, `s.unset_border`, `s.unset_rounded`, `s.unset_shadow` (`pub const Decl`)
   - `s.set_color(var: ColorVar, value: c.Color) -> Decl`
   - `s.set_len_px(var: LenVar, px: Int) -> Decl`, `s.set_len_rem(var: LenVar, rem: Float) -> Decl`, `s.set_len_raw(var: LenVar, raw: String) -> Decl`
5. **Single-element condition modifiers (group-block syntax, freely nestable):**
   - Pseudo-classes: `s.hover(decls)`, `s.focus(decls)`, `s.focus_visible(decls)`, `s.active(decls)`, `s.disabled(decls)`, `s.checked(decls)`
   - Pseudo-elements: `s.before(decls)`, `s.after(decls)`, `s.placeholder(decls)`
   - Theme & responsive: `s.dark(decls)`, `s.sm(decls)`, `s.md(decls)`, `s.lg(decls)`, `s.xl(decls)`, `s.xl2(decls)`, `s.media(query, decls)`, `s.container(name, query, decls)`
   - State attributes (paired with `lui/part`): `s.data(name, value, decls)`, `s.aria(name, value, decls)`, `s.aria_expanded(decls)`, `s.aria_selected(decls)`, `s.aria_disabled(decls)`

### 2.3 Module `lusx/c` (Colors)

- `pub opaque type Color`
- Standard palette `pub const Color` tokens (`c.white`, `c.black`, `c.transparent`, `c.current`, Tailwind-aligned numeric scales such as `c.zinc_50`..`c.zinc_950`, `c.slate_*`, `c.blue_*`, `c.emerald_*`, `c.amber_*`, `c.red_*`, etc.)
- Constructors & modifiers: `c.hex(String)`, `c.oklch(Float, Float, Float)`, `c.alpha(Color, Int)` (`0..100`%), `c.var(ColorVar)`

### 2.4 End-to-End Usage Example

```gleam
import gleam/option.{type Option}
import lui/html
import lui/part
import lusx
import lusx/c
import lusx/s

import lusx/var.{ColorVar}

pub const surface = ColorVar("--ui-surface")
pub const fg = ColorVar("--ui-fg")

fn card() -> lusx.Style {
  lusx.style([
    s.flex,
    s.flex_col,
    s.gap(4),
    s.p(6),
    s.rounded_lg,
    s.bg(c.var(surface)),
    s.color(c.var(fg)),
    s.border,
    s.border_color(c.zinc_800),
    s.hover([s.bg(c.zinc_800)]),
    s.md([s.p(8)]),
    s.data("state", "open", [s.border_color(c.blue_500)]),
  ])
}

fn progress_bar(percent: Float, accent: c.Color) -> lusx.Style {
  lusx.style([
    s.h(2),
    s.rounded_full,
    s.w_pct(percent),
    s.bg(accent),
    s.hover([s.bg(c.alpha(accent, 85))]),
  ])
}

pub fn view(props_style: Option(lusx.Style), compact: Bool, progress: Float, accent: c.Color) {
  html.div([
    html.div([])
    |> lusx.apply([
      progress_bar(progress, accent),
      lusx.when(progress >=. 100.0, lusx.style([s.w_full])),
    ]),

    html.button([html.text("Save")])
    |> lusx.inline([
      s.px(4),
      s.py(2),
      s.rounded_md,
      s.text_sm,
      s.font_medium,
      s.color(c.white),
      s.bg(c.blue_600),
      s.hover([s.bg(c.blue_700)]),
      s.disabled([s.opacity(50), s.cursor_not_allowed]),
    ]),
  ])
  |> lusx.apply([
    card(),
    lusx.when(compact, lusx.style([s.p(3)])),
    lusx.opt(props_style), // e.g., lusx.style([s.pt(0)]) overrides ONLY padding-top
  ])
}
```

---

## 3. StyleX Atomic Semantics & Deterministic Cascade

### 3.1 Shorthand Expansion & Slot Model

Every CSS property maps to a canonical **longhand slot key** scoped by its condition tuple `(condition_key, slot_id)`:

| Shorthand | Expanded Longhand Slots |
| :--- | :--- |
| `p` / `px` / `py` | `pt`, `pr`, `pb`, `pl` (`px` -> `pl`, `pr`; `py` -> `pt`, `pb`) |
| `m` / `mx` / `my` | `mt`, `mr`, `mb`, `ml` (`mx` -> `ml`, `mr`; `my` -> `mt`, `mb`) |
| `size` | `w`, `h` |
| `inset` / `inset_x` / `inset_y` | `top`, `right`, `bottom`, `left` |
| `gap` | `row-gap`, `column-gap` |
| `rounded*` | `border-top-left-radius`, `border-top-right-radius`, `border-bottom-right-radius`, `border-bottom-left-radius` |
| `border` / `border_0` / `border_2` / `border_4` | 4 directional `border-*-width` slots + `border-style` slot (`solid` when non-zero) |

**Merge invariants:**
1. **Last-wins per `(condition_key, slot_id)`:** `lusx.apply([a, b])` and `lusx.merge([a, b])` fold left-to-right; later declarations overwrite only matching `(condition_key, slot_id)` entries.
2. **Tombstone removal (`unset_*`):** Sets target `(condition_key, slot_id)` entries to `null`, deleting any prior class name **and** any prior dynamic CSS variable without emitting a class.
3. **Dynamic-to-static cleanup:** Overriding a dynamic slot (e.g., `w_pct(progress)` carrying `.x_w_v` + `--x-w`) with a static value (e.g., `s.w_full`) or `s.unset_w` removes **both** `.x_w_v` and `--x-w`.
4. **Element-local scope:** Only single-element selectors (pseudos, attributes, `@media`, `@container`, `dark`) are permitted in V1. Arbitrary descendant/sibling combinators are excluded to keep atomic classes composable and order-independent.
5. **Single-merge rule:** Participating overrides MUST be passed in one `lusx.apply([...])` / `lusx.merge([...])` call; chaining separate `lusx.apply` calls appends strings at `html.class` level and cannot retroactively strip earlier classes.

### 3.2 Canonical Hashing & Deterministic CSS Emission Order

- **Class naming:** Derived strictly from canonical declaration text (`<condition>|<property>|<value>`) using a deterministic hash (e.g., FNV-1a / SHA-256 prefix encoded to `x[a-z0-9]{6,7}`). **NEVER** use `string.inspect`.
- **Dynamic variable naming:** Deterministic per `(condition_key, slot_id)` (e.g., `--x-<short_hash>`), ensuring base and `:hover` dynamic values for the same property never collide.
- **Deterministic CSS output tiers (ascending priority):**
  1. `0`: Theme variable setters (`--*`)
  2. `100`: Unexpanded shorthands (`transition`, etc.)
  3. `200`: Longhand properties (sorted by canonical `slot_id`, then class name)
  4. `300`: Pseudo-classes in canonical **LVFHA** order (`:link` < `:visited` < `:focus-within` < `:hover` < `:focus` < `:focus-visible` < `:active` < `:disabled` < `:checked`)
  5. `350`: Attribute selectors (`[data-*]`, `[aria-*]`, lexical order)
  6. `400`: Pseudo-elements (`::before`, `::after`, `::placeholder`)
  7. `500`: Responsive `@media` breakpoints in strictly ascending width (`sm` 640px < `md` 768px < `lg` 1024px < `xl` 1280px < `2xl` 1536px), preserving inner sub-priority
  8. `600`: Custom `@media` and `@container` queries

---

## 4. JS-Side Compiler Plugin Contract (Rolldown)

The compiler plugin runs as a Rolldown plugin over Gleam's compiled ESM `.mjs` files, leaving `gleam check`, `gleam lsp`, and Gleam source diagnostics completely untouched.

### 4.1 Static Extraction & Folding

1. **ESM binding tracking:** Track namespace and named imports from `lusx.mjs`, `lusx/s.mjs`, and `lusx/c.mjs` (plus constant `ColorVar` / `LenVar` definitions).
2. **`lusx.style([...])` folding:**
   - Pure static declarations are compiled at build time into a hoisted module constant (`$lusx.__c({ "<slotKey>": "x..." })`) and registered into the plugin's CSS collector.
   - All `$s.*` and `$c.*` calls inside folded definitions are removed so Rolldown's `treeshake: { moduleSideEffects: false }` strips `lusx/s` and `lusx/c` down to **0 bytes** in production bundles.
3. **`lusx.inline(node, [...])` direct collapse:**
   - When all declarations in `lusx.inline` are static, the plugin folds the call directly to `$html.class$(node, "x1 x2 ...")` (zero runtime `Style` allocation, zero runtime merge).
   - Same collapse applies to `lusx.part_inline(builder, [...])` -> `$part.class$(builder, "x1 x2 ...")`.
4. **Automatic dynamic atom compilation:**
   - When a parameterized utility receives a non-constant runtime expression (e.g., `s.w_pct(percent)`, `s.bg(accent)`, `s.hover([s.bg(c.alpha(accent, 85))])`), the plugin emits the static CSS rule referencing a scoped CSS variable (`.x_w_v{width:var(--x-w)}`) and rewrites that slot entry to `$lusx.__dyn(slotKey, "x_w_v", "--x-w", runtimeExpr)`.
   - Static sibling declarations inside the same `lusx.style([...])` remain purely static.

### 4.2 Plugin Configuration

```js
lusxPlugin({
  // Emitted single deduplicated stylesheet filename
  fileName: "lusx.css",
  // How `s.dark([...])` is emitted:
  //   "media" -> @media (prefers-color-scheme: dark) { ... }
  //   "class" -> .dark .x... { ... }
  //   { selector: '[data-theme="dark"]' } -> [data-theme="dark"] .x... { ... }
  darkMode: "media",
})
```

### 4.3 Uncompiled / Test-Mode Fallback (`gleam test`)

When code runs directly under `gleam test` (`gleeunit`, `lui/testing/play`, `scene`, `story`) without the Rolldown plugin:
- `lusx.style`, `lusx.merge`, `lusx.apply`, `lusx.inline`, `lusx.part`, and `lusx.part_inline` execute the **exact same** shorthand expansion, canonical hashing, slot merge, `unset_*` tombstone removal, and dynamic `--x-*` cleanup in the Gleam/JS runtime.
- Production bundles built with the Rolldown plugin fold away these calls and tree-shake the uncompiled runtime path away.

---

## 5. V1 Vertical Slice Acceptance Criteria

Implementation will proceed as a single end-to-end vertical slice verified against all criteria below:

1. **Workspace hygiene:** `pnpm-workspace.yaml` + `packages/lusx/` added; root `pnpm run build`, `pnpm run verify:dist`, `pnpm run test`, `pnpm run test:erlang`, and `pnpm run format:check` remain 100% green with 0-byte impact on `dist/lui.min.js`.
2. **Gleam unit tests (`gleeunit` in `packages/lusx`):**
   - Shorthand → longhand override (`p(6)` + `pt(0)` preserves `pr/pb/pl`, replaces only `pt`).
   - `unset_*` removes prior slot class & dynamic inline var without emitting a replacement class.
   - Dynamic atom override (`w_pct(42.0)` overridden by `w_full`) removes both dynamic class and `--x-*` inline style.
   - `lusx.apply`, `lusx.inline`, `lusx.part`, `lusx.part_inline` integrate cleanly with `lui/html` and `lui/part`.
   - Deterministic class names across repeated calls.
3. **Rolldown plugin E2E tests:**
   - Single deduplicated, deterministically priority-ordered `lusx.css` emitted (verifying LVFHA and ascending `@media` ordering).
   - Static `lusx.style([...])` hoisted to `$lusx.__c(...)` and `lusx/s` / `lusx/c` tree-shaken to 0 bytes in bundled JS.
   - Static `lusx.inline(...)` collapsed directly to `$html.class$(...)` with no runtime merge call.
   - Mixed static + dynamic `lusx.style([...])` emits `var(--x-*)` CSS rules (including condition-scoped pseudo dynamic vars) and strips `--x-*` when overridden.
   - `darkMode` option tested for `"media"` and `"class"`/`selector`.
