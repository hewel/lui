# `lusx` Tailwind CSS v4 Migration Guide (`tailwind-v1` → `tailwindcss@4.3.5`)

`lusx` now syncs its design tokens directly from the pinned official Tailwind CSS v4 `@theme` snapshot (`tailwindcss@4.3.5`).

## Pinned Upstream Snapshot

- **Package:** `tailwindcss`
- **Version:** `4.3.5`
- **Source:** `npm:tailwindcss@4.3.5/theme.css` (`packages/lusx/spec/upstream/tailwind-v4-theme.css`)
- **License:** `MIT`
- **SHA-256:** `443d7af364200f8ec8352dc78e39485a118a1840d498c97967bf0ae402b39167`
- **Metadata:** `packages/lusx/spec/upstream/tailwind-v4-theme.meta.json`
- **Sync / Drift Commands:**
  - `pnpm --filter lusx run sync:tw4` (sync `spec/tailwind-tokens.json` from pinned upstream `@theme`)
  - `pnpm --filter lusx run check:tw4` (verify upstream SHA-256 and zero token drift)
  - `pnpm --filter lusx run gen:catalog` (regenerate Gleam modules from `spec/lusx-catalog.json` + `spec/tailwind-tokens.json`)
  - `pnpm --filter lusx run check:catalog` (verify `c.gleam`, `s.gleam`, `internal/catalog.gleam`, and `internal/meta.gleam` match specs)
- **Example App:** See [`examples/lusx/`](../examples/lusx/) for a live browser showcase using the migrated Tailwind v4 tokens.

---

## Summary of Breaking Changes vs V1

1. **Colors (`lusx/c`):**
   - All 77 palette constants (`slate`, `gray`, `zinc`, `blue`, `emerald`, `amber`, `red`, shades `50..950`) migrated from V1 sRGB hex (`#18181b`, `#2563eb`, ...) to Tailwind v4 `oklch(...)` values from `--color-*` (including achromatic `oklch(98.5% 0 none)` for `zinc_50`).
   - `c.white` changed `#ffffff` → `#fff`, and `c.black` changed `#000000` → `#000`.
   - `c.alpha(c.<color>, pct)` emits `color-mix(in oklab, oklch(...) <pct>%, transparent)` for migrated palette colors, `#fff` / `#000` for `c.white` / `c.black`, and unchanged V1 values for `c.transparent` / `c.current`.
   - All color declaration class hashes (`x...`) for migrated palette colors and `white`/`black` changed because canonical CSS values changed.
   - Non-`@theme` keywords `c.transparent` (`"transparent"`) and `c.current` (`"currentColor"`) are preserved unchanged and retain their V1 class hashes.

2. **Breakpoints (`lusx/s`, `lusx/internal/meta` & `lusx/internal/catalog`):**
   - Media queries changed from `px` (`640px`, `768px`, `1024px`, `1280px`, `1536px`) to `rem` (`40rem`, `48rem`, `64rem`, `80rem`, `96rem`).
   - **Breakpoint-header-only change:** `condition_key` uses logical names (`sm`, `md`, `lg`, `xl`, `xl2`), so rules whose declaration values did not change (e.g. `s.md([s.p(8)])`) retain their class hash while their `@media (min-width: ...)` header changes from `px` to `rem`.

3. **Border Radius (`lusx/s`):**
   - `s.rounded_sm` changed `0.125rem` → `0.25rem` (in Tailwind v4, `--radius-xs` is `0.125rem` and `--radius-sm` is `0.25rem`), changing its emitted CSS and class hashes.
   - `s.rounded` explicitly maps to `--radius-sm` (`0.25rem`), matching V1 `0.25rem`.
   - `s.rounded_md`, `s.rounded_lg`, `s.rounded_xl`, `s.rounded_2xl`, `s.rounded_none` (`"0"`), and `s.rounded_full` (`"9999px"`) are unchanged.

4. **Typography Line-Heights (`lusx/s` `text_xs`..`text_3xl`):**
   - `font-size` values (`0.75rem`..`1.875rem`) are unchanged.
   - `line-height` values changed from fixed `rem` lengths (`1rem`..`2.25rem`) to unitless Tailwind v4 `calc(...)` ratios (`calc(1 / 0.75)`..`calc(2.25 / 1.875)`), changing `line_height` class hashes.

5. **Shadows (`lusx/s`):**
   - `s.shadow_sm` changed from `0 1px 2px 0 rgb(0 0 0 / 0.05)` (which became `--shadow-xs` in Tailwind v4) to `--shadow-sm`: `0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)`.
   - `s.shadow` explicitly maps to `--shadow-sm` (`0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)`), matching V1 `s.shadow`.
   - `s.shadow_none` (`"none"`), `s.shadow_md`, `s.shadow_lg`, and `s.shadow_xl` are unchanged.

6. **Unchanged & Non-`@theme` Structural Literals:**
   - `leading_none` (`"1"`), `leading_tight` (`"1.25"`), `leading_normal` (`"1.5"`), `leading_relaxed` (`"1.625"`).
   - `font_normal` (`"400"`), `font_medium` (`"500"`), `font_semibold` (`"600"`), `font_bold` (`"700"`).
   - `tracking_tight` (`"-0.025em"`), `tracking_normal` (`"0em"`), `tracking_wide` (`"0.025em"`).
   - `max_w_md` (`"28rem"`), `max_w_lg` (`"32rem"`), `max_w_xl` (`"36rem"`), `max_w_full` (`"100%"`, structural literal).
   - `transition` / `transition_colors` timing (`cubic-bezier(0.4, 0, 0.2, 1)`), duration (`150ms`), and structural property lists (`default_props`, `color_props`).

---

## Complete Per-Token Old (V1) → New (`tailwindcss@4.3.5`) Table

### 1. Color Keywords (`lusx/c`)

| Symbol | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `c.transparent` | `transparent` | `transparent` | Unchanged (structural literal) |
| `c.current` | `currentColor` | `currentColor` | Unchanged (structural literal) |
| `c.white` | `#ffffff` | `#fff` | Value & class hash changed (`--color-white`) |
| `c.black` | `#000000` | `#000` | Value & class hash changed (`--color-black`) |

### 2. Color Palettes (`lusx/c`)

All 77 palette tokens changed value (`hex` → `oklch(...)`) and class hash:

| Symbol | Old (V1) | New (v4.3.5) |
| :--- | :--- | :--- |
| `c.slate_50` | `#f8fafc` | `oklch(98.4% 0.003 247.858)` |
| `c.slate_100` | `#f1f5f9` | `oklch(96.8% 0.007 247.896)` |
| `c.slate_200` | `#e2e8f0` | `oklch(92.9% 0.013 255.508)` |
| `c.slate_300` | `#cbd5e1` | `oklch(86.9% 0.022 252.894)` |
| `c.slate_400` | `#94a3b8` | `oklch(70.4% 0.04 256.788)` |
| `c.slate_500` | `#64748b` | `oklch(55.4% 0.046 257.417)` |
| `c.slate_600` | `#475569` | `oklch(44.6% 0.043 257.281)` |
| `c.slate_700` | `#334155` | `oklch(37.2% 0.044 257.287)` |
| `c.slate_800` | `#1e293b` | `oklch(27.9% 0.041 260.031)` |
| `c.slate_900` | `#0f172a` | `oklch(20.8% 0.042 265.755)` |
| `c.slate_950` | `#020617` | `oklch(12.9% 0.042 264.695)` |
| `c.gray_50` | `#f9fafb` | `oklch(98.5% 0.002 247.839)` |
| `c.gray_100` | `#f3f4f6` | `oklch(96.7% 0.003 264.542)` |
| `c.gray_200` | `#e5e7eb` | `oklch(92.8% 0.006 264.531)` |
| `c.gray_300` | `#d1d5db` | `oklch(87.2% 0.01 258.338)` |
| `c.gray_400` | `#9ca3af` | `oklch(70.7% 0.022 261.325)` |
| `c.gray_500` | `#6b7280` | `oklch(55.1% 0.027 264.364)` |
| `c.gray_600` | `#4b5563` | `oklch(44.6% 0.03 256.802)` |
| `c.gray_700` | `#374151` | `oklch(37.3% 0.034 259.733)` |
| `c.gray_800` | `#1f2937` | `oklch(27.8% 0.033 256.848)` |
| `c.gray_900` | `#111827` | `oklch(21% 0.034 264.665)` |
| `c.gray_950` | `#030712` | `oklch(13% 0.028 261.692)` |
| `c.zinc_50` | `#fafafa` | `oklch(98.5% 0 none)` |
| `c.zinc_100` | `#f4f4f5` | `oklch(96.7% 0.001 286.375)` |
| `c.zinc_200` | `#e4e4e7` | `oklch(92% 0.004 286.32)` |
| `c.zinc_300` | `#d4d4d8` | `oklch(87.1% 0.006 286.286)` |
| `c.zinc_400` | `#a1a1aa` | `oklch(70.5% 0.015 286.067)` |
| `c.zinc_500` | `#71717a` | `oklch(55.2% 0.016 285.938)` |
| `c.zinc_600` | `#52525b` | `oklch(44.2% 0.017 285.786)` |
| `c.zinc_700` | `#3f3f46` | `oklch(37% 0.013 285.805)` |
| `c.zinc_800` | `#27272a` | `oklch(27.4% 0.006 286.033)` |
| `c.zinc_900` | `#18181b` | `oklch(21% 0.006 285.885)` |
| `c.zinc_950` | `#09090b` | `oklch(14.1% 0.005 285.823)` |
| `c.blue_50` | `#eff6ff` | `oklch(97% 0.014 254.604)` |
| `c.blue_100` | `#dbeafe` | `oklch(93.2% 0.032 255.585)` |
| `c.blue_200` | `#bfdbfe` | `oklch(88.2% 0.059 254.128)` |
| `c.blue_300` | `#93c5fd` | `oklch(80.9% 0.105 251.813)` |
| `c.blue_400` | `#60a5fa` | `oklch(70.7% 0.165 254.624)` |
| `c.blue_500` | `#3b82f6` | `oklch(62.3% 0.214 259.815)` |
| `c.blue_600` | `#2563eb` | `oklch(54.6% 0.245 262.881)` |
| `c.blue_700` | `#1d4ed8` | `oklch(48.8% 0.243 264.376)` |
| `c.blue_800` | `#1e40af` | `oklch(42.4% 0.199 265.638)` |
| `c.blue_900` | `#1e3a8a` | `oklch(37.9% 0.146 265.522)` |
| `c.blue_950` | `#172554` | `oklch(28.2% 0.091 267.935)` |
| `c.emerald_50` | `#ecfdf5` | `oklch(97.9% 0.021 166.113)` |
| `c.emerald_100` | `#d1fae5` | `oklch(95% 0.052 163.051)` |
| `c.emerald_200` | `#a7f3d0` | `oklch(90.5% 0.093 164.15)` |
| `c.emerald_300` | `#6ee7b7` | `oklch(84.5% 0.143 164.978)` |
| `c.emerald_400` | `#34d399` | `oklch(76.5% 0.177 163.223)` |
| `c.emerald_500` | `#10b981` | `oklch(69.6% 0.17 162.48)` |
| `c.emerald_600` | `#059669` | `oklch(59.6% 0.145 163.225)` |
| `c.emerald_700` | `#047857` | `oklch(50.8% 0.118 165.612)` |
| `c.emerald_800` | `#065f46` | `oklch(43.2% 0.095 166.913)` |
| `c.emerald_900` | `#064e3b` | `oklch(37.8% 0.077 168.94)` |
| `c.emerald_950` | `#022c22` | `oklch(26.2% 0.051 172.552)` |
| `c.amber_50` | `#fffbeb` | `oklch(98.7% 0.022 95.277)` |
| `c.amber_100` | `#fef3c7` | `oklch(96.2% 0.059 95.617)` |
| `c.amber_200` | `#fde68a` | `oklch(92.4% 0.12 95.746)` |
| `c.amber_300` | `#fcd34d` | `oklch(87.9% 0.169 91.605)` |
| `c.amber_400` | `#fbbf24` | `oklch(82.8% 0.189 84.429)` |
| `c.amber_500` | `#f59e0b` | `oklch(76.9% 0.188 70.08)` |
| `c.amber_600` | `#d97706` | `oklch(66.6% 0.179 58.318)` |
| `c.amber_700` | `#b45309` | `oklch(55.5% 0.163 48.998)` |
| `c.amber_800` | `#92400e` | `oklch(47.3% 0.137 46.201)` |
| `c.amber_900` | `#78350f` | `oklch(41.4% 0.112 45.904)` |
| `c.amber_950` | `#451a03` | `oklch(27.9% 0.077 45.635)` |
| `c.red_50` | `#fef2f2` | `oklch(97.1% 0.013 17.38)` |
| `c.red_100` | `#fee2e2` | `oklch(93.6% 0.032 17.717)` |
| `c.red_200` | `#fecaca` | `oklch(88.5% 0.062 18.334)` |
| `c.red_300` | `#fca5a5` | `oklch(80.8% 0.114 19.571)` |
| `c.red_400` | `#f87171` | `oklch(70.4% 0.191 22.216)` |
| `c.red_500` | `#ef4444` | `oklch(63.7% 0.237 25.331)` |
| `c.red_600` | `#dc2626` | `oklch(57.7% 0.245 27.325)` |
| `c.red_700` | `#b91c1c` | `oklch(50.5% 0.213 27.518)` |
| `c.red_800` | `#991b1b` | `oklch(44.4% 0.177 26.899)` |
| `c.red_900` | `#7f1d1d` | `oklch(39.6% 0.141 25.723)` |
| `c.red_950` | `#450a0a` | `oklch(25.8% 0.092 26.042)` |

### 3. Breakpoints (`lusx/s`, `lusx/internal/meta` & `lusx/internal/catalog`)

| Symbol | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `s.sm` | `@media (min-width: 640px)` | `@media (min-width: 40rem)` | Breakpoint header only |
| `s.md` | `@media (min-width: 768px)` | `@media (min-width: 48rem)` | Breakpoint header only |
| `s.lg` | `@media (min-width: 1024px)` | `@media (min-width: 64rem)` | Breakpoint header only |
| `s.xl` | `@media (min-width: 1280px)` | `@media (min-width: 80rem)` | Breakpoint header only |
| `s.xl2` | `@media (min-width: 1536px)` | `@media (min-width: 96rem)` | Breakpoint header only |

### 4. Border Radius (`lusx/s`)

| Symbol | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `s.rounded_none` | `0` | `0` | Unchanged (structural literal) |
| `s.rounded_sm` | `0.125rem` | `0.25rem` | Value & class hashes changed (`--radius-sm`) |
| `s.rounded` | `0.25rem` | `0.25rem` | Unchanged (mapped to `--radius-sm`) |
| `s.rounded_md` | `0.375rem` | `0.375rem` | Unchanged |
| `s.rounded_lg` | `0.5rem` | `0.5rem` | Unchanged |
| `s.rounded_xl` | `0.75rem` | `0.75rem` | Unchanged |
| `s.rounded_2xl` | `1rem` | `1rem` | Unchanged |
| `s.rounded_full` | `9999px` | `9999px` | Unchanged (structural literal) |

### 5. Shadows (`lusx/s`)

| Symbol | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `s.shadow_none` | `none` | `none` | Unchanged (structural literal) |
| `s.shadow_sm` | `0 1px 2px 0 rgb(0 0 0 / 0.05)` | `0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)` | Value & class hash changed (`--shadow-sm`) |
| `s.shadow` | `0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)` | `0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)` | Unchanged (mapped to `--shadow-sm`) |
| `s.shadow_md` | `0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)` | `0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)` | Unchanged |
| `s.shadow_lg` | `0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)` | `0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)` | Unchanged |
| `s.shadow_xl` | `0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)` | `0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)` | Unchanged |

### 6. Text Sizes (`lusx/s` `text_*`)

| Symbol & Property | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `s.text_xs` (`font-size`) | `0.75rem` | `0.75rem` | Unchanged |
| `s.text_xs` (`line-height`) | `1rem` | `calc(1 / 0.75)` | Value & class hash changed |
| `s.text_sm` (`font-size`) | `0.875rem` | `0.875rem` | Unchanged |
| `s.text_sm` (`line-height`) | `1.25rem` | `calc(1.25 / 0.875)` | Value & class hash changed |
| `s.text_base` (`font-size`) | `1rem` | `1rem` | Unchanged |
| `s.text_base` (`line-height`) | `1.5rem` | `calc(1.5 / 1)` | Value & class hash changed |
| `s.text_lg` (`font-size`) | `1.125rem` | `1.125rem` | Unchanged |
| `s.text_lg` (`line-height`) | `1.75rem` | `calc(1.75 / 1.125)` | Value & class hash changed |
| `s.text_xl` (`font-size`) | `1.25rem` | `1.25rem` | Unchanged |
| `s.text_xl` (`line-height`) | `1.75rem` | `calc(1.75 / 1.25)` | Value & class hash changed |
| `s.text_2xl` (`font-size`) | `1.5rem` | `1.5rem` | Unchanged |
| `s.text_2xl` (`line-height`) | `2rem` | `calc(2 / 1.5)` | Value & class hash changed |
| `s.text_3xl` (`font-size`) | `1.875rem` | `1.875rem` | Unchanged |
| `s.text_3xl` (`line-height`) | `2.25rem` | `calc(2.25 / 1.875)` | Value & class hash changed |

### 7. Leading, Font Weights, Tracking, Max Widths, Transitions (`lusx/s`)

| Symbol / Token | Old (V1) | New (v4.3.5) | Change Type |
| :--- | :--- | :--- | :--- |
| `s.leading_none` | `1` | `1` | Unchanged (structural literal) |
| `s.leading_tight` | `1.25` | `1.25` | Unchanged |
| `s.leading_normal` | `1.5` | `1.5` | Unchanged |
| `s.leading_relaxed` | `1.625` | `1.625` | Unchanged |
| `s.font_normal` | `400` | `400` | Unchanged |
| `s.font_medium` | `500` | `500` | Unchanged |
| `s.font_semibold` | `600` | `600` | Unchanged |
| `s.font_bold` | `700` | `700` | Unchanged |
| `s.tracking_tight` | `-0.025em` | `-0.025em` | Unchanged |
| `s.tracking_normal` | `0em` | `0em` | Unchanged |
| `s.tracking_wide` | `0.025em` | `0.025em` | Unchanged |
| `s.max_w_md` | `28rem` | `28rem` | Unchanged |
| `s.max_w_lg` | `32rem` | `32rem` | Unchanged |
| `s.max_w_xl` | `36rem` | `36rem` | Unchanged |
| `s.max_w_full` | `100%` | `100%` | Unchanged (structural literal) |
| `transitions.ease` | `cubic-bezier(0.4, 0, 0.2, 1)` | `cubic-bezier(0.4, 0, 0.2, 1)` | Unchanged |
| `transitions.duration` | `150ms` | `150ms` | Unchanged |
| `transitions.default_props` | `color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter` | `color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter` | Unchanged (structural literal) |
| `transitions.color_props` | `color, background-color, border-color, text-decoration-color, fill, stroke` | `color, background-color, border-color, text-decoration-color, fill, stroke` | Unchanged (structural literal) |
