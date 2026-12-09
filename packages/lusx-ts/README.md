# `lusx-ts`

Compile-time, type-safe atomic CSS for **TypeScript** (Vite 8+ & Rolldown), built on the shared [`lusx`](../lusx/README.md) Tailwind CSS v4 spec and a pure-TypeScript compiler core with **zero Gleam toolchain dependency**.

> **Supported authoring language:** **TypeScript** (`.ts` / `.tsx` / `.mts`). Untyped JavaScript/JSX authoring is intentionally out of scope because compile-time type safety (`Color` vs `string`, `ColorVar` vs `LenVar`, `Decl` vs `Style`) is the core contract. For Gleam + `lui`, see [`packages/lusx/`](../lusx/README.md).

- **Self-contained npm package (`dist/`):** Prebuilt ESM + `.d.ts` artifacts and bundled host compiler (`dist/_compiler.js`), zero runtime dependency on `packages/lusx` or Gleam.
- **Zero-byte browser compiler:** Static `style([...])` folds to hoisted `/* @__PURE__ */` tables; static `inlineProps([...])` / `inlineAttrs([...])` collapses directly to parenthesized object literals; `lusx-ts/s`, fallback chunks, and compiler code tree-shake to `0` bytes in production and are pruned/redirected out of Vite dev module graphs.
- **Framework-agnostic + batteries included:** `props()` (`{ className?, style?: LusxCssVars }`) for React/Preact, `attrs()` (`{ class?, style?: string }`) for Vue/Solid/Svelte/HTML, and `resolve()` (`{ className, vars }`) for CSSOM / custom renderers.
- **Vite 8+ first-class DX:** Dev `virtual:lusx.css` with per-environment HMR and token reverse-dependency invalidation; production builds process emitted CSS through [Lightning CSS](https://lightningcss.dev/) (inheriting Vite's `build.cssMinify`, `build.cssTarget`, and `css.lightningcss` options, overridable via `lightningcss` plugin options or `lightningcss: false`), emit a globally sorted, content-hashed CSS asset from its final bytes, and link it cleanly into HTML entries.

---

## Quick Start

### 1. Configure Vite 8 (`lusx-ts/vite`)

```ts
// vite.config.ts
import { defineConfig } from "vite";
import { lusx } from "lusx-ts/vite";

export default defineConfig({
  plugins: [lusx()],
});
```

Or wire `lusxPlugin` from `"lusx-ts/rolldown"` for standalone Rolldown builds (Lightning CSS runs on emitted CSS by default, following `output.minify`, with optional `lightningcss: { minify, targets, ... }` or `lightningcss: false`).

### 2. Import Virtual CSS & Author Typed Atomic Styles

```tsx
// src/main.tsx
import "virtual:lusx.css";
import { attrs, colorVar, inlineProps, merge, props, resolve, style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";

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
      <span {...inlineProps([s.textSm, s.fontSemibold, s.color(c.slate700)])}>Title</span>
    </div>
  );
}

// @effect/ui / Vue / Solid / Svelte / HTML: { class?, style?: string }
export const htmlAttrs = attrs(merge(card, compact));

// Vanilla DOM / CSSOM / custom renderers: { className, vars }
export const resolved = resolve(card);
```

### Runnable Examples

- [`examples/lusx-react/`](../../examples/lusx-react/) — React + Vite 8 interactive showcase (`props()` / `inlineProps()`, theme tokens, overrides, `unsetP`, dynamic `var(--x-*)`, `aria-expanded` / `data-state`).
- [`examples/lusx-effect-ui/`](../../examples/lusx-effect-ui/) — `@effect/ui` + Effect v4 + Vite 8 interactive showcase (`Element.attrs(attrs(...))`, `inlineAttrs()`, headless `Disclosure` parts).
- [`examples/lusx-vite-ts/`](../../examples/lusx-vite-ts/) — Minimal vanilla TypeScript + Vite 8 + lazy chunk splitting fixture.

---

## Package Exports

| Subpath            | Purpose                                                                                                                                                            |
| :----------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `lusx-ts`          | `style`, `merge`, `props`, `attrs`, `inlineProps`, `inlineAttrs`, `resolve`, `toClassString`, `empty`, `colorVar`, `lenVar`, inspection helpers, and branded types |
| `lusx-ts/s`        | Generated `camelCase` atomic utilities, shorthands, conditions, CSS var setters, and `unset*` tombstones                                                           |
| `lusx-ts/c`        | Generated Tailwind v4 color tokens (`slate50`..`red950`, keywords) + `hex`, `oklch`, `alpha`, `var`, `toCss`                                                       |
| `lusx-ts/var`      | `colorVar`, `lenVar`, `colorVarName`, `lenVarName`                                                                                                                 |
| `lusx-ts/vite`     | Vite 8+ plugin (`lusx`, `lusxVite`, default) with dev `virtual:lusx.css` HMR and content-hashed production CSS                                                     |
| `lusx-ts/rolldown` | Rolldown plugin (`lusxPlugin`) for TypeScript builds                                                                                                               |
| `lusx-ts/runtime`  | Minimal compiler-injected runtime (zero fallback/compiler/Gleam deps)                                                                                              |

---

## Commands

Run from repository root or inside `packages/lusx-ts/`:

```sh
# Generate / verify TS catalog from packages/lusx/spec/*.json
pnpm --filter lusx-ts run gen:catalog
pnpm --filter lusx-ts run check:catalog

# Typecheck (tsrs), type-aware lint (oxlint), and format check (oxfmt)
pnpm --filter lusx-ts run typecheck
pnpm --filter lusx-ts run lint
pnpm --filter lusx-ts run format:check

# Build dist/ + closure & smoke verification (no Gleam build required)
pnpm --filter lusx-ts run build

# Run full test suite (tsrs, oxlint, compiler core, runtime, Rolldown TS, Vite 8, exact/loose types, real tarball install)
pnpm --filter lusx-ts run test
```
