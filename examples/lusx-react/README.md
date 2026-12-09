# `lusx-ts` + React Example

Interactive React + Vite 8 example demonstrating compile-time atomic CSS with `lusx-ts` (`props()`, `inlineProps()`, `style()`, `merge()`, `resolve()`, typed CSS custom property tokens, dynamic `var(--x-*)` atoms, and `aria-expanded` / `data-state` selectors).

## Prerequisites

Build `packages/lusx-ts` once from the repository root:

```bash
pnpm --filter lusx-ts run build
```

## Run

```bash
cd examples/lusx-react
pnpm install
pnpm run dev
```

## Build & Typecheck

```bash
pnpm run typecheck
pnpm run build
pnpm run preview
```
