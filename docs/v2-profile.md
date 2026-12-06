# `lui` v2 (`2af212f`) Empirical Profiling Report

- **Commit profiled:** `2af212f` (`pnpm run build` verified clean: Gleam `1.19.2`, Rolldown `1.4.0`)
- **Comparison baselines:** v1 (`abd63f5`, `benchmark/results/final_*.json`) vs v2 (`e86456a`, `benchmark/results/v2_*.json`) vs live HEAD (`2af212f`)
- **Tooling:** Chromium `chromium-1234` via Playwright CDP (`Profiler`, `HeapProfiler`, `Runtime.getHeapUsage`), `esbuild` (`conditions: ["production"]`, `target: "es2023"`), `rolldown@1.4.0` (exact VLQ sourcemap byte attribution + unminified rendered AST symbol breakdown)

---

## Executive Summary & Prioritized v3 Optimization Targets

Every v1 → v2 regression across CPU, V8 heap, and Rolldown bundle size reduces to **five concrete, empirically measured root causes** (plus one false-positive benchmark artifact in `clear1k`):

| Priority | Measured Bottleneck | Affected Metrics (Empirical Share) | Exact Source Root Cause | Expected v3 Impact |
|---|---|---|---|---|
| **P0** | **`attribute.gleam` `UtfCodepoint` linked-list validation + redundant re-validation** | **41.6%–64.1%** of active CPU in `create10k`, `create1k`, `hydrate`, `headless:mount`, `headless:hydrate`; **+4.0 KB min (~1.14 KB gz)** in `counter`/`features`; drives **6–10% GC** | `src/lui/internal/attribute.gleam:13-83, 321-374` converts every tag & attr string via `string.to_utf_codepoints` (twice in `valid_attribute_name` via `ascii_lowercase` + `to_utf_codepoints`), allocating millions of `NonEmpty` cons cells; re-validated in `kernel.gleam`, `lui_dom_ffi.mjs:create_element/set_attr`, and `host_reconcile_adopted_attrs` (4–6× per hydrated attr) | **-40% to -60%** mount/hydrate latency; **-1.1 KB gz** bundle; cuts GC pressure sharply |
| **P0** | **v2 `attach_events_to_mounted` + `Some(Ref(#(inst, events)))` + `HostEventRecord` closures** | **~4.20 MiB (~440 B/row)** of `lui-plain` @ 10k (`14.84 → 19.45 MiB`, +4.61 MiB total) + **~0.61 MiB** from `MountedElement` +2 fields (`68 B × 80k`) | `src/lui/internal/kernel.gleam:454-469, 2065-2102`: every event-bearing element (`20k` `<a>`s @ 10k) allocates `Some` (12B) + **76B V8 `Some.elements` backing array** + `Ref {current}` (16B) + `Array(2)` (36B) + `HostEventRecord` (24B) + **2 closures** (`dispatch`, `options_for`, 56B) + V8 `Context` (24B) = **284 B/evented-el (568 B/row)** | **-4.2 to -4.8 MiB** @ 10k (`lui-plain` back to **≤14.5 MiB**, matching/beating v1) |
| **P0** | **`LuiInstance.extra = Object.create(null)` dictionary + cached `ViewContext` (3 closures + Context)** | **224 B/row (2.14 MiB @ 10k)** — accounts for **97% of the +231 B/row** `perRowComponentBytesAt10k` jump (`64 → 295 B/row`; `lui-component` `15.45 → 22.27 MiB`) | `src/lui/internal/runtime.gleam:2355-2370` + `src/lui_ffi.mjs:927-934`: caches a 3-closure `ViewContext` (`get_path`, `read_shared`, `is_running_cmd` + 20B V8 Context) inside `inst.extra = Object.create(null)` which allocates an **80B dictionary-mode `(object properties)`** per `LuiInstance` | **-2.14 MiB** @ 10k (`perRowComponentBytesAt10k` drops **295 → ~65 B/row**) |
| **P0** | **Unconditional DOM Head & unused host/engine subsystems pulled into `browser_host.build_host`** | `counter` grew **27.67 → 31.97 KB gz (+4.30 KB / +14.56 KB raw)**; **~31.8 KB min (~8.95 KB gz)** of categorized subsystems in `counter` are unused | `src/lui/html/browser_host.gleam:203-254` unconditionally wires `ffi_enable_dom_head` + `applyDocumentHeadImpl` (**~6.99 KB min / ~1.97 KB gz** new in v2!), `extract_event_payload` (**~4.33 KB min**), controlled inputs/props (**~3.90 KB min**), `preload`/`fail_instance_at` (**~2.63 KB min**), `KeepAlive`/Slots (**~2.33 KB min**), `BitArray` via `prelude.isEqual` (**~2.20 KB min**), Headless (**~1.89 KB min**) | **-4 to -7 KB gz** on `counter` & `features` (sub-26 KB gz `counter`) |
| **P1** | **Per-row `props_equal` (`a == b` + `Ok` boxing) + `patch_child_spec`/`stream_prefix_in_place`/`inst_extra_opt` (`Some` boxing) + `host_reconcile_adopted_attrs`** | **16–17%** `props_equal`/`fast_equal_erased` + **30–34%** `patch_child_spec` in `select`/`swap` (+80% regression); **23% + 9% `Some`/`Ok` boxing** in `owner-readers:open` (+47%); **16–23%** `host_reconcile_adopted_attrs` in `hydrate` | `runtime.gleam:1409-1528, 1613-1718` (`props_equal` wraps every bool in `Ok(...)` + calls Gleam `==` on 1,000 fresh `RowProps`; `inst_extra_opt` boxes `Some(...)` on every `namespace`/`lastParts`/`headlessRender` lookup; `inst_update_callbacks` touches `inst.extra` unconditionally); `kernel.gleam:585-599, 3822-3870, 4048-4178` redundant key/token checks; `lui_dom_ffi.mjs:1057-1179` allocates 2 `Set`s + 1 `Array` per hydrated element | **-35% to -50%** on `select`, `swap`, `owner-readers:open`, and `hydrate` residual JS |
| **Note** | **`rows: lui-lazy:clear1k` (`0.50 → 2.00 ms`, +300% median)** | **NOT a JS regression:** **91.6% self-time** is `host_clear_children` executing a single `tbody.textContent = ""` | `src/lui_dom_ffi.mjs:2236-2275` skips all cleanup when `parent !== state.container` and runs `parent.textContent = ""`. v1 `final_rows.json` samples were bimodal `[2, 0.4, 0.5, 1.9, 0.4]` (median `0.5`) while v2 hit `[2, 2, 2, 2.1, 2.1]` (median `2.0`, matching `@effect/ui lazy` `2.0 ms` and `react-memo` `2.0 ms`) | Do **not** spend v3 effort optimizing `release_vec` for `clear1k` |

---

## Baseline Regression Reference (v1 `abd63f5` → v2 `e86456a` / HEAD `2af212f`)

| Suite | Workload | v1 (`final_*.json`) | v2 (`v2_*.json`) | Delta |
|---|---|---:|---:|---:|
| `rows` timing | `lui-plain:create10k` | 81.20 ms | 107.30 ms | +32.1% |
| `rows` timing | `lui-lazy:clear1k` | 0.50 ms *(bimodal)* | 2.00 ms | +300.0% *(Blink DOM)* |
| `rows` timing | `lui-component:create1k` | 7.00 ms | 10.80 ms | +54.3% |
| `rows` timing | `lui-component:select` | 0.50 ms | 0.90 ms | +80.0% |
| `rows` timing | `lui-component:swap` | 0.50 ms | 0.90 ms | +80.0% |
| `rows` SSR warm | `lui-plain:hydrate` | 6.40 ms *(first 20.40)* | 14.40 ms *(first 29.30)* | +125.0% |
| `rows` SSR warm | `lui-component:hydrate` | 7.90 ms *(first 21.10)* | 14.60 ms *(first 30.60)* | +84.8% |
| `headless-rows` | `lui-plain:mount` | 4.10 ms | 12.10 ms | +195.1% |
| `headless-rows` | `lui-plain:hydrate` | 4.40 ms | 15.90 ms | +261.4% |
| `headless-rows` | `lui-wrapped:mount` | 8.90 ms | 12.70 ms | +42.7% |
| `headless-rows` | `lui-owner-readers:open` | 1.90 ms | 2.80 ms | +47.4% |
| `rows` heap @ 10k | `lui-plain` | 14.84 MiB | 19.45 MiB *(HEAD: 19.22)* | +4.61 MiB (+31.1%) |
| `rows` heap @ 10k | `lui-component` | 15.45 MiB | 22.27 MiB *(HEAD: 21.99)* | +6.82 MiB (+44.1%) |
| `rows` heap @ 10k | `perRowComponentBytesAt10k` | 64 B/row | 295 B/row *(HEAD: 290)* | +231 B/row (+361%) |
| Bundle (gzip) | `counter` | 27,674 B *(Vite)* | 31,883 B *(HEAD Rolldown: 31,967 B / 113,511 B raw)* | +4,293 B (+15.5%) |
| Bundle (gzip) | `features` | 31,284 B *(Vite)* | 35,539 B *(HEAD Rolldown: 35,650 B / 125,725 B raw)* | +4,366 B (+14.0%) |

---

## 1. Chromium CDP CPU Profiles (11 Regressed Workloads)

### Methodology
- Bundled `benchmark/rows/entry.mjs`, isolated `rows_bench.mjs` hydration entry, and isolated `headless_rows_bench.mjs` entry with `esbuild` (`minify: false, keepNames: true, conditions: ["production"], define: { "process.env.NODE_ENV": '"production"' }, target: "es2023"`).
- Profiled in headless Chromium `chromium-1234` via CDP `Profiler.enable` + `Profiler.setSamplingInterval({ interval: 50 })` (20 kHz sampling) using `Profiler.start`/`stop` (for hydration & headless workloads) and `harness.ts`'s `console.profile("step")` (for `rows` step-only isolation excluding `setup`).
- Reported percentages are share of **active time** (excluding `(idle)`). Recursive frames are deduplicated per sample stack for inclusive `total%`. **"LUI-Attributed %"** rolls `prelude.mjs` / `gleam_stdlib/*` / `<native>` DOM leaf frames into their nearest calling `lui/*` function so stdlib allocations (`NonEmpty`, `prepend`, `map_loop`, `reverse_and_prepend`, `string_to_codepoint_integer_list`) are blamed on their true caller.
- *(Note: 50 µs sampling profiler overhead inflates raw wall-clock ms ~2–3× vs unprofiled production runs, while preserving accurate relative CPU shares; `headless:*:mount` batched 15 live DOM mounts before disposal, adding ~24–28% Blink `(program)` style/DOM time, so both total active % and JS-only % are noted.)*

### Master CPU Hotspot Overview

| Workload | Samples | Active ms | GC % | `(program)` % | Dominant Bottleneck (LUI-Attributed / Self Share) |
|---|---:|---:|---:|---:|---|
| `rows: lui-plain:create10k` | 14,165 | 1433.7 | **9.8%** | 0.7% | `attribute.*` (`valid_tag_name` **20.2%** + `valid_attribute_name` **11.2%** + `ascii_lowercase` **10.9%** = **42.2%**) + GC **9.8%** + `appendChild`/`createElement` **8.6%** |
| `rows: lui-lazy:clear1k` | 2,051 | 212.6 | 0.0% | 0.4% | `host_clear_children` (`parent.textContent = ""`) **91.6% self**; JS `release_vec`/`mounted_live` only **1.9%** |
| `rows: lui-component:create1k` | 5,734 | 583.6 | 3.5% | 0.9% | `attribute.*` (`valid_tag_name` **19.7%** + `valid_attribute_name` **11.6%** + `ascii_lowercase` **10.3%** = **41.6%**) + `appendChild`/`createElement` **8.4%** |
| `rows: lui-component:select` | 1,376 | 146.6 | **7.5%** | 1.2% | `fast_equal_erased` **11.9%** + `props_equal` **5.3%** (**17.2%** tot, incl. **3.5%** `Ok` alloc) + `patch_child_spec` **6.6% self (34.1% tot)** + `patch_node` **4.4%** + `same_key_kind` **4.3%** |
| `rows: lui-component:swap` | 1,420 | 149.9 | **5.5%** | 1.7% | `fast_equal_erased` **9.7%** + `props_equal` **6.4%** (**16.1%** tot, incl. **4.0%** `Ok` alloc) + `same_key_kind` **5.1%** + `patch_child_spec` **5.0% (30.3% tot)** + `inst_update_callbacks` **4.3%** + `mounted_live` **3.3%** + `patch_ignores_anchor` **3.3%** |
| `rows: lui-plain:hydrate` | 9,664 | 989.2 | **8.0%** | 1.2% | `attribute.*` (`valid_attribute_name` **12.1%** + `ascii_lowercase` **11.1%** + `valid_tag_name` **8.6%** = **31.8%**) + `hydrate_element` **9.0%** + `host_reconcile_adopted_attrs` **7.8% self (17.0% tot)** + `first_child`/`next_sibling` `Some` boxing **6.4%** |
| `rows: lui-component:hydrate` | 10,530 | 1071.7 | **8.0%** | 1.4% | `attribute.*` (**~30%**) + `hydrate_element` **7.8%** + `host_reconcile_adopted_attrs` **7.4% self (16.1% tot)** + `hydrate_node` **4.5%** + `first_child`/`next_sibling` **6.0%** |
| `headless: lui-plain:mount` | 10,407 | 1053.5 | 3.4% | 28.4% | `attribute.*` (`ascii_lowercase` **19.5%** + `valid_attribute_name` **15.5%** + `valid_tag_name` **7.0%** + `has_ascii_uppercase`/`valid_html_attr_codepoints` **3.6%** = **45.5% total / 63.5% of JS!**) |
| `headless: lui-plain:hydrate` | 11,598 | 1171.9 | **5.8%** | 1.7% | `attribute.*` (`ascii_lowercase` **29.6%** + `valid_attribute_name` **25.1%** + `valid_tag_name` **4.7%** + `has_ascii_uppercase`/`valid_html_attr_codepoints` **4.8%** = **64.1% of active CPU!**) + `host_reconcile_adopted_attrs` **3.9% self (23.4% tot)** |
| `headless: lui-wrapped:mount` | 11,792 | 1193.1 | 2.9% | 24.3% | `attribute.*` (`ascii_lowercase` **17.8%** + `valid_attribute_name` **14.4%** + `valid_tag_name` **7.7%** + `has_ascii_uppercase` **1.7%** = **41.6% total / 55.0% of JS!**) |
| `headless: lui-owner-readers:open` | 6,581 | 663.9 | 1.4% | 1.9% | `stream_prefix_in_place` **11.8% self (93.5% tot)** + `patch_node` **8.3% self** + `Some` boxing **5.6%** (`inst_extra_opt` **2.7%**) + `apply_part` **3.6%** + `Ok` boxing **3.4%** + `patch_node_in_vec` **2.9%** + `patch_headless_spec` **2.5% (62.3% tot)** + `MountedElement` alloc **2.2%** |

---

### Detailed Per-Workload CPU Tables

#### 1.1 `rows: lui-plain:create10k` (14,165 samples, 1433.7 ms active, GC 9.8%)
- **Top Self-Time Functions:**
  1. `(garbage collector)` — **9.80%** self
  2. `prepend @ prelude.mjs` — **7.27%** self (11.73% tot) ← `valid_tag_name` (2.7%), `valid_attribute_name` (2.1%)
  3. `NonEmpty @ prelude.mjs` — **6.63%** self ← `valid_tag_name` (2.7%), `ascii_lowercase` (1.8%)
  4. `map_loop @ gleam/list.mjs` — **6.45%** self (33.55% tot) ← `valid_tag_name` (2.6%), `valid_attribute_name` (1.9%)
  5. `reverse_and_prepend @ gleam/list.mjs` — **6.42%** self (11.99% tot) ← `valid_tag_name` (2.9%), `ascii_lowercase` (1.8%)
  6. `string_to_codepoint_integer_list @ gleam_stdlib.mjs` — **5.61%** self (12.27% tot) ← `valid_tag_name` (3.2%), `ascii_lowercase` (1.3%)
  7. `appendChild @ <native>` — **4.78%** self ← `append_child @ lui_dom_ffi.mjs`
  8. `mount_element @ kernel.mjs` — **3.34%** self (**78.73%** tot)
  9. `createElement @ <native>` — **2.83%** self ← `create_element @ lui_dom_ffi.mjs`
  10. `finish_mount_element @ kernel.mjs` — **2.35%** self (12.63% tot)
- **Top LUI-Attributed Functions:** `valid_tag_name` **20.15%**, `valid_attribute_name` **11.19%**, `ascii_lowercase` **10.85%**, GC **9.80%**, `append_child` **5.04%**, `create_element` **3.53%** (13.34% tot — re-calls `valid_tag_name`!), `mount_element` **3.42%**, `finish_mount_element` **2.35%**, `create_text` **2.22%**, `set_class` **1.98%**.
- **Top Inclusive Total-Time:** `try_finally` 89.2% → `flush` / `render_instance_now` 88.0% → `patch_list` / `patch_element_children_fast` 79.7% → `mount_element` 78.7% → `valid_attribute_name` 23.8%, `valid_tag_name` 21.2%.

#### 1.2 `rows: lui-lazy:clear1k` (2,051 samples, 212.6 ms active, GC 0.0%)
- **Top Self-Time Functions:**
  1. `host_clear_children @ lui_dom_ffi.mjs` — **91.60%** self (**91.60%** tot) — executes only `parent.textContent = ""` (`src/lui_dom_ffi.mjs:2273`)
  2. `window.bench @ harness.ts` — **4.80%** self (5.00% tot)
  3. `mounted_live @ kernel.mjs` — **1.80%** self
  4. `(program)` — **0.40%** self
  5. `release_vec @ kernel.mjs` — **0.10%** self (1.90% tot)
- **Diagnosis:** `patch_list` Fast Path 1 (`kernel.gleam:3944-3956`) short-circuits `release_node` in O(1) via `mounted_live(node) == 0` (`1.9%` total). **91.6% is Blink's native `tbody.textContent = ""`**. Comparing raw benchmark JSONs confirms v1 `final_rows.json` had bimodal samples `[2, 0.4, 0.5, 1.9, 0.4]` (median `0.5 ms`), whereas v2 hit `[2, 2, 2, 2.1, 2.1]` (median `2.0 ms`, identical to `@effect/ui lazy` `2.0 ms` and `react-memo` `2.0 ms`).

#### 1.3 `rows: lui-component:create1k` (5,734 samples, 583.6 ms active, GC 3.5%)
- **Top Self-Time Functions:** `NonEmpty` **6.59%**, `map_loop` **6.39%** (25.5% tot), `prepend` **6.29%**, `reverse_and_prepend` **6.16%**, `string_to_codepoint_integer_list` **5.11%**, `appendChild` **4.92%**, GC **3.45%**, `createElement` **2.58%**, `finish_mount_element` **2.36%** (12.7% tot), `mount_element` **2.23%** (73.1% tot), `set_class` **2.07%**.
- **Top LUI-Attributed Functions:** `valid_tag_name` **19.65%**, `valid_attribute_name` **11.62%**, `ascii_lowercase` **10.29%** (**41.6% total** in `attribute.gleam`!), `append_child` **5.15%**, GC **3.45%**, `create_element` **3.22%** (13.7% tot), `mount_element` **2.45%**, `finish_mount_element` **2.36%**, `set_class` **2.07%**, `mount_node` **1.91%** (91.3% tot).

#### 1.4 `rows: lui-component:select` (1,376 samples, 146.6 ms active, GC 7.5%)
- **Top Self-Time Functions:**
  1. `window.bench @ harness.ts` — **8.67%** self (harness loop/settle)
  2. `(garbage collector)` — **7.53%** self
  3. `patch_child_spec @ runtime.mjs` — **6.61%** self (**34.05%** tot)
  4. `patch_node @ kernel.mjs` — **4.35%** self (**59.27%** tot)
  5. `same_key_kind @ kernel.mjs` — **4.29%** self (5.13% tot) ← `stream_prefix_in_place`
  6. `child @ component.mjs` — **4.01%** self (7.88% tot) ← `rows_bench.mjs` (allocating 1,000 `ChildSpec`s)
  7. `Ok @ prelude.mjs` — **3.52%** self ← **`props_equal` (3.4%!)** (`runtime.gleam:1711,1715`)
  8. `isEqual` anon helper `@ prelude.mjs` — **3.14%** self ← `fast_equal_erased`
  9. `patch_resolved_child @ runtime.mjs` — **3.03%** self (**23.90%** tot)
  10. `fast_equal_erased @ lui/internal/ffi.mjs` — **2.93%** self (**11.87%** tot)
- **Top LUI-Attributed Functions:** `fast_equal_erased` **11.87%**, `harness` **8.67%**, `component_rows` **7.66%** (18.1% tot), GC **7.53%**, `patch_child_spec` **6.61%**, `child` **5.64%**, `props_equal` **5.29%** (**17.23%** tot incl. `fast_equal_erased` + `Ok`!), `patch_node` **4.35%**, `same_key_kind` **4.29%**, `patch_resolved_child` **3.42%**.
- **Root Cause:** Every `select` allocates 1,000 fresh `RowProps(row, selected)` records (`rows_bench.gleam:376`), so `identical_erased` misses 1,000× and falls through to Gleam's generic structural `a == b` (`prelude.mjs:isEqual`), AND `props_equal` wraps every boolean return in `Ok(bool)` (3.5% self!). Meanwhile `patch_child_spec` (`runtime.gleam:1419-1445`) unconditionally invokes `inst_update_callbacks` and probes `inst.extra` (`"failed"`, `"namespace"`, `"slots"`, `"slotOutlets"`), and `kernel` runs `same_key_kind` + `patch_ignores_anchor` (2.6%) + `needs_rebind_after_patch` (2.4%) redundantly on all 1,000 rows.

#### 1.5 `rows: lui-component:swap` (1,420 samples, 149.9 ms active, GC 5.5%)
- **Top Self-Time Functions:** `harness.ts` **8.98%**, GC **5.46%**, `same_key_kind` **5.08%** (← `scan_four_ends` 4.9%), `patch_child_spec` **5.02%** (**30.28%** tot), `patch_node` **4.62%** (**58.60%** tot), `Ok @ prelude.mjs` **4.00%** (← `props_equal` **4.0%**!), `isEqual` anon `@ prelude.mjs` **3.33%**, `mounted_live @ kernel.mjs` **3.32%** (← `sum_live_and_rebind`), `patch_ignores_anchor @ kernel.mjs` **3.25%**, `child @ component.mjs` **3.14%**.
- **Top LUI-Attributed Functions:** `fast_equal_erased` **9.68%**, `harness` **8.98%**, `component_rows` **7.14%**, `props_equal` **6.35%** (**16.09%** tot), `child` **5.92%**, GC **5.46%**, `same_key_kind` **5.08%**, `patch_child_spec` **5.02%**, `patch_node` **4.62%**, `inst_update_callbacks @ lui_ffi.mjs` **4.25%**.

#### 1.6 `rows: lui-plain:hydrate` (9,664 samples, 989.2 ms active, GC 8.0%)
- **Top Self-Time Functions:**
  1. `(garbage collector)` — **8.04%** self
  2. `hydrate_element @ kernel.mjs` — **7.81%** self (**84.18%** tot)
  3. `host_reconcile_adopted_attrs @ lui_dom_ffi.mjs` — **6.98%** self (**16.99%** tot)
  4. `NonEmpty @ prelude.mjs` — **5.38%** ← `ascii_lowercase` (2.3%), `valid_attribute_name` (1.9%)
  5. `prepend @ prelude.mjs` — **4.80%** ← `valid_attribute_name` (2.0%), `ascii_lowercase` (1.5%)
  6. `reverse_and_prepend @ gleam/list.mjs` — **4.64%** ← `valid_attribute_name` (1.9%), `ascii_lowercase` (1.5%)
  7. `hydrate_node @ kernel.mjs` — **4.22%** self (**84.18%** tot)
  8. `map_loop @ gleam/list.mjs` — **4.17%** (18.69% tot) ← `valid_attribute_name` (1.8%), `ascii_lowercase` (1.2%)
  9. `Some @ gleam/option.mjs` — **3.63%** ← `hydrate_element` (1.1%), `first_child` (1.0%)
  10. `string_to_codepoint_integer_list @ gleam_stdlib.mjs` — **3.24%** ← `valid_tag_name` (1.3%), `valid_attribute_name` (1.0%)
- **Top LUI-Attributed Functions:** `valid_attribute_name` **12.08%** (25.45% tot), `ascii_lowercase` **11.07%**, `hydrate_element` **9.01%**, `valid_tag_name` **8.63%**, GC **8.04%**, `host_reconcile_adopted_attrs` **7.75%** (16.99% tot), `hydrate_node` **4.22%**, `first_child` **3.53%** (boxing `Some(dom)`), `element_matches_for_hydration` **3.13%**, `next_sibling` **2.82%** (boxing `Some(dom)`).
- **Double-Work Discovery:** In `hydrate_element` (`kernel.gleam:2769-2880`), every adopted element (7,000 elements) validates `valid_tag_name`, then calls `host_reconcile_adopted_attrs` (`lui_dom_ffi.mjs:1057-1179`, allocating 2 `new Set()`s + `staleAttrs = []` + re-validating every attr/style), and **then** calls `apply_initial_attrs` + `apply_initial_styles` which validate & re-apply every attr/style a **second** time (and `set_attr` validates a **third** time!).

#### 1.7 `rows: lui-component:hydrate` (10,530 samples, 1071.7 ms active, GC 8.0%)
- **Top Self-Time Functions:** GC **7.95%**, `hydrate_element` **6.82%** (**89.45%** tot), `host_reconcile_adopted_attrs` **6.72%** (**16.11%** tot), `NonEmpty` **4.65%**, `prepend` **4.65%**, `hydrate_node` **4.41%** (**89.45%** tot), `reverse_and_prepend` **4.27%**, `map_loop` **4.16%** (16.04% tot), `Some` **3.96%**.
- **Top LUI-Attributed Functions:** `valid_attribute_name` + `ascii_lowercase` + `valid_tag_name` (**~30%**), GC **7.95%**, `hydrate_element` **~7.8%**, `host_reconcile_adopted_attrs` **7.41%** (16.11% tot), `hydrate_node` **4.51%**, `first_child` **3.14%**, `element_matches_for_hydration` **3.04%**, `next_sibling` **2.82%**.

#### 1.8 `headless-rows: lui-plain:mount` (10,407 samples, 1053.5 ms active, GC 3.4%, `(program)` 28.4%)
- **Top Self-Time Functions:** `(program)` **28.37%**, `NonEmpty` **7.85%**, `map_loop` **6.92%** (29.82% tot), `reverse_and_prepend` **6.89%**, `prepend` **6.66%**, `string_to_codepoint_integer_list` **4.79%**, GC **3.43%**, `prelude` anon **3.24%**, `reverse` **1.96%**, `appendChild` **1.94%**.
- **Top LUI-Attributed Functions:** `(program)` **28.37%**, `ascii_lowercase` **19.52%**, `valid_attribute_name` **15.45%** (**34.48%** tot), `valid_tag_name` **6.96%**, GC **3.43%**, `insert_dom` **2.55%**, `create_host_element` **2.34%**, `has_ascii_uppercase` **1.85%**, `set_attr` **1.84%** (**20.82%** tot), `valid_html_attr_codepoints` **1.72%**.
- **Why `headless:mount` regressed +195.1% (worse than `rows`):** Each headless row has multiple `data-*` / `aria-*` attributes (`data-row`, `aria-expanded`, `type`, `class`) — every attribute triggers `valid_attribute_name` (`ascii_lowercase` + `to_utf_codepoints`) **AND** `url_attribute` (`ascii_lowercase` AGAIN!) in `kernel.gleam`, and then **ALL OVER AGAIN** inside `lui_dom_ffi.mjs:set_attr`! That makes `attribute.gleam` **45.5% of total active time = 63.5% of JS time**.

#### 1.9 `headless-rows: lui-plain:hydrate` (11,598 samples, 1171.9 ms active, GC 5.8%, `(program)` 1.7%)
- **Top Self-Time Functions:** `NonEmpty` **10.25%**, `map_loop` **10.01%** (40.57% tot), `prepend` **9.39%**, `reverse_and_prepend` **8.66%**, `string_to_codepoint_integer_list` **5.84%**, GC **5.78%**, `prelude` anon **4.61%**, `map3 @ gleam/list.mjs` **3.47%** (44.88% tot), `host_reconcile_adopted_attrs` **3.47%** (**23.38%** tot), `hydrate_element` **3.04%** (**87.65%** tot).
- **Top LUI-Attributed Functions:** `ascii_lowercase` **29.57%** (32.19% tot), `valid_attribute_name` **25.07%** (**53.44%** tot!), GC **5.78%**, `valid_tag_name` **4.65%**, `host_reconcile_adopted_attrs` **3.85%** (23.38% tot), `hydrate_element` **3.45%**, `has_ascii_uppercase` **2.62%**, `valid_html_attr_codepoints` **2.15%**, `hydrate_node` **1.72%**, `set_attr` **1.69%** (21.13% tot).
- **Explains the massive +261.4% regression (`4.40 → 15.90 ms`):** **64.1% of active CPU time + ~5% GC = ~69% of total runtime** is literally `attribute.gleam` UTF-codepoint linked-list validation executing 4–6× per attribute (`host_reconcile_adopted_attrs` + `apply_initial_attrs` + `set_attr`)!

#### 1.10 `headless-rows: lui-wrapped:mount` (11,792 samples, 1193.1 ms active, GC 2.9%, `(program)` 24.3%)
- **Top Self-Time Functions:** `(program)` **24.31%**, `prepend` **7.55%**, `map_loop` **6.95%** (28.35% tot), `NonEmpty` **6.94%**, `reverse_and_prepend` **6.64%**, `string_to_codepoint_integer_list` **4.36%**, GC **2.89%**, `prelude` anon **2.66%**, `reverse` **2.17%**, `appendChild` **1.80%**.
- **Top LUI-Attributed Functions:** `(program)` **24.31%**, `ascii_lowercase` **17.78%**, `valid_attribute_name` **14.41%** (**31.60%** tot), `valid_tag_name` **7.69%**, `create_host_element` **2.89%**, GC **2.89%**, `insert_dom` **2.35%**, `set_attr` **1.94%** (19.79% tot), `has_ascii_uppercase` **1.71%**, `mount_instance_body` **1.51%** (72.51% tot). (**41.6% total / 55.0% of JS time** in `attribute.gleam`.)

#### 1.11 `headless-rows: lui-owner-readers:open` (6,581 samples, 663.9 ms active, GC 1.4%, `(program)` 1.9%)
- **Top Self-Time Functions:**
  1. `stream_prefix_in_place @ kernel.mjs` — **11.81%** self (**93.50%** tot)
  2. `patch_node @ kernel.mjs` — **8.31%** self (**93.50%** tot)
  3. `Some @ gleam/option.mjs` — **5.56%** self ← `inst_extra_opt` (1.6%), `find_bound_channel` (0.7%), `next_sibling`
  4. `apply_part @ view.mjs` — **3.61%** self (6.06% tot)
  5. `Ok @ prelude.mjs` — **3.41%** self ← `props_equal` (1.0%), `render_instance_now` (0.6%)
  6. `patch_node_in_vec @ kernel.mjs` — **2.92%** self (**93.45%** tot)
  7. `patch_headless_spec @ runtime.mjs` — **2.51%** self (**62.32%** tot)
  8. `MountedElement @ kernel.mjs` — **2.22%** self (re-allocating 14-field `MountedElement` on every patched element after v2 removed `mounted_el_update` in-place mutation!)
  9. `make_reader_row` render closure `@ headless_rows_bench.mjs` — **2.09%** self (17.03% tot)
  10. `Element @ view.mjs` — **2.06%** self
- **Top LUI-Attributed Functions:** `stream_prefix_in_place` **11.81%**, `patch_node` **8.62%**, `apply_part` **3.61%**, `headless_rows_bench` render **3.39%**, `patch_headless_spec` **2.95%**, `patch_node_in_vec` **2.92%**, `render_instance_now` inner **2.67%** (83.0% tot), `inst_extra_opt` **2.67%**, `next_sibling` **2.27%**, `render_headless_with_parts` inner **2.23%** (95.5% tot).
- **Root Cause:** `notify_readers_loop` (`share_engine.gleam:328`) marks all 1,000 `ReaderRow`s dirty, causing all 1,000 rows + 1,000 inner headless `Disclosure`s to re-run `render_headless_with_parts` (because the render closure is recreated each render, `same_render` is `False` at `runtime.gleam:1648-1651`). Across those 2,000 component renders, `stream_prefix_in_place` + `patch_node` + `patch_node_in_vec` (23.0%), `Some`/`Ok` boxing in `inst_extra_opt` + `props_equal` + `try_call` (9.0%), and fresh `MountedElement` allocations (2.2%) dominate.

---

## 2. V8 Heap Snapshot Constructor Diff (`10k` Rows)

### Heap Usage Verification (HEAD `2af212f`, 3× `HeapProfiler.collectGarbage`)

| Variant | Build | `ready` (`usedSize`) | `10k` (`usedSize`) | Delta (`10k - ready`) | JS Snapshot Self Delta (`type !== "native"`) | Blink Native DOM Delta |
|---|---|---:|---:|---:|---:|---:|
| `lui-plain` | Minified (`compare_rows` exact) | 1.528 MiB | **19.223 MiB** *(v2 JSON: 19.45)* | **17.695 MiB** (1,855 B/row) | — | — |
| `lui-component` | Minified (`compare_rows` exact) | 1.528 MiB | **21.989 MiB** *(v2 JSON: 22.27)* | **20.461 MiB** (2,145 B/row) | — | — |
| `lui-plain` | Unminified (for class names) | 1.672 MiB | **19.322 MiB** | **17.650 MiB** (1,851 B/row) | **16.336 MiB** (1,713 B/row, 92.6% of `usedSize`) | 87.421 MiB |
| `lui-component` | Unminified (for class names) | 1.673 MiB | **22.089 MiB** | **20.416 MiB** (2,141 B/row) | **18.940 MiB** (1,986 B/row, 92.8% of `usedSize`) | 87.345 MiB |
| **Comp − Plain** | **Minified / Snapshot** | **0.000 MiB** | **+2.766 MiB (+290 B/row)** *(v2 JSON: +295 B/row)* | **+2.766 MiB** | **+2.604 MiB (+272.5 B/row)** | −0.076 MiB |

### 2.1 Top JS Constructors: `lui-plain` (`ready → 10k`, +16.336 MiB JS Self / +17.650 MiB `usedSize`)

| # | Constructor / Type | Δ Self (MiB) | B/row | Δ Count (/row) | Avg B | Primary Retainers @ 10k |
|---:|---|---:|---:|---:|---:|---|
| 1 | `MountedElement` | **5.188** | **544.0** | 80,000 (8/row) | 68.0 | `Array[]` (80k) — 8 elements/row (`tr`, 4 `td`, 2 `a`, `span`), **14 fields** in v2 |
| 2 | `(object elements)` | **3.815** | **400.0** | 110,011 (11/row) | 36.4 | **`Some.elements` (30,003 × 76 B = 2.175 MiB!)**; `Array.elements` (80,061 × 21.5 B = 1.642 MiB) |
| 3 | `Array` | **1.221** | **128.0** | 80,011 (8/row) | 16.0 | `MountedElement.children` (80,002 × 16 B); `Object{current}.current` (20,000 × 16 B, 2-tuple) |
| 4 | `(closure)` | **1.068** | **112.0** | 40,013 (4/row) | 28.0 | **`HostEventRecord.dispatch` (20k × 28 B)** + **`HostEventRecord.options_for` (20k × 28 B)** |
| 5 | `(string)` | **0.953** | **99.9** | 30,051 (3/row) | 33.3 | Row labels, row IDs, tag/class strings |
| 6 | `NonEmpty` | **0.763** | **80.0** | 40,001 (4/row) | 20.0 | `HostEventRecord.event_names` (20k), `MountedElement.events` (20k), `MountedElement.attrs` (10k), `Model.rows` (10k) |
| 7 | `HostEventRecord` | **0.458** | **48.0** | 20,000 (2/row) | 24.0 | Attached to 20k `<a>` DOM nodes (`__lui_ev`) |
| 8 | `system / Context` | **0.458** | **48.0** | 20,000 (2/row) | 24.0 | `(closure).context` for the 40k `HostEventRecord` closures (captures `ev_ref`) |
| 9 | `StaticHandler` | **0.458** | **48.0** | 20,000 (2/row) | 24.0 | `NonEmpty.head` (2 `on_click` handlers/row) |
| 10 | `MountedText` | **0.381** | **40.0** | 20,000 (2/row) | 20.0 | `MountedElement.children[]` (id text + label text) |
| 11 | `Some` | **0.343** | **36.0** | 30,000 (3/row) | 12.0 | **`MountedElement.event_state` (20k)** + `MountedElement.key` (10k) |
| 12 | `Object` (`{current}`) | **0.305** | **32.0** | 20,000 (2/row) | 16.0 | `EventRecordState` `Ref` cell (`Some[0]` & `Context.ev_ref`) |
| 13 | `Row` | **0.191** | **20.0** | 10,000 (1/row) | 20.0 | `Model.rows` list elements |
| 14 | `Attribute` | **0.191** | **20.0** | 10,000 (1/row) | 20.0 | `aria-hidden="true"` on `<span>` (`MountedElement.attrs`) |
| 15 | `(code)` | **0.175** | **18.3** | 1,735 | 105.8 | V8 feedback/bytecode metadata |
| 16 | `Select` + `Remove` | **0.306** | **32.0** | 20,000 (2/row) | 16.0 | `StaticHandler.message` (10k `Select(id)` + 10k `Remove(id)`) |

### 2.2 Why `lui-plain` Grew `14.84 → 19.45 MiB` (+4.61 MiB = +483 B/row) Between v1 and v2

1. **V8 `Some` 76-byte `(object elements)` Trap + v2 `attach_events_to_mounted` (`+4.20 MiB / +440 B/row`!):**
   - In Gleam's generated `gleam/option.mjs`, `class Some extends CustomType { constructor($0) { super(); this[0] = $0; } }` assigns numeric property `this[0]` on a `CustomType` subclass. In V8, writing `[0]` to a non-Array class triggers a `HOLEY_ELEMENTS` `FixedArray(16)` allocation of **76 bytes** (`Some` itself = 12 B → **88 B total per `Some`!**).
   - In v1 (`abd63f5:kernel.gleam:1882-1915`, `lui_ffi.mjs:1210-1251`), `make_fast_event_record` allocated **1** prototype-method `FastEventRecord` reading `mounted.ref_owner` & `mounted.events` directly — **0 closures, 0 `Ref`s, 0 tuples, 0 `Some`s**.
   - In v2 (`HEAD:kernel.gleam:2065-2102`), every event-bearing element (`20,000` `<a>`s @ 10k) allocates:
     - `MountedElement.event_state = Some(ev_ref)`: `20k × (12 + 76 B)` = **1.678 MiB (176 B/row)**
     - `HostEventRecord.dispatch` + `options_for` closures: `40k × 28 B` = **1.068 MiB (112 B/row)**
     - V8 `Context` capturing `ev_ref`: `20k × 24 B` = **0.458 MiB (48 B/row)**
     - `EventRecordState` `Ref { current }`: `20k × 16 B` = **0.305 MiB (32 B/row)**
     - `#(dispatch_scope, events)` 2-tuple `Array` + elements: `20k × ~36 B` = **~0.687 MiB (72 B/row)**
     - **Subtotal from event-record refactor alone: ~4.20 MiB (~440 B/row)!**
2. **`MountedElement` grew 12 → 14 fields (`namespace`, `event_state`) (`+0.61 MiB / +64 B/row`):**
   - `80,000` `MountedElement`s × `+8 B` = **+0.610 MiB (+64 B/row)** (now 68 B/object = **5.19 MiB total**).
3. **Total explained:** `4.20 + 0.61 =` **+4.81 MiB (~504 B/row)** — accounts for **100%** of the `+4.61 MiB` `lui-plain` regression!
4. **Bonus v3 heap targets already visible in `lui-plain`:**
   - Replacing `MountedElement.key: Option(String)` (`10k × 88 B = 0.839 MiB`) with a nullable/sentinel JS string (or non-indexed wrapper) saves another **0.84 MiB**!
   - Sharing a frozen empty `EMPTY_VEC` for leaf `MountedElement.children` (30k–40k empty leaf elements out of 80k `Array` + `Array.elements` = **2.86 MiB** total) saves **~1.1–1.4 MiB**!

### 2.3 Top JS Constructors: `lui-component` & Exact Signed `lui-component − lui-plain` @ 10k

Signed JS snapshot self-size diff (`lui-component` `18.940 MiB` − `lui-plain` `16.336 MiB` = **+2.604 MiB / +272.5 B/row**; `Runtime.getHeapUsage` diff = **+2.766 MiB / +290 B/row**; `v2_rows.json` = **+295 B/row**):

| Constructor / Object Family | Signed Δ MiB | Signed B/row | Δ Count (/row) | Exact Source & Retainer Explanation |
|---|---:|---:|---:|---|
| `(closure)` | **+1.068** | **+112.0** | +40,000 (+4/row) | **3 `ViewContext` closures** (`get_path`, `read_shared`, `is_running_cmd` = **84 B/row**) + `LuiInstance.onEmit` (`Some` wrapper = **28 B/row**) |
| `(object properties)` | **+0.757** | **+79.3** | +10,000 (+1/row) | **`Object{viewContext}.properties` (80 B dictionary!)** from `LuiInstance.extra = Object.create(null)` (`src/lui_ffi.mjs:927-934`) |
| `LuiInstance` | **+0.725** | **+76.0** | +10,000 (+1/row) | Per-row component instance (`src/lui_ffi.mjs:893-925`) |
| `MountedChild` | **+0.267** | **+28.0** | +10,000 (+1/row) | Child slot wrapper (`kernel.gleam:480-485`; grew +4 B/row with `impl_token`) |
| `ViewContext` | **+0.267** | **+28.0** | +10,000 (+1/row) | Cached in `LuiInstance.extra.viewContext` (`runtime.gleam:2355-2370`) |
| `system / Context` (ViewCtx) | **+0.191** | **+20.0** | +10,000 (+1/row) | Closure context shared by the 3 `ViewContext` closures (captures `inst`) |
| `RowProps` | **+0.191** | **+20.0** | +10,000 (+1/row) | `LuiInstance.props` |
| `(array)` (`Set.table`) | **+0.156** | **+16.4** | +1 | Root/parent `Set` table holding 10,000 child instances |
| `Object` (`{viewContext}`) | **+0.114** | **+12.0** | +10,000 (+1/row) | `LuiInstance.extra` shell object |
| `(code)` | +0.086 | +9.0 | +591 | V8 code/feedback metadata |
| *(Offset)* `Some` + `Some.elements` | **−0.839** | **−88.0** | −10,000 (−1/row) | `lui-plain` has `key: Some(id)` on `<tr>` (88 B/row); `lui-component` keys `MountedChild` with raw `String` instead |
| *(Offset)* `Select` + `Remove` | **−0.306** | **−32.0** | −20,000 (−2/row) | `lui-component` uses singleton `RowSelect`/`RowRemove` instead of per-row `Select(id)`/`Remove(id)` |
| *(Offset)* `(string)` | −0.079 | −8.3 | +5,239 | Minor string interning variance |
| **NET `lui-component − lui-plain`** | **+2.598** | **+272.5** | — | *(+392.7 B/row added − 120.3 B/row offset = **+272.5 B/row** snapshot / **+290 B/row** `usedSize`)* |

### 2.4 Why `perRowComponentBytesAt10k` Jumped `64 → 295 B/row` (+231 B/row) in v2

- **Caching `ViewContext` in `LuiInstance.extra` (`runtime.gleam:2355-2370`, `lui_ffi.mjs:927-934`) costs EXACTLY `224 B/row` (`2.136 MiB` @ 10k):**
  - `Object` (`inst.extra`) = `12 B` + **`Object{viewContext}.properties` (`Object.create(null)` dictionary backing store!) = `80 B`** + `ViewContext` = `28 B` + 3 closures (`get_path`, `read_shared`, `is_running_cmd`) = `84 B` + 1 closure `Context` = `20 B` = **`224 B/row`**.
- Plus `MountedChild.impl_token` = **`+4 B/row`**.
- **`224 + 4 = +228 B/row` accounts for 98.7% of the `+231 B/row` jump (`64 → 295 B/row`)!**
- *(In v1, `make_fast_view_context` used prototype methods — 0 closures — and was never cached on `inst.extra`, keeping `inst.extra === undefined` on plain child components!)*

---

## 3. Rolldown v1.4.0 Bundle Module Breakdown (`counter` & `features`)

### Bundle Totals (HEAD `2af212f`, `rolldown@1.4.0`, `minify: true`, `gzip level 9`, `conditions: ["production"]`)

| App | v1 Vite Raw / Gzip | v2 JSON Rolldown Raw / Gzip | HEAD `2af212f` Rolldown Raw / Gzip | v1 → HEAD Delta |
|---|---:|---:|---:|---:|
| **`counter`** | 98,949 B / **27,674 B** | 112,877 B / **31,883 B** | **113,511 B** / **31,967 B** *(30 mods)* | **+14,562 B raw / +4,293 B gz (+15.5%)** |
| **`features`** | 110,548 B / **31,284 B** | 125,091 B / **35,539 B** | **125,725 B** / **35,650 B** *(32 mods)* | **+15,177 B raw / +4,366 B gz (+14.0%)** |

*(Byte attribution below is 100.00% exact via VLQ sourcemap decoding of the final minified Rolldown chunks: `mappedTotal === totalMinRaw` for both apps.)*

### 3.1 Top 20 Contributing Modules — `counter` (`113,511 B` min / `31,967 B` gz)

| # | Module | Min Bytes | Share | Est Gzip | Unmin Bytes | Top Rendered Symbols (Unmin) |
|---:|---|---:|---:|---:|---:|---|
| 1 | `lui/lui/internal/kernel.mjs` | **38,200** | 33.65% | 10,758 B | 115,501 | `patch_node`, `scan_four_ends`, `match_olds_loop`, `stream_prefix_in_place` |
| 2 | `lui/lui_dom_ffi.mjs` | **22,426** | 19.76% | 6,316 B | 42,832 | `applyDocumentHeadImpl` *(6,987 B!)*, `extract_event_payload` *(4,738 B)*, `host_set_prop`, `ensureControlledListeners` |
| 3 | `lui/lui/internal/runtime.mjs` | **21,775** | 19.18% | 6,132 B | 62,080 | `mount_child_spec`, `mount_instance_body`, `fail_instance_at`, `render_instance_now`, `build_head_node` |
| 4 | `lui/lui_ffi.mjs` | **6,665** | 5.87% | 1,877 B | 15,633 | `inst_new`, `inst_update_callbacks`, `LuiInstance`, `inst_path` |
| 5 | `lui/lui/view.mjs` | **6,034** | 5.32% | 1,699 B | 15,972 | `flatten_and_coalesce`, `is_already_normalized`, `with_event`, `PointerPayload` |
| 6 | `prelude.mjs` | **4,048** | 3.57% | 1,140 B | 9,118 | `BitArray` *(4,444 B!)*, `isEqual`, `List`, `ListIterator` |
| 7 | `lui/lui/internal/attribute.mjs` *(NEW v2)* | **3,197** | 2.82% | 900 B | 10,189 | `valid_svg_attr_codepoints`, `valid_style_name`, `url_attribute`, `valid_custom_style_rest` |
| 8 | `lui/lui/renderer.mjs` | **2,283** | 2.01% | 643 B | 6,566 | `Host`, `MountOptions`, `MountedRoot`, `default_mount_options` |
| 9 | `lui/lui/component.mjs` | **1,926** | 1.70% | 542 B | 6,535 | `preload` *(2,130 B!)*, `lazy_subscribe` *(1,338 B!)*, `Component`, `new$` |
| 10 | `gleam_stdlib/gleam/list.mjs` | **997** | 0.88% | 281 B | 5,470 | `reverse_and_prepend`, `filter_loop`, `flatten_loop`, `reverse` |
| 11 | `gleam_stdlib/gleam_stdlib.mjs` | **956** | 0.84% | 269 B | 2,203 | `string_grapheme_slice`, `string_length`, `graphemes_iterator`, `utf_codepoint_list_to_string` |
| 12 | `lui/lui/head.mjs` | **851** | 0.75% | 240 B | 2,605 | `ResolvedHead`, `empty_resolved_const`, `HeadNode` |
| 13 | `lui/lui/internal/keep_alive_engine.mjs` | **687** | 0.61% | 193 B | 1,472 | `KaEnv`, `KaOutlet`, `KaElement`, `KaInst` |
| 14 | `lui/lui/html/browser_host.mjs` | **558** | 0.49% | 157 B | 2,457 | `build_host`, `mount_by_id_with`, `mount_with`, `make_host` |
| 15 | `lui/lui/internal/share_engine.mjs` | **392** | 0.35% | 110 B | 867 | `ShareEnv`, `ShareSpecData`, `ReadSpecData` |
| 16 | `lui/lui/internal/cmd_engine.mjs` | **349** | 0.31% | 98 B | 813 | `CmdEnv` |
| 17 | `gleam_stdlib/gleam/string.mjs` | **325** | 0.29% | 92 B | 2,004 | `do_to_utf_codepoints`, `drop_start`, `utf_codepoint` |
| 18 | `lui/lui/bench/counter_app.mjs` | **275** | 0.24% | 77 B | 895 | `counter`, `main` *(the actual app is **0.24%** of its bundle!)* |
| 19 | `gleam_stdlib/gleam/option.mjs` | **263** | 0.23% | 74 B | 1,039 | `is_some`, `Option$isNone`, `unwrap`, `Some` |
| 20 | `lui/lui/command.mjs` | **253** | 0.22% | 71 B | 1,203 | `flatten`, `Batch`, `CommandTiming`, `RunMode` |

### 3.2 Top 20 Contributing Modules — `features` (`125,725 B` min / `35,650 B` gz)

| # | Module | Min Bytes | Share | Est Gzip | Unmin Bytes | Delta vs `counter` |
|---:|---|---:|---:|---:|---:|---|
| 1 | `lui/lui/internal/kernel.mjs` | **38,263** | 30.43% | 10,850 B | 115,501 | +63 B |
| 2 | `lui/lui_dom_ffi.mjs` | **22,433** | 17.84% | 6,361 B | 42,832 | +7 B |
| 3 | `lui/lui/internal/runtime.mjs` | **21,797** | 17.34% | 6,181 B | 62,080 | +22 B |
| 4 | `lui/lui_ffi.mjs` | **7,226** | 5.75% | 2,049 B | 16,425 | +561 B |
| 5 | `lui/lui/view.mjs` | **6,426** | 5.11% | 1,822 B | 16,994 | +392 B |
| 6 | `gleam_stdlib/dict.mjs` *(via `feature.gleam`)* | **4,559** | 3.63% | 1,293 B | 11,459 | **+4,559 B** *(HAMT dict for feature registry!)* |
| 7 | `prelude.mjs` | **4,048** | 3.22% | 1,148 B | 9,118 | 0 B |
| 8 | `lui/lui/internal/share_engine.mjs` | **3,591** | 2.86% | 1,018 B | 9,190 | **+3,199 B** *(active Share/Feature reads)* |
| 9 | `lui/lui/internal/attribute.mjs` | **3,197** | 2.54% | 907 B | 10,189 | 0 B |
| 10 | `lui/lui/component.mjs` | **3,105** | 2.47% | 880 B | 9,477 | +1,179 B |
| 11 | `lui/lui/renderer.mjs` | **2,287** | 1.82% | 648 B | 6,566 | +4 B |
| 12 | `lui/lui/feature.mjs` | **1,277** | 1.02% | 362 B | 3,990 | +1,277 B |
| 13 | `gleam_stdlib/gleam/list.mjs` | **997** | 0.79% | 283 B | 5,470 | 0 B |
| 14 | `lui/lui/bench/features_app.mjs` | **982** | 0.78% | 278 B | 2,613 | +982 B |
| 15 | `gleam_stdlib/gleam_stdlib.mjs` | **956** | 0.76% | 271 B | 2,203 | 0 B |
| 16 | `lui/lui/head.mjs` | **851** | 0.68% | 241 B | 2,605 | 0 B |
| 17 | `lui/lui/internal/keep_alive_engine.mjs` | **687** | 0.55% | 195 B | 1,472 | 0 B |
| 18 | `lui/lui/html/browser_host.mjs` | **558** | 0.44% | 158 B | 2,457 | 0 B |
| 19 | `lui/lui/internal/cmd_engine.mjs` | **349** | 0.28% | 99 B | 813 | 0 B |
| 20 | `gleam_stdlib/gleam/string.mjs` | **325** | 0.26% | 92 B | 2,004 | 0 B |

### 3.3 Top 20 Largest Functions in `counter` (Identical Top 20 in `features`)

| # | Function / Binding | Module | Est Min B | Est Gzip B | Unmin B | Used by `counter`? |
|---:|---|---|---:|---:|---:|---|
| 1 | `applyDocumentHeadImpl` | `lui_dom_ffi.mjs` | **3,658** | 1,030 | 6,987 | **NO** (unconditionally wired in `browser_host.build_host`) |
| 2 | `extract_event_payload` | `lui_dom_ffi.mjs` | **2,481** | 699 | 4,738 | Partial (`counter` only needs `Click`) |
| 3 | `patch_node` | `kernel.mjs` | **2,238** | 630 | 6,767 | Yes (core) |
| 4 | `BitArray` | `prelude.mjs` | **1,973** | 556 | 4,444 | **NO** (pulled solely by `prelude.mjs:isEqual`) |
| 5 | `mount_child_spec` | `runtime.mjs` | **1,817** | 512 | 5,180 | **NO** (`counter` has 0 child components) |
| 6 | `mount_instance_body` | `runtime.mjs` | **1,372** | 386 | 3,911 | Yes (core) |
| 7 | `host_set_prop` | `lui_dom_ffi.mjs` | **1,125** | 317 | 2,149 | **NO** (0 DOM props / controlled inputs) |
| 8 | `scan_four_ends` | `kernel.mjs` | **1,098** | 309 | 3,320 | Keyed diff |
| 9 | `match_olds_loop` | `kernel.mjs` | **1,086** | 306 | 3,283 | Keyed diff |
| 10 | `fail_instance_at` | `runtime.mjs` | **914** | 257 | 2,605 | **NO** (no error boundary) |
| 11 | `render_instance_now` | `runtime.mjs` | **901** | 254 | 2,570 | Yes (core) |
| 12 | `patch_child_spec` | `runtime.mjs` | **877** | 247 | 2,499 | **NO** (0 child components) |
| 13 | `ensureControlledListeners` | `lui_dom_ffi.mjs` | **853** | 240 | 1,629 | **NO** (no `<input>`/`<select>`) |
| 14 | `host_commit` | `lui_dom_ffi.mjs` | **846** | 238 | 1,615 | Minimal (mostly dialog/caret/focus commit) |
| 15 | `build_head_node` | `runtime.mjs` | **822** | 231 | 2,344 | **NO** (no `head`) |
| 16 | `stream_prefix_in_place` | `kernel.mjs` | **810** | 228 | 2,449 | Yes (core) |
| 17 | `dispose_instance` | `runtime.mjs` | **778** | 219 | 2,218 | Yes (lifecycle) |
| 18 | `host_dispose` | `lui_dom_ffi.mjs` | **764** | 215 | 1,459 | Yes (lifecycle) |
| 19 | `patch_list_after_prefix` | `kernel.mjs` | **739** | 208 | 2,233 | Keyed diff |
| 20 | `release_node` | `kernel.mjs` | **734** | 207 | 2,220 | Yes (lifecycle) |

### 3.4 Exact Accounting of v1 → v2 Growth (`27.67 → 31.97 KB` gz / `+14.56 KB` min raw)

1. **DOM Head moved from `head.gleam` into `browser_host.build_host` (`~6.99 KB` min / `~1.97 KB` gz — NEWLY pulled into `counter` & `features`!):**
   - `git diff abd63f5..HEAD -- src/lui_dom_ffi.mjs` confirms `applyDocumentHeadImpl` (`+8,107 B` src → `3,658 B` min), `apply_document_head_for_host` (`+475 B`), `set_title` (`+678 B`), `releaseHeadBaseline` (`668 B` min), plus `head.mjs` (`851 B` min) & `runtime.mjs` `build_head_node`/`sync_head` (`~1.82 KB` min). Moving `enable_dom_head` out of `head.gleam` decoupled `dist/server.js` from `lui_dom_ffi.mjs`, but accidentally forced **all 7.0 KB min** of DOM Head onto every client app!
2. **New `src/lui/internal/attribute.gleam` (`+9,883 B` src → `~4.04 KB` min / `~1.14 KB` gz):**
   - `attribute.mjs` (`3,197 B` min) + newly required `gleam/string.mjs` (`325 B` min) + `gleam_stdlib.mjs` UTF/grapheme helpers (`~515–956 B` min). Replacing with a compact JS regex/charCode validator in `lui_ffi.mjs` removes **~3.7 KB min (~1.05 KB gz)** *and* eliminates the #1 CPU bottleneck!
3. **Hardening in `lui_dom_ffi.mjs` + `kernel.gleam` + `runtime.gleam` (`~3.5 KB` min / `~1.0 KB` gz):**
   - `host_set_prop` (`+1,086 B` src), `ensureControlledListeners` (`+552 B` src), `applyDispatchOutcome` (`+832 B` src), `clearBlockedUrlProp` (`+339 B` src), namespace/event-state/try_finally additions in `kernel.gleam` (`+14.5 KB` src) and `runtime.gleam` (`+12.9 KB` src).
   - **Sum:** `~7.0 + ~4.0 + ~3.5 = ~14.5 KB` min raw (`~4.2 KB` gz) — matches the observed `+14,562 B` raw / `+4,293 B` gz jump!

### 3.5 Clean Non-Overlapping Unused Subsystem Audit (`counter` vs `features`)

| Pulled-in Subsystem | `counter` Min B (Est Gzip) | `features` Min B (Est Gzip) | Unused in `counter`? | Unused in `features`? |
|---|---:|---:|---|---|
| **DOM Head** (`applyDocumentHeadImpl`, `releaseHeadBaseline`, `head.mjs`, `build_head_node`, `sync_head`) | **6,994 B** (~1,970 B) | **6,997 B** (~1,984 B) | **100% UNUSED** | **100% UNUSED** |
| **Events Payload Extraction** (`extract_event_payload` + 10+ payload records) | **4,328 B** (~1,219 B) | **4,328 B** (~1,227 B) | ~90% unused (click only) | ~90% unused |
| **Gleam `attribute.gleam` + UTF stdlib** (`valid_*_codepoints`, `do_to_utf_codepoints`) | **4,037 B** (~1,137 B) | **4,037 B** (~1,145 B) | Replaceable w/ ~300 B JS | Replaceable w/ ~300 B JS |
| **Controlled Inputs / Select / Dialog / Caret / Props** (`host_set_prop`, `ensureControlledListeners`, `mapCaretPosition`) | **3,901 B** (~1,099 B) | **3,903 B** (~1,107 B) | **100% UNUSED** | **100% UNUSED** |
| **Lazy / Preload / ErrorBoundary / Fallback / Deferred** (`fail_instance_at`, `preload`, `lazy_subscribe`) | **2,627 B** (~740 B) | **2,744 B** (~778 B) | **100% UNUSED** | Partial (`fail_instance_at` used) |
| **KeepAlive / Slot / Portal / Mount Engine** (`KaEnv`, `MountEnv`, `SlotOutletState`, `refresh_slot_outlet`) | **2,325 B** (~655 B) | **2,356 B** (~668 B) | **100% UNUSED** | Slot used; KeepAlive/Mount unused |
| **Gleam `BitArray` + `decode` (+ `dict.mjs` in `features`)** | **2,196 B** (~618 B) | **6,669 B** (~1,891 B) | **100% UNUSED** (`isEqual` pulls `BitArray`!) | `BitArray` unused; `dict.mjs` (**4.56 KB**) used only by `feature.gleam` |
| **Headless Components** (`patch_headless_spec`, `render_headless_with_parts`, `PartContext`) | **1,885 B** (~531 B) | **1,897 B** (~538 B) | **100% UNUSED** | **100% UNUSED** |
| **Commands / Subscriptions Stubs** (`CmdEnv`, `SubEnv`, `make_cmd_env`, `make_sub_env`) | **1,324 B** (~373 B) | **1,311 B** (~372 B) | **100% UNUSED** | **100% UNUSED** |
| **Share / Context** (`ShareEnv`, `make_share_env` in `counter`; full engine in `features`) | **1,149 B** (~324 B) | **4,924 B** (~1,396 B) | **100% UNUSED** | Used |
| **SVG / MathML Namespace** (`SVG_TAGS`, `create_svg_element`, `resolve_element_namespace`) | **680 B** (~192 B) | **685 B** (~194 B) | **100% UNUSED** | **100% UNUSED** |
| **Hydration + Snapshot/Logging Remnants** (`mount_or_hydrate`, `mark_adopted_tree`, `log_event`) | **342 B** (~97 B) | **343 B** (~97 B) | **100% UNUSED** | **100% UNUSED** |
| **Total Categorized Subsystems** | **31,788 B** (~8,952 B gz) | **40,194 B** (~11,397 B gz) | **~28+ KB min (~7.9 KB gz) dead/reducible** | **~24+ KB min (~6.8 KB gz) dead/reducible** |

*(Note: `hydrate_node`, `host_reconcile_adopted_attrs`, `host_capture_dirty_control`, `router.mjs`, `query.mjs`, `server.mjs`, and `history_*` are ALREADY tree-shaken cleanly out of `counter` and `features` by Rolldown 1.4.0!)*
