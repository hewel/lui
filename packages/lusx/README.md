# `lusx`

StyleX-style compile-time, type-safe atomic CSS for **Gleam ([`lui`](../../README.md)) and TypeScript**, with Tailwind CSS v4 ergonomic utilities and a pure Gleam compiler core.

> **Supported authoring languages:** **Gleam** and **TypeScript** (`.ts` / `.tsx` / `.mts`). Untyped JavaScript authoring is intentionally out of scope because compile-time type safety (`Color` vs `string`, `ColorVar` vs `LenVar`, `Decl` vs `Style`) is the core contract.

- **Zero impact on `lui` core:** Independent companion package (`packages/lusx/`), linked via Gleam path dependency (`lui = { path = "../.." }`) and `pnpm-workspace.yaml`.
- **Zero Gleam requirement for TypeScript consumers:** Prebuilt self-contained ESM + `.d.ts` artifacts in `dist/` (with bundled host compiler `dist/_compiler.js`).
- **Deterministic StyleX overrides:** Shorthands (`s.p(6)`, `s.px(4)`, `s.m(4)`, `s.roundedLg` / `s.rounded_lg`, `s.border`, `s.textSm` / `s.text_sm`) expand to typed longhand slots; later styles override only conflicting `(condition, slot)` entries, and `unset*` tombstones propagate cleanly through `merge`.
- **Tailwind CSS v4 tokens (`tailwindcss@4.3.5`):** Synced offline via a Gleam tool (`dev/lusx_sync_tw4.gleam`) from the pinned upstream `theme.css` (`oklch` palette, `rem` breakpoints, unitless `calc(...)` line-heights, v4 radii & shadows).
- **Zero-byte browser compiler:** Static `style([...])` folds to hoisted `/* @__PURE__ */` tables; static inline calls collapse directly (`html.class` / `part.class` in Gleam, `({ className })` / `({ class })` in TypeScript); `lusx/s`, fallback chunks, and compiler code tree-shake to `0` bytes in production and are pruned/redirected out of Vite dev module graphs.
- **Automatic StyleX dynamic atoms:** Runtime expressions (e.g. `s.wPct(percent)` / `s.w_pct(percent)`, `s.bg(accent)`, `s.hover([s.bg(c.alpha(accent, 80))])`) compile to scoped `var(--x-*)` rules + inline CSS variables, and static overrides strip stale inline variables automatically.

---

## Quick Start — TypeScript (Vite 8+ / Rolldown)

### 1. Configure Vite 8 (`lusx/vite`)

```ts
// vite.config.ts
import { defineConfig } from "vite";
import { lusx } from "lusx/vite";

export default defineConfig({
  plugins: [lusx()],
});
```

Or wire `lusxPlugin` from `"lusx/rolldown"` for standalone Rolldown builds.

### 2. Import Virtual CSS & Author Typed Atomic Styles

```tsx
// src/main.tsx
import "virtual:lusx.css";
import { attrs, colorVar, inlineProps, merge, props, resolve, style } from "lusx";
import * as c from "lusx/c";
import * as s from "lusx/s";

export const accent = colorVar("--brand-accent");

const card = style([
  s.flex,
  s.flexCol,
  s.p(4),
  s.roundedLg,
  s.bg(c.slate50),
  s.dark([s.bg(c.slate900)]),
  s.hover([s.bg(c.alpha(c.blue500, 12))]),
]);

const compact = style([s.unsetP, s.px(2), s.py(1)]);

// React / Preact: { className?, style?: LusxCssVars }
export function Card({ dense, width }: { dense?: boolean; width: number }) {
  const dyn = style([s.wPx(width), s.color(c.var(accent))]);
  return (
    <div {...props(card, dense && compact, dyn)}>
      <span {...inlineProps([s.textSm, s.fontSemibold, s.color(c.slate700)])}>
        Title
      </span>
    </div>
  );
}

// Vue / Solid / Svelte / HTML: { class?, style?: string }
export const htmlAttrs = attrs(merge(card, compact));

// Vanilla DOM / CSSOM / custom renderers: { className, vars }
export const resolved = resolve(card);
```

See the full runnable TypeScript + Vite 8 example in [`examples/lusx-vite-ts/`](../../examples/lusx-vite-ts/).

### Package Exports (TypeScript)

| Subpath | Purpose |
| :--- | :--- |
| `lusx` | `style`, `merge`, `props`, `attrs`, `inlineProps`, `inlineAttrs`, `resolve`, `toClassString`, `empty`, `colorVar`, `lenVar`, inspection helpers, and branded types |
| `lusx/s` | Generated `camelCase` atomic utilities, shorthands, conditions, CSS var setters, and `unset*` tombstones |
| `lusx/c` | Generated Tailwind v4 color tokens (`slate50`..`red950`, keywords) + `hex`, `oklch`, `alpha`, `var`, `toCss` |
| `lusx/var` | `colorVar`, `lenVar`, `colorVarName`, `lenVarName` |
| `lusx/vite` | Vite 8+ plugin (`lusx`, `lusxVite`, default) with dev `virtual:lusx.css` + HMR and content-hashed final-bytes production CSS |
| `lusx/rolldown` | Rolldown plugin (`lusxPlugin`) supporting both Gleam and TypeScript |
| `lusx/runtime` | Minimal compiler-injected runtime (zero fallback/compiler/Gleam deps) |

---

## Quick Start — Gleam (`lui`)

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
    }),
  ],
  output: {
    dir: "./dist",
    format: "esm",
    minify: true,
  },
});
```

See the full runnable Gleam browser app in [`examples/lusx/`](../../examples/lusx/).

---

## Architecture

| Layer | Location | Responsibility |
| :--- | :--- | :--- |
| **Public Gleam API** | `src/lusx.gleam`, `src/lusx/{s,c,var}.gleam` | `Style`, `Decl`, `ColorVar`/`LenVar`, composition (`merge`, `when`, `opt`), `lui` Node/Part mounting (`apply`, `inline`, `part`, `part_inline`), generated utilities & Tailwind v4 colors |
| **Pure Gleam Core & Planner** | `src/lusx/internal/{ir,fmt,hash,meta,fold,catalog,planner,uncompiled}.gleam` | Typed `Slot`/`Condition`/`Decl` ADTs, canonical value formatting, dual 32-bit FNV-1a UTF-16 hashing, deterministic cascade sorting & CSS rendering, extraction planner (`ExprNode` IR → `ModulePlan` + `Diagnostic`), and uncompiled fallback |
| **TypeScript Surface & Runtime** | `js/`, `js/generated/`, `dist/` | Branded `.d.ts` declarations, lightweight `c`/`var`/`runtime` modules, single-IR-graph uncompiled fallback, private bundled host compiler (`dist/_compiler.js`), and `scripts/verify_dist.mjs` closure checks |
| **Thin Browser Runtime** | `src/lusx_runtime_ffi.mjs`, `js/runtime.mjs` | Minimal compiled style merge, dynamic variable cleanup, `props`/`attrs`/`resolve` projections, and finite-domain `__fmt_*` formatters (zero imports from `s`, `c`, `catalog`, or `planner`) |
| **Compiler Plugins** | `plugin/{core,rolldown,vite}.mjs` | Dual Gleam + TypeScript AST extractor, strict constant/TDZ folding, demand-driven remote token lookup, unused DSL import pruning & barrel redirection, Rolldown adapter (`lusx/rolldown`), and Vite 8+ Environment HMR + content-hashed production CSS adapter (`lusx/vite`) |
| **Offline Gleam Codegen & Sync Tools** | `dev/lusx_gen.gleam`, `dev/lusx_sync_tw4.gleam`, `spec/` | Single-source JSON catalog (`spec/lusx-catalog.json`) + pinned `tailwindcss@4.3.5` `@theme` snapshot generating both Gleam modules (`c`, `s`, `catalog`, `meta`) and TypeScript surface (`js/generated/{c,s,names}`) |

---

## Commands

Run from repository root or inside `packages/lusx/`:

```sh
# Build Gleam + prebuilt dist/ + closure & smoke verification
pnpm --filter lusx run build

# Run full test suite (Gleam, Rolldown Gleam & TS, Vite 8, runtime, tsc exact/loose, real tarball install)
pnpm --filter lusx run test
pnpm --filter lusx run format:check

# Individual test targets
pnpm --filter lusx run test:gleam
pnpm --filter lusx run test:plugin
pnpm --filter lusx run test:js-runtime
pnpm --filter lusx run test:js-rolldown
pnpm --filter lusx run test:vite
pnpm --filter lusx run test:types
pnpm --filter lusx run test:tarball

# Single-source catalog & Tailwind v4 drift checks (offline)
pnpm --filter lusx run check:tw4
pnpm --filter lusx run check:catalog

# Regenerate tokens / catalog after editing specs or updating pinned theme.css
pnpm --filter lusx run sync:tw4
pnpm --filter lusx run gen:catalog

# Build & preview examples
pnpm --dir examples/lusx run build
pnpm --dir examples/lusx run preview
```

---

## Documentation

- **Syntax & Compiler Contract:** [`docs/lusx-v1-contract.md`](../../docs/lusx-v1-contract.md)
- **Tailwind CSS v4 Migration & Token Diffs:** [`docs/lusx-v4-migration.md`](../../docs/lusx-v4-migration.md)
- **Gleam Browser Example:** [`examples/lusx/`](../../examples/lusx/)
- **TypeScript + Vite 8 Example:** [`examples/lusx-vite-ts/`](../../examples/lusx-vite-ts/)
