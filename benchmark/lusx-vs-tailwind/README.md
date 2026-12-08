# `lusx` / `lusx-ts` vs Tailwind CSS v4.3.5 Benchmark

Isolated, reproducible benchmark suite comparing **Tailwind CSS v4.3.5** (`@tailwindcss/vite`, `tailwind-merge`, `clsx`) against **`lusx-ts`** (TypeScript + Vite 8 / Rolldown + Lightning CSS) and **`lusx`** (Gleam + Rolldown + Lightning CSS).

This directory has its own `package.json` and `pnpm-workspace.yaml` so benchmark dependencies never touch root `lui`, `packages/lusx`, or `packages/lusx-ts`.

## Setup

```sh
pnpm --filter lusx-ts run build
pnpm --dir benchmark/lusx-vs-tailwind install
```

## Run

```sh
# Full suite (build/HMR/size + runtime + Chromium browser), writes benchmark/results/lusx_vs_tailwind.{json,md}
pnpm --dir benchmark/lusx-vs-tailwind run bench

# Individual sub-suites
pnpm --dir benchmark/lusx-vs-tailwind run bench:build
pnpm --dir benchmark/lusx-vs-tailwind run bench:runtime
pnpm --dir benchmark/lusx-vs-tailwind run bench:browser
```

## Dimensions Measured

1. **Production Artifact Size** (`bench_build_size.mjs`): CSS, JS, and Total (`raw`, `gzip -9`, `brotli -11`) across `10` / `100` / `500` components in both `static` (zero runtime merge) and `overridable` (deterministic overrides + dynamic width) modes, reporting Tailwind v4 both without Preflight and with Preflight.
2. **Cold Build & Vite 8 Dev HMR** (`bench_build_size.mjs`): Cold Vite 8 / Rolldown / Gleam+Rolldown builds plus single-component and shared-token fan-out HMR latency.
3. **Runtime Style Composition** (`bench_runtime.mjs`): Compiled `lusx-ts` `props()` vs `tailwind-merge` (both warm 20-variant LRU cache and cold 1,000-variant rotating workload) vs `clsx` (non-deduplicating baseline).
4. **Browser Render & Style Recalc** (`bench_browser.mjs`): Playwright Chromium 1,000-card mount, override+resize update, `.dark` toggle, JS heap, DOM `class` attribute bytes, and recursive CSS rule count — gated by strict `getComputedStyle` parity assertions.
