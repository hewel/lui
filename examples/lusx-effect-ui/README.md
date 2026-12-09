# `lusx-ts` + `@effect/ui` Example

Interactive `@effect/ui` + Effect v4 + Vite 8 example demonstrating compile-time atomic CSS with `lusx-ts` (`attrs()`, `inlineAttrs()`, `style()`, `merge()`, `resolve()`, typed CSS custom property tokens, dynamic `var(--x-*)` atoms, and headless `@effect/ui` component parts).

## Prerequisites

1. Build `packages/lusx-ts` once from the repository root:

   ```bash
   pnpm --filter lusx-ts run build
   ```

2. `@effect/ui` is not yet published on npm; `package.json` references a sibling checkout of [`Effect-TS/ui`](https://github.com/Effect-TS/ui) at `../../../ui/packages/ui` (matching `benchmark/compare_*.mjs`).

## Run

```bash
cd examples/lusx-effect-ui
pnpm install
pnpm run dev
```

## Build & Typecheck

```bash
pnpm run typecheck
pnpm run build
pnpm run preview
```

## Patterns & Best Practices

- **Compose in `lusx`, project once:** Alias `import { attrs as sx } from "lusx-ts"` and pass every base, conditional, and override `StyleInput` into a single `.attrs(sx(base, cond && active, override))` call. Avoid chaining two `.attrs(sx(...))` calls on the same element—`@effect/ui`'s `ElementBuilder.attrs()` replaces `class` and `style` by attribute name rather than merging `lusx` slots, which drops unrelated classes or leaves stale `--x-*` inline variables behind.
- **Pipe headless parts, then apply styles:** Keep headless `p.part(...)` builders focused on semantics, ARIA/data attributes, and events, export overridable visual defaults as `Style` values, and compose at the call site: `h.button.pipe(disclosure.trigger).attrs(sx(disclosureTriggerStyle, override))`.
- **Keep compiler call sites direct:** Always write `style([...])` and `inlineAttrs([...])` directly from `"lusx-ts"` at the call site. Do not wrap `readonly Decl[]` in custom helper functions, otherwise the `lusx-ts` plugin cannot statically extract CSS or tree-shake `lusx-ts/s`.
- **Mixing with `.class()` / `.style()`:** Place extra hook classes (`.class("hook")`) *after* `.attrs(sx(...))`. If an element needs both dynamic `lusx` CSS variables and manual inline styles, call `resolve(...styles)` and combine `{ ...Object.fromEntries(vars), ...customStyle }` in a single `.style(...)` call.

