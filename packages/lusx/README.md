# `lusx`

StyleX-style compile-time atomic CSS for Gleam and [`lui`](../../README.md), with Tailwind CSS v4 ergonomic utilities and a pure Gleam compiler core.

> Looking for TypeScript (React / Preact / Vue / Solid / Svelte / Vite 8 / Rolldown)? See the dedicated TypeScript package in [`packages/lusx-ts/`](../lusx-ts/README.md).

- **Zero impact on `lui` core:** Independent companion package (`packages/lusx/`), linked via Gleam path dependency (`lui = { path = "../.." }`) and `pnpm-workspace.yaml`.
- **Deterministic StyleX overrides:** Shorthands (`s.p(6)`, `s.px(4)`, `s.m(4)`, `s.rounded_lg`, `s.border`, `s.text_sm`, `s.transition_colors`) expand to typed longhand slots; later styles override only conflicting `(condition, slot)` entries, and `s.unset_*` tombstones propagate cleanly through `lusx.merge`.
- **Tailwind CSS v4 tokens (`tailwindcss@4.3.5`):** Synced offline via a Gleam tool (`dev/lusx_sync_tw4.gleam`) from the pinned upstream `theme.css` (`oklch` palette, `rem` breakpoints, unitless `calc(...)` line-heights, v4 radii & shadows).
- **Zero-byte browser compiler:** Static `lusx.style([...])` folds to hoisted `/* @__PURE__ */` tables; static `lusx.inline(...)` / `lusx.part_inline(...)` collapses directly to `html.class` / `part.class`; `lusx/s` and all `lusx/internal/*` modules tree-shake to `0` rendered bytes in Rolldown bundles.
- **Automatic StyleX dynamic atoms:** Runtime expressions (e.g. `s.w_pct(percent)`, `s.bg(accent)`, `s.hover([s.bg(c.alpha(accent, 80))])`) compile to scoped `var(--x-*)` rules + inline CSS variables, and static overrides strip stale inline variables automatically.

---

## Quick Start

### 1. Write Typed Atomic Styles in Gleam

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
    s.md([s.p(8)]),
    s.rounded_lg,
    s.bg(c.var(surface)),
    s.color(c.var(fg)),
    s.border,
    s.border_color(c.zinc_800),
    s.hover([s.bg(c.zinc_800)]),
    s.data("state", "open", [s.border_color(c.blue_500)]),
  ])
}

pub fn view(override: Option(lusx.Style), progress: Float, accent: c.Color) {
  html.div([
    html.div([])
    |> lusx.apply([
      lusx.style([s.h(2), s.rounded_full, s.w_pct(progress), s.bg(accent)]),
      lusx.when(progress >=. 100.0, lusx.style([s.w_full])),
    ]),
    html.button([html.text("Save")])
    |> lusx.inline([s.px(4), s.py(2), s.rounded_md, s.bg(c.blue_600), s.color(c.white)]),
  ])
  |> lusx.apply([card(), lusx.opt(override)])
}
```

Headless components mount styles directly onto `PartBuilder` with `lusx.part` / `lusx.part_inline`:

```gleam
part.new()
|> part.role("button")
|> part.aria_expanded(open)
|> lusx.part([trigger_style(), lusx.opt(override)])
|> part.bind(p)
```

### 2. Wire the Rolldown Plugin

```js
import { defineConfig } from "rolldown";
import { lusxPlugin } from "lusx/rolldown";

export default defineConfig({
  input: "./entry.mjs",
  platform: "browser",
  treeshake: { moduleSideEffects: false },
  plugins: [
    lusxPlugin({
      fileName: "lusx.css",
      darkMode: { selector: '[data-theme="dark"]' }, // or "media" | "class"
      // Lightning CSS runs on emitted CSS by default (follows `output.minify`):
      // lightningcss: { targets: ["chrome111", "safari16.4"] }, // or `false` to opt out
    }),
  ],
  output: {
    dir: "./dist",
    format: "esm",
    minify: true,
  },
});
```

See the full runnable browser app in [`examples/lusx/`](../../examples/lusx/).

---

## Architecture

| Layer | Location | Responsibility |
| :--- | :--- | :--- |
| **Public Gleam API** | `src/lusx.gleam`, `src/lusx/{s,c,var}.gleam` | `Style`, `Decl`, `ColorVar`/`LenVar`, composition (`merge`, `when`, `opt`), `lui` Node/Part mounting (`apply`, `inline`, `part`, `part_inline`), generated utilities & Tailwind v4 colors |
| **Pure Gleam Core & Planner** | `src/lusx/internal/{ir,fmt,hash,meta,fold,catalog,planner,uncompiled}.gleam` | Typed `Slot`/`Condition`/`Decl` ADTs, canonical value formatting, dual 32-bit FNV-1a UTF-16 hashing, deterministic cascade sorting & CSS rendering, extraction planner (`ExprNode` IR → `ModulePlan` + `Diagnostic`), and uncompiled `gleam test` fallback |
| **Thin Browser Runtime** | `src/lusx_runtime_ffi.mjs` | Minimal compiled style merge, dynamic variable cleanup, and individually tree-shakable `__fmt_*` formatters (zero imports from `s`, `c`, `catalog`, or `planner`) |
| **Shared Engine & Gleam Rolldown Adapter** | `plugin/{engine,gleam,lightningcss,rolldown}.mjs` | Dialect-agnostic extraction engine (`engine.mjs`) + Gleam dialect (`gleam.mjs`) + Lightning CSS artifact processor (`lightningcss.mjs`) + Rolldown adapter (`rolldown.mjs`) using built-in `rolldown/utils` `parseSync` and `RolldownMagicString` |
| **Offline Gleam Codegen & Sync Tools** | `dev/lusx_gen.gleam`, `dev/lusx_sync_tw4.gleam`, `spec/` | Single-source JSON catalog (`spec/lusx-catalog.json`) + pinned `tailwindcss@4.3.5` `@theme` snapshot (`spec/upstream/tailwind-v4-theme.css`) generating `c.gleam`, `s.gleam`, `internal/catalog.gleam`, and `internal/meta.gleam` |

---

## Commands

Run from repository root or inside `packages/lusx/`:

```sh
# Build & test (40 Gleam tests + 27 Rolldown E2E plugin tests, incl. examples/lusx)
pnpm --filter lusx run build
pnpm --filter lusx run test
pnpm --filter lusx run format:check

# Single-source catalog & Tailwind v4 drift checks (offline)
pnpm --filter lusx run check:tw4
pnpm --filter lusx run check:catalog

# Regenerate tokens / catalog after editing specs or updating pinned theme.css
pnpm --filter lusx run sync:tw4
pnpm --filter lusx run gen:catalog

# Build & preview the interactive browser example
pnpm --dir examples/lusx run build
pnpm --dir examples/lusx run preview
```

---

## Documentation

- **TypeScript Package:** [`packages/lusx-ts/`](../lusx-ts/README.md)
- **Syntax & Compiler Contract:** [`docs/lusx-v1-contract.md`](../../docs/lusx-v1-contract.md)
- **Tailwind CSS v4 Migration & Token Diffs:** [`docs/lusx-v4-migration.md`](../../docs/lusx-v4-migration.md)
- **Browser Example:** [`examples/lusx/`](../../examples/lusx/)
