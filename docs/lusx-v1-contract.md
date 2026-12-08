# `lusx` V1 Syntax & Compile-Time Atomic CSS Contract

> **Status:** Implemented & synced to current architecture (pure Gleam atomic core + extraction planner, single-source Gleam catalog generator, and pinned Tailwind CSS v4 `tailwindcss@4.3.5` tokens; see [`docs/lusx-v4-migration.md`](./lusx-v4-migration.md)).
> **Package:** Independent companion package `lusx` at `packages/lusx/` (JS workspace via `pnpm-workspace.yaml`; Gleam linked via local path dependency `lui = { path = "../.." }`).
> **Scope:** Client-side JavaScript target (`target = "javascript"`), StyleX-style deterministic atomic CSS with Tailwind-like ergonomic utilities, compiled via a Rolldown plugin powered by `rolldown/utils` `parseSync` and a pure Gleam core/planner.
> **Non-Goals (V1):** SSR and hydration (BEAM SSR / JS SSR) are intentionally out of scope for V1, though canonical UTF-16 FNV-1a hashing and pure Gleam core modules keep future SSR support straightforward.

---

## 1. Repository & Packaging Layout

Gleam does not have a native workspace feature; monorepo sub-packages live in subdirectories and reference sibling/root packages via Gleam `path` dependencies, while `pnpm-workspace.yaml` manages the JavaScript side (Rolldown plugin, build scripts, and bundling tests).

```text
/
├── gleam.toml                          # Root `lui` package (UNCHANGED: gleam_stdlib + gleam_json only)
├── package.json                        # Root `lui` JS package (UNCHANGED public exports & dist/ invariants)
├── pnpm-workspace.yaml                 # Workspace config: packages: ["packages/*"]
├── docs/
│   ├── lusx-v1-contract.md             # This syntax & compiler contract
│   └── lusx-v4-migration.md            # V1 -> Tailwind CSS v4 (4.3.5) token diff guide
├── examples/
│   └── lusx/                           # Interactive browser example (`lusx_example` / `lusx-example`)
└── packages/
    └── lusx/
        ├── gleam.toml                  # name = "lusx", target = "javascript", internal_modules = ["lusx/internal", "lusx/internal/*"]
        ├── package.json                # Workspace package exporting `lusx/rolldown` and gen/sync/test scripts
        ├── spec/
        │   ├── lusx-catalog.json       # SSOT utility, slot, condition, and dynamic-recipe specification
        │   ├── tailwind-tokens.json    # Synced Tailwind v4 token snapshot (offline builds)
        │   └── upstream/               # Pinned tailwindcss@4.3.5 theme.css + SHA-256 metadata
        ├── dev/
        │   ├── lusx_gen.gleam          # Gleam single-source catalog generator (`gen:catalog` / `check:catalog`)
        │   ├── lusx_sync_tw4.gleam     # Gleam Tailwind v4 `@theme` sync tool (`sync:tw4` / `check:tw4`)
        │   └── lusx_tool_ffi.mjs       # Thin Node fs/crypto/cli FFI for dev tools
        ├── src/
        │   ├── lusx.gleam              # Public types, composition, lui Node/Part mounting, inspection helpers
        │   ├── lusx/
        │   │   ├── var.gleam           # Public `ColorVar` / `LenVar` constructors & normalizers
        │   │   ├── c.gleam             # Generated Tailwind v4 oklch palette + `hex`/`oklch`/`alpha`/`var`
        │   │   ├── s.gleam             # Generated atomic declarations, conditions, `unset_*` tombstones
        │   │   └── internal/
        │   │       ├── ir.gleam        # Typed internal `Slot`, `Condition`, `Decl`, `DarkMode`, `RuleMeta`
        │   │       ├── fmt.gleam       # Canonical CSS value formatters (matching runtime FFI)
        │   │       ├── hash.gleam      # Dual 32-bit FNV-1a UTF-16 hashing (`hash_class`, `hash_var`)
        │   │       ├── meta.gleam      # Generated lightweight slot/breakpoint/pseudo metadata
        │   │       ├── fold.gleam      # Pure declaration folder, priority tiers, deterministic CSS renderer
        │   │       ├── catalog.gleam   # Generated compiler catalog (static/param/color/condition/dynamic specs)
        │   │       ├── planner.gleam   # Pure extraction planner (`ExprNode` IR -> `ModulePlan` + `Diagnostic`)
        │   │       └── uncompiled.gleam # Uncompiled runtime fallback (`gleam test`), no `catalog`/`planner` dep
        │   └── lusx_runtime_ffi.mjs    # Ultra-thin compiled browser runtime (`__c`, `__d`, `__dm`, `__apply_inline`, `__fmt_*`)
        ├── plugin/
        │   └── rolldown.mjs            # Thin Rolldown JS host adapter (`rolldown/utils` `parseSync` + Gleam planner)
        └── test/                       # `gleeunit` (core, planner, tw4 sync, lui integration) + Rolldown E2E tests
```

**Hard core-isolation invariant:** `lui` core (`src/lui/**`, root `gleam.toml`, root `package.json`, `dist/lui.min.js`) MUST NOT depend on `lusx` or add style-specific kernel hooks for V1.

---

## 2. Public Gleam API & Syntax

> **Gleam Keyword Note:** `use` is a reserved keyword in Gleam (`use x <- ...`). Multi-style mounting uses `lusx.apply` (aligned with `view.apply_part`) rather than `use`.

### 2.1 Module `lusx` (Core & `lui` Integration)

```gleam
// Public types & re-exported aliases
pub opaque type Style
pub type Decl = s.Decl                 // `s.Decl` itself is opaque
pub type ColorVar = var.ColorVar       // transparent `pub type ColorVar { ColorVar(name: String) }`
pub type LenVar = var.LenVar           // transparent `pub type LenVar { LenVar(name: String) }`

// Theme CSS variable helpers (public constructors in `lusx/var` allow `pub const`)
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

// Inspection helpers (testing & diagnostics)
pub fn to_class_string(styles: List(Style)) -> String
pub fn active_slot_count(styles: List(Style)) -> Int
pub fn slot_class(styles: List(Style), slot_key: String) -> String
pub fn slot_var(styles: List(Style), slot_key: String) -> String
```

### 2.2 Module `lusx/s` (Atomic Utilities & Conditions)

Because Gleam has no function overloading or default arguments, `lusx/s` is generated from `spec/lusx-catalog.json` + `spec/tailwind-tokens.json` under five uniform naming rules:

1. **Zero-arg enum utilities are `pub const Decl` (no parentheses, zero call allocation):**
   - Display & box: `s.block`, `s.inline_block`, `s.inline`, `s.flex`, `s.inline_flex`, `s.grid`, `s.inline_grid`, `s.contents`, `s.hidden`, `s.box_border`, `s.box_content`
   - Flex & alignment: `s.flex_row`, `s.flex_row_reverse`, `s.flex_col`, `s.flex_col_reverse`, `s.flex_wrap`, `s.flex_nowrap`, `s.flex_1`, `s.flex_auto`, `s.flex_none`, `s.grow`, `s.grow_0`, `s.shrink`, `s.shrink_0`, `s.items_*`, `s.self_*`, `s.justify_*`
   - Borders, radius & shadows (Tailwind v4 values): `s.border` (`1px solid`), `s.border_0`, `s.border_2`, `s.border_4`, `s.border_t`/`r`/`b`/`l`, `s.rounded_none`, `s.rounded_sm` (`0.25rem`), `s.rounded` (`0.25rem`), `s.rounded_md`, `s.rounded_lg`, `s.rounded_xl`, `s.rounded_2xl`, `s.rounded_full`, `s.shadow_none`, `s.shadow_sm`, `s.shadow`, `s.shadow_md`, `s.shadow_lg`, `s.shadow_xl`
   - Position, overflow & interactivity: `s.relative`, `s.absolute`, `s.fixed`, `s.sticky`, `s.overflow_hidden`/`auto`/`scroll`/`visible`, `s.overflow_x_auto`, `s.overflow_y_auto`, `s.cursor_pointer`/`default`/`not_allowed`, `s.select_none`, `s.pointer_events_none`/`auto`, `s.truncate`, `s.transition`, `s.transition_colors`
2. **Parameterized utilities use Tailwind's `Int` spacing scale (`n * 0.25rem`, natively supporting negatives like `s.mt(-4)`) plus explicit unit helpers:**
   - Padding & margin: `s.p`/`px`/`py`/`pt`/`pr`/`pb`/`pl(Int)`, `s.p_px`/`px_px`/`py_px`/`pt_px`/`pr_px`/`pb_px`/`pl_px(Int)`, `s.p_rem(Float)`, `s.p_raw(String)`, `s.m`/`mx`/`my`/`mt`/`mr`/`mb`/`ml(Int)`, `s.m_px`/`mt_px`/`mr_px`/`mb_px`/`ml_px(Int)`, plus `s.m_auto`/`mx_auto`/`ml_auto`/`mr_auto`
   - Gap & positioning: `s.gap`/`gap_x`/`gap_y(Int)`, `s.gap_px(Int)`, `s.inset`/`inset_x`/`inset_y`/`top`/`right`/`bottom`/`left(Int)`, `s.top_px`/`right_px`/`bottom_px`/`left_px(Int)`, `s.z(Int)`
   - Sizing: `s.w`/`h`/`size`/`min_w`/`min_h`/`max_w`/`max_h(Int)`, `s.w_px`/`h_px`/`max_w_px(Int)`, `s.w_rem`/`h_rem(Float)`, `s.w_pct`/`h_pct(Float)`, `s.w_frac`/`h_frac(Int, Int)`, `s.w_raw`/`h_raw(String)`, `s.w_var`/`h_var(LenVar)`, plus constants `s.w_full`/`screen`/`auto`/`fit`/`min`/`max`, `s.h_full`/`screen`/`dvh`/`auto`/`fit`, `s.max_w_md`/`lg`/`xl`/`full`
   - Borders, radius, grid & effects: `s.border_w(Int)` (static-only exclusion in dynamic recipes), `s.rounded_px`/`rounded_tl_px`/`tr_px`/`br_px`/`bl_px(Int)`, `s.rounded_var(LenVar)`, `s.grid_cols`/`grid_rows`/`col_span`/`row_span(Int)`, `s.opacity(Int)` (`0..100`), `s.duration(Int)` (`ms`), `s.content(String)`
3. **Disambiguated typography (replacing Tailwind's overloaded `text-*`):**
   - Text color: `s.color(c.Color)` (parallel to `s.bg(c.Color)`, `s.border_color(c.Color)`)
   - Font size & line-height: `s.text_xs`..`s.text_3xl` (`pub const Decl`, emitting Tailwind v4 unitless `calc(...)` `line-height` alongside `font-size`), `s.text_px(Int)`, `s.leading_none`/`tight`/`normal`/`relaxed`
   - Weight, align, decoration & tracking: `s.font_normal`/`medium`/`semibold`/`bold`, `s.text_left`/`center`/`right`/`justify`, `s.underline`/`no_underline`, `s.tracking_tight`/`normal`/`wide`
4. **Property unsetting (StyleX `null` semantics) & theme variable setters:**
   - `s.unset_p`, `s.unset_px`, `s.unset_py`, `s.unset_pt`, `s.unset_pr`, `s.unset_pb`, `s.unset_pl`, `s.unset_m`, `s.unset_mx`, `s.unset_my`, `s.unset_mt`, `s.unset_mr`, `s.unset_mb`, `s.unset_ml`, `s.unset_w`, `s.unset_h`, `s.unset_bg`, `s.unset_color`, `s.unset_border`, `s.unset_rounded`, `s.unset_shadow` (`pub const Decl`)
   - `s.set_color(var: ColorVar, value: c.Color) -> Decl`
   - `s.set_len_px(var: LenVar, px: Int) -> Decl`, `s.set_len_rem(var: LenVar, rem: Float) -> Decl`, `s.set_len_raw(var: LenVar, raw: String) -> Decl`
5. **Single-element condition modifiers (group-block syntax, freely nestable):**
   - Pseudo-classes: `s.hover`, `s.focus`, `s.focus_visible`, `s.focus_within`, `s.active`, `s.disabled`, `s.checked`
   - Pseudo-elements: `s.before`, `s.after`, `s.placeholder`
   - Theme & responsive: `s.dark`, `s.sm`, `s.md`, `s.lg`, `s.xl`, `s.xl2`, `s.media(query, decls)`, `s.container(name, query, decls)`
   - State attributes (paired with `lui/part`): `s.data(name, value, decls)`, `s.aria(name, value, decls)`, `s.aria_expanded`, `s.aria_selected`, `s.aria_disabled`

### 2.3 Module `lusx/c` (Colors)

- `pub opaque type Color` + `pub fn to_css(color: Color) -> String`
- Keywords: `c.transparent` (`"transparent"`), `c.current` (`"currentColor"`), `c.white` (`"#fff"`), `c.black` (`"#000"`)
- Generated Tailwind v4 `oklch(...)` palette constants (`slate`, `gray`, `zinc`, `blue`, `emerald`, `amber`, `red`, shades `50..950`)
- Constructors & modifiers: `c.hex(String)`, `c.oklch(Float, Float, Float)`, `c.alpha(Color, Int)` (`0..100`% via `color-mix(in oklab, ...)`), `c.var(ColorVar)`

### 2.4 End-to-End Usage Example

See the runnable interactive browser example in [`examples/lusx/`](../examples/lusx/).

```gleam
import gleam/option.{type Option}
import lui/html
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
```

---

## 3. StyleX Atomic Semantics & Deterministic Cascade

### 3.1 Shorthand Expansion & Slot Model

Every CSS property maps to a typed internal `ir.Slot` scoped by its condition path `(condition_key, slot_id)`:

| Shorthand / Composite | Expanded Longhand Slots (`ir.Slot`) |
| :--- | :--- |
| `p` / `px` / `py` | `pt`, `pr`, `pb`, `pl` (`px` -> `pl`, `pr`; `py` -> `pt`, `pb`) |
| `m` / `mx` / `my` / `m_auto` / `mx_auto` | `mt`, `mr`, `mb`, `ml` (`mx` -> `ml`, `mr`; `my` -> `mt`, `mb`) |
| `size` | `w`, `h` |
| `inset` / `inset_x` / `inset_y` | `top`, `right`, `bottom`, `left` |
| `gap` | `row_gap`, `col_gap` |
| `rounded*` | `rtl`, `rtr`, `rbr`, `rbl` |
| `border` / `border_0` / `border_2` / `border_4` / `border_w` | `btw`, `brw`, `bbw`, `blw` (+ `border_style: solid` when non-zero) |
| `text_xs`..`text_3xl` | `font_size`, `line_height` |
| `truncate` | `overflow`, `text_overflow`, `white_space` |
| `transition` / `transition_colors` | `trans_prop`, `trans_ease`, `trans_dur` |

**Merge invariants:**
1. **Last-wins per `(condition_key, slot_id)`:** `lusx.apply([a, b])` and `lusx.merge([a, b])` fold left-to-right; later declarations overwrite only matching `(condition_key, slot_id)` entries.
2. **Tombstone removal (`unset_*`):** Sets target `(condition_key, slot_id)` entries to `null`, deleting any prior class name **and** any prior dynamic CSS variable without emitting a class; tombstones propagate across nested `lusx.merge(...)` calls.
3. **Dynamic-to-static cleanup:** Overriding a dynamic slot (e.g. `w_pct(progress)` carrying `.x...` + `--x-...`) with a static value (e.g. `s.w_full`) or `s.unset_w` removes **both** the dynamic class and `--x-...`.
4. **Element-local scope:** Only single-element selectors (pseudos, attributes, `@media`, `@container`, `dark`) are permitted in V1.
5. **Single-merge rule:** Participating overrides MUST be passed in one `lusx.apply([...])` / `lusx.merge([...])` call.

### 3.2 Canonical Hashing & Deterministic CSS Emission Order

Implemented in pure Gleam in [`lusx/internal/hash.gleam`](../packages/lusx/src/lusx/internal/hash.gleam) and [`lusx/internal/fold.gleam`](../packages/lusx/src/lusx/internal/fold.gleam):

- **Class naming:** Dual 32-bit FNV-1a over UTF-16 code units of `<condition_key>|<property>|<value>`, formatted as 8-character `x<4><3>` Base36 (`hash_class`). Never uses `string.inspect`.
- **Dynamic variable naming:** Dual 32-bit FNV-1a over `<condition_key>|<slot_id>`, formatted as `--x-<4><2>` (`hash_var`), ensuring base and pseudo dynamic values for the same property never collide.
- **Deterministic CSS output tiers (ascending priority):**
  1. `0`: Theme variable setters (`--*`)
  2. `100`: Unexpanded shorthands (`flex`, `overflow`)
  3. `200`: Longhand properties (sorted by canonical `slot_order_index`, then class name)
  4. `300`: Pseudo-classes in canonical **LVFHA** order (`:link` < `:visited` < `:focus-within` < `:hover` < `:focus` < `:focus-visible` < `:active` < `:disabled` < `:checked`)
  5. `350`: Element attribute selectors (`[data-*]`, `[aria-*]`, lexical order)
  6. `370`: Ancestor `dark` selector prefix (when `darkMode` is `"class"` or `{ selector }`)
  7. `400`: Pseudo-elements (`::before`, `::after`, `::placeholder`)
  8. `505`: `@media (prefers-color-scheme: dark)` (when `darkMode` is `"media"`)
  9. `510–550`: Responsive `@media` breakpoints in strictly ascending `min-width` (`sm` `40rem` < `md` `48rem` < `lg` `64rem` < `xl` `80rem` < `2xl` `96rem`), preserving inner sub-priority
  10. `600`: Custom `@media` queries
  11. `620`: `@container` queries

---

## 4. Compiler Architecture (Pure Gleam Core/Planner + Thin Rolldown Adapter)

The compiler splits cleanly between a thin JS host adapter ([`packages/lusx/plugin/rolldown.mjs`](../packages/lusx/plugin/rolldown.mjs)) and a pure Gleam core + extraction planner (`packages/lusx/src/lusx/internal/*`), keeping `gleam check`, `gleam lsp`, and source diagnostics completely untouched.

### 4.1 Extraction, Folding & Safety Guarantees

1. **Parsing & verified module provenance:** Parses compiled ESM `.mjs` once via built-in `rolldown/utils` `parseSync` (consuming `staticImports`/`staticExports`, zero `oxc-parser` dependency); tracks verified imports of `lusx`, `lusx/s`, `lusx/c`, `lusx/var`, and `gleam.mjs`/`prelude.mjs` with full lexical scope/shadowing indexing, 2-arg `toList(elements, tail)` support, and cross-module `export *` constant resolution + watch invalidation (`addWatchFile`).
2. **Pure Gleam planning (`planner.plan_module`):** The JS adapter projects candidate call sites into typed `ExprNode` IR; the Gleam planner evaluates known constants/tokens/utilities, stages CSS rules transactionally per call site (committing only on full success and returning source-located `Diagnostic` warnings via `this.warn(...)` on unsupported sites), and preserves strict left-to-right single evaluation of dynamic arguments (with IIFE/hazard safety).
3. **`lusx.style([...])` folding:**
   - Pure static styles fold into module-level hoisted `const $$lusx_N = /* @__PURE__ */ $$lusx_rt.__c({ ... })` from `lusx_runtime_ffi.mjs`.
   - Mixed static + dynamic styles fold into `$$lusx_rt.__d(hoistedBase, dynEntries)` (using `$$lusx_rt.__dm(specs, val)` for multi-slot dynamic shorthands and individually importable `__fmt_*` helpers).
   - `lusx/s` and all `lusx/internal/*` modules tree-shake to `renderedLength === 0` across all output chunks under `treeshake: { moduleSideEffects: false }`.
4. **`lusx.inline` / `lusx.part_inline` direct collapse:**
   - Pure static calls collapse directly to `$html.class$(node, "x1 x2 ...")` / `$part.class$(builder, "x1 x2 ...")` (zero `Style` allocation, zero runtime merge; empty/all-unset sites preserve the target expression directly).
   - Mixed static + dynamic inline calls collapse to `$$lusx_rt.__apply_inline(...)`.

### 4.2 Plugin Configuration

```js
import { lusxPlugin } from "lusx/rolldown";

lusxPlugin({
  // Emitted single deduplicated stylesheet filename
  fileName: "lusx.css",
  // How `s.dark([...])` is emitted:
  //   "media" -> @media (prefers-color-scheme: dark) { ... }
  //   "class" -> .dark .x... { ... }
  //   { selector: '[data-theme="dark"]' } -> [data-theme="dark"] .x... { ... }
  darkMode: "media",
  // Emit CSS asset via Rolldown `emitFile` (default: true)
  emitCss: true,
  // Optional callback receiving the final sorted CSS string (after Lightning CSS)
  onCss: undefined,
  // Process emitted CSS with Lightning CSS (default: enabled; follows `output.minify`).
  // Pass `false` to emit raw compiler CSS, or `{ minify, targets, ... }` to customize.
  // `targets` accepts Lightning CSS `Targets` objects or browser strings (e.g. ["chrome111", "safari16.4"]).
  lightningcss: true,
});
```

### 4.3 Uncompiled / Test-Mode Fallback (`gleam test`)

When code runs directly under `gleam test` (`gleeunit`, `lui/testing/play`, `scene`, `story`) without the Rolldown plugin, `lusx.style` routes through pure Gleam [`lusx/internal/uncompiled.gleam`](../packages/lusx/src/lusx/internal/uncompiled.gleam) + `fold.gleam` (without importing `catalog` or `planner`), executing the exact same shorthand expansion, canonical hashing, slot merge, `unset_*` tombstone propagation, and dynamic `--x-*` cleanup.

---

## 5. Offline Spec Generation & Verification

All catalog modules and Tailwind v4 tokens are checked in and verified offline:

```sh
pnpm --filter lusx run check:tw4      # Verify pinned tailwindcss@4.3.5 SHA-256 & zero token drift
pnpm --filter lusx run check:catalog  # Verify c.gleam, s.gleam, internal/catalog.gleam, internal/meta.gleam
pnpm --filter lusx run test           # Run 38 gleeunit tests + 25 Rolldown E2E tests (incl. examples/lusx)
pnpm --filter lusx run format:check   # Verify gleam format across src, dev, test
```
