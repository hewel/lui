# Benchmark: `lusx` / `lusx-ts` vs Tailwind CSS v4.3.5

- **Timestamp:** 2026-12-08T10:41:23.669Z
- **Git Commit:** `7db6bd4`
- **Hardware / OS:** AMD Ryzen 9 7950X 16-Core Processor (32 cores), linux x64
- **Toolchains:** Node v26.13.0, Gleam 1.19.2
- **Packages:** `tailwindcss@4.3.5`, `@tailwindcss/vite@4.3.5`, `tailwind-merge@3.7.3`, `clsx@2.1.1`, `vite@8.4.1`, `rolldown@1.4.0`, `lightningcss@1.33.0`
- **Interactive Report:** [`lusx_vs_tailwind.html`](./lusx_vs_tailwind.html)

![Benchmark Overview](./charts/00_summary_overview.svg)

## Fairness & Methodology

1. **Version parity:** Tailwind CSS is pinned to `4.3.5`, matching the exact upstream theme snapshot (`packages/lusx/spec/upstream/tailwind-v4-theme.css`) used by `lusx`. Both Tailwind Vite and `lusx-ts` Vite run on Vite 8.4.1 with Lightning CSS minification and Vite 8 default targets (`chrome111`, `edge111`, `firefox114`, `safari16.4`, `ios16.4`).
2. **Preflight isolation:** `lusx` emits atomic utility CSS only (no CSS reset). Tailwind CSS is benchmarked both **without Preflight** (`tailwindcss/theme.css` + `tailwindcss/utilities.css`, strict apples-to-apples) and **with Preflight** (`@import "tailwindcss"`, out-of-the-box default).
3. **Two real-world workload modes:** `static` compares pure static styling (plain class strings vs `lusx-ts` `inlineProps` / Gleam `lusx.inline`, zero JS style runtime); `overridable` compares deterministic style overrides + dynamic width (`tailwind-merge` + inline `style` vs `lusx` `style`/`props`/`apply`).
4. **Gleam JS caveat:** `lusx-gleam (rolldown)` builds full Gleam `lui/html` `view.Node` trees (so its JS bundle includes `gleam_stdlib` + `lui/html` nodes, whereas TS variants return plain `{ className, style }` objects). CSS bytes are strictly apples-to-apples and verified byte-for-byte identical across `lusx-ts (vite)`, `lusx-ts (rolldown)`, and `lusx-gleam (rolldown)`.
5. **Computed-style parity gate:** Before browser timing, Playwright Chromium asserts identical `getComputedStyle` across `tailwind-v4 + twMerge`, `lusx-ts (vite)`, and `lusx-gleam (rolldown)` in base, dense-overridden (`px-2 py-1 pt-0 md:px-2 md:py-1 md:pt-0 rounded-md`), and `.dark` states.

## 1. Production Artifact Size (CSS + JS + Total)

![Production Artifact Size](./charts/01_artifact_size.svg)

### Mode: `static` (zero runtime merge)

#### 10 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 10.64 kB | 2.47 kB | 2.09 kB | 5.86 kB | 1.21 kB | 16.50 kB | 3.68 kB | 3.08 kB | baseline |
| tailwind-v4 (+ preflight) | 14.62 kB | 3.65 kB | 3.10 kB | 5.86 kB | 1.21 kB | 20.47 kB | 4.86 kB | 4.10 kB | +32.2% |
| lusx-ts (vite) | 6.77 kB | 2.32 kB | 2.02 kB | 6.59 kB | 1.78 kB | 13.36 kB | 4.10 kB | 3.50 kB | +11.5% |
| lusx-ts (rolldown) | 6.77 kB | 2.32 kB | 2.02 kB | 6.37 kB | 1.44 kB | 13.14 kB | 3.76 kB | 3.23 kB | +2.2% |
| lusx-gleam (rolldown) | 6.77 kB | 2.32 kB | 2.02 kB | 8.50 kB | 2.28 kB | 15.28 kB | 4.60 kB | 3.99 kB | +25.1% |

#### 100 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 12.41 kB | 2.71 kB | 2.27 kB | 51.41 kB | 3.24 kB | 63.82 kB | 5.94 kB | 4.75 kB | baseline |
| tailwind-v4 (+ preflight) | 16.39 kB | 3.90 kB | 3.31 kB | 51.41 kB | 3.24 kB | 67.80 kB | 7.13 kB | 5.79 kB | +20.1% |
| lusx-ts (vite) | 8.06 kB | 2.62 kB | 2.28 kB | 59.19 kB | 4.27 kB | 67.25 kB | 6.89 kB | 5.03 kB | +16.0% |
| lusx-ts (rolldown) | 8.06 kB | 2.62 kB | 2.28 kB | 62.66 kB | 3.91 kB | 70.72 kB | 6.53 kB | 4.84 kB | +9.9% |
| lusx-gleam (rolldown) | 8.06 kB | 2.62 kB | 2.28 kB | 61.73 kB | 4.95 kB | 69.79 kB | 7.57 kB | 5.59 kB | +27.4% |

#### 500 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 12.41 kB | 2.71 kB | 2.27 kB | 254.28 kB | 9.44 kB | 266.69 kB | 12.15 kB | 8.19 kB | baseline |
| tailwind-v4 (+ preflight) | 16.39 kB | 3.90 kB | 3.31 kB | 254.28 kB | 9.44 kB | 270.67 kB | 13.34 kB | 9.23 kB | +9.8% |
| lusx-ts (vite) | 8.06 kB | 2.62 kB | 2.28 kB | 293.37 kB | 13.78 kB | 301.43 kB | 16.40 kB | 7.53 kB | +35.0% |
| lusx-ts (rolldown) | 8.06 kB | 2.62 kB | 2.28 kB | 313.25 kB | 13.40 kB | 321.31 kB | 16.02 kB | 7.41 kB | +31.9% |
| lusx-gleam (rolldown) | 8.06 kB | 2.62 kB | 2.28 kB | 298.65 kB | 14.37 kB | 306.71 kB | 16.99 kB | 8.69 kB | +39.9% |

### Mode: `overridable` (deterministic overrides + dynamic width)

#### 10 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 10.71 kB | 2.49 kB | 2.11 kB | 35.24 kB | 10.16 kB | 45.95 kB | 12.65 kB | 10.95 kB | baseline |
| tailwind-v4 (+ preflight) | 14.68 kB | 3.67 kB | 3.12 kB | 35.24 kB | 10.16 kB | 49.93 kB | 13.83 kB | 11.96 kB | +9.4% |
| lusx-ts (vite) | 6.83 kB | 2.35 kB | 2.05 kB | 13.47 kB | 3.12 kB | 20.30 kB | 5.48 kB | 4.63 kB | -56.7% |
| lusx-ts (rolldown) | 6.83 kB | 2.35 kB | 2.05 kB | 13.47 kB | 2.87 kB | 20.30 kB | 5.22 kB | 4.40 kB | -58.7% |
| lusx-gleam (rolldown) | 6.83 kB | 2.35 kB | 2.05 kB | 16.44 kB | 3.69 kB | 23.27 kB | 6.04 kB | 5.17 kB | -52.2% |

#### 100 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 12.48 kB | 2.72 kB | 2.29 kB | 87.90 kB | 13.94 kB | 100.38 kB | 16.67 kB | 13.16 kB | baseline |
| tailwind-v4 (+ preflight) | 16.45 kB | 3.92 kB | 3.33 kB | 87.90 kB | 13.94 kB | 104.36 kB | 17.86 kB | 14.20 kB | +7.1% |
| lusx-ts (vite) | 8.12 kB | 2.65 kB | 2.31 kB | 114.66 kB | 7.87 kB | 122.78 kB | 10.52 kB | 7.39 kB | -36.9% |
| lusx-ts (rolldown) | 8.12 kB | 2.65 kB | 2.31 kB | 119.93 kB | 7.70 kB | 128.05 kB | 10.35 kB | 7.17 kB | -37.9% |
| lusx-gleam (rolldown) | 8.12 kB | 2.65 kB | 2.31 kB | 124.90 kB | 8.71 kB | 133.02 kB | 11.37 kB | 7.97 kB | -31.8% |

#### 500 Components

| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 (no preflight) | 12.48 kB | 2.72 kB | 2.29 kB | 322.02 kB | 29.05 kB | 334.50 kB | 31.78 kB | 18.69 kB | baseline |
| tailwind-v4 (+ preflight) | 16.45 kB | 3.92 kB | 3.33 kB | 322.02 kB | 29.05 kB | 338.48 kB | 32.97 kB | 19.74 kB | +3.7% |
| lusx-ts (vite) | 8.12 kB | 2.65 kB | 2.31 kB | 564.46 kB | 27.48 kB | 572.58 kB | 30.13 kB | 13.96 kB | -5.2% |
| lusx-ts (rolldown) | 8.12 kB | 2.65 kB | 2.31 kB | 593.18 kB | 27.72 kB | 601.29 kB | 30.37 kB | 13.77 kB | -4.4% |
| lusx-gleam (rolldown) | 8.12 kB | 2.65 kB | 2.31 kB | 607.13 kB | 28.95 kB | 615.25 kB | 31.60 kB | 15.33 kB | -0.5% |

## 2. Build & Dev HMR Performance (Median of 5 Rounds)

![Build and HMR Performance](./charts/02_build_and_hmr.svg)

### Cold Production Build Time

| Scale | Mode | TW4 (no preflight) | TW4 (+ preflight) | `lusx-ts` (Vite) | `lusx-ts` (Rolldown) | `lusx-gleam` (`gleam` + Rolldown) |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: |
| 10 | `static` | 21.49 ms | 17.27 ms | 16.08 ms | 8.77 ms | 128.86 ms (36.16 ms + 90.13 ms) |
| 10 | `overridable` | 16.71 ms | 16.96 ms | 17.30 ms | 9.50 ms | 130.61 ms (38.25 ms + 92.17 ms) |
| 100 | `static` | 18.46 ms | 19.21 ms | 58.73 ms | 51.82 ms | 219.50 ms (76.16 ms + 144.07 ms) |
| 100 | `overridable` | 21.29 ms | 21.76 ms | 72.69 ms | 59.94 ms | 239.52 ms (85.75 ms + 154.51 ms) |
| 500 | `static` | 33.63 ms | 33.54 ms | 258.56 ms | 241.34 ms | 608.71 ms (246.80 ms + 362.75 ms) |
| 500 | `overridable` | 43.15 ms | 39.14 ms | 316.08 ms | 287.62 ms | 702.26 ms (298.55 ms + 405.09 ms) |

### Vite 8 Dev HMR Latency (`overridable` Mode)

| Scale | Scenario | Tailwind v4 Notify | Tailwind v4 Full Transform | `lusx-ts` Notify | `lusx-ts` Full Transform | Ratio (`lusx-ts` / TW4) |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: |
| 10 | Edit 1 component style | 0.17 ms | 4.15 ms | 0.11 ms | 2.51 ms | 0.60x |
| 10 | Edit shared folded token (fan-out=10) | 0.15 ms | 3.46 ms | 0.20 ms | 19.42 ms | 5.61x |
| 100 | Edit 1 component style | 0.16 ms | 4.18 ms | 0.10 ms | 2.42 ms | 0.58x |
| 100 | Edit shared folded token (fan-out=100) | 0.23 ms | 3.85 ms | 0.43 ms | 174.61 ms | 45.35x |
| 500 | Edit 1 component style | 0.14 ms | 8.02 ms | 0.13 ms | 3.08 ms | 0.38x |
| 500 | Edit shared folded token (fan-out=500) | 0.55 ms | 6.99 ms | 1.45 ms | 1006.10 ms | 143.93x |

> **Note on shared-token HMR:** In `lusx-ts`, editing a compile-time-folded `tokens.ts` constant invalidates and re-extracts all `N` importing components so their static atomic hashes stay exact. Switching shared theme tokens to CSS custom properties (`colorVar("--brand")` + `s.setColor(...)`) eliminates fan-out re-extraction altogether.

## 3. Runtime Style Composition Performance (Node v26.13.0, Median of 7 Rounds)

![Runtime Style Composition](./charts/03_runtime_composition.svg)

| Scenario | Implementation | ns / op | Throughput | Deterministic Override? |
| :--- | :--- | ---: | ---: | :---: |
| `overrideWarmCache` | lusx-ts props(base, override) | 2310.7 ns | 432.8k ops/s | Yes |
| `overrideWarmCache` | tailwind-merge (warm LRU cache) | 73.5 ns | 13.61M ops/s | Yes |
| `overrideWarmCache` | clsx (no conflict resolution) | 13.1 ns | 76.38M ops/s | No |
| `overrideColdCache` | lusx-ts props(base, override) | 2154.0 ns | 464.3k ops/s | Yes |
| `overrideColdCache` | tailwind-merge (cold LRU cache) | 11257.4 ns | 88.8k ops/s | Yes |
| `overrideColdCache` | clsx (no conflict resolution) | 20.3 ns | 49.28M ops/s | No |
| `dynamicAndOverrideWarm` | lusx-ts props(base, override, style([s.wPx(w)])) | 2552.1 ns | 391.8k ops/s | Yes |
| `dynamicAndOverrideWarm` | tailwind-merge (warm) + inline style | 78.8 ns | 12.68M ops/s | Yes |
| `dynamicAndOverrideWarm` | clsx + inline style (no conflict resolution) | 13.5 ns | 73.88M ops/s | No |
| `dynamicAndOverrideCold` | lusx-ts props(base, override, style([s.wPx(w)])) | 2508.6 ns | 398.6k ops/s | Yes |
| `dynamicAndOverrideCold` | tailwind-merge (cold) + inline style | 10977.0 ns | 91.1k ops/s | Yes |
| `unsetTombstone` | lusx-ts props(base, unsetStyle) | 2018.8 ns | 495.3k ops/s | Yes |

## 4. Browser Rendering & Style Recalc (Playwright Chromium, 1000 Cards / 2000 Styled Nodes, Median of 5 Rotating Rounds)

![Browser Rendering and Style Recalc](./charts/04_browser_rendering.svg)

- **Computed-style parity verified:** `true` (base, dense override, and `.dark` states match bit-for-bit across `tailwind-v4 + twMerge`, `lusx-ts (vite)`, and `lusx-gleam (rolldown)`).

| Variant | Mount 1k | Override + Resize 1k | Dark Mode Toggle | Clear 1k | JS Heap | DOM `class` Bytes | CSS Style Rules |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tailwind-v4 + twMerge | 22.50 ms | 36.00 ms | 29.50 ms | 22.30 ms | 1.47 MiB | 325.31 kB | 144 |
| tailwind-v4 + clsx (no dedup) | 22.80 ms | 35.20 ms | 30.50 ms | 22.80 ms | 0.98 MiB | 325.31 kB | 144 |
| lusx-ts (vite) | 24.60 ms | 26.80 ms | 28.70 ms | 32.40 ms | 1.01 MiB | 450.86 kB | 191 |
| lusx-gleam (rolldown) | 24.80 ms | 25.40 ms | 17.60 ms | 32.40 ms | 1.03 MiB | 450.86 kB | 191 |
