# `lui` v3 Optimization Plan & Frozen Phase 3 Contract (Antigravity + GPT Astra)

> **Evidence Basis:** Clean HEAD `2af212f` (including `1c02daa`), Gleam `1.19.2` (`gleam.toml`: `target = "javascript"`, `gleam = ">= 1.14.0"`), empirical Chromium CDP CPU profiles, V8 heap snapshots, and Rolldown v1.4.0 VLQ sourcemap attribution in [`docs/v2-profile.md`](./v2-profile.md), official Gleam documentation in [`docs/gleam-reference.md`](./gleam-reference.md) (**C** = Conventions, Patterns & Anti-patterns; **E** = Externals Guide), and prior v2 audit invariants in [`docs/optimization-audit.md`](./optimization-audit.md).
>
> **Method:** Independent read-only source, codegen (`build/dev/javascript/`), and seam verification by Antigravity paired with **GPT Astra** (`openai-codex/gpt-6.2-astra`, `xhigh`). Note that historical v2 timing columns in `docs/v2-profile.md` come from `e86456a`, whereas CPU profiles, minified heap snapshots, and exact Rolldown totals come from `2af212f`; no v3 saving is measured yet, so all v3 targets below are explicitly marked **`[INFERENCE]`**.

---

## Executive Summary & Four Ground-Truth Corrections to the Draft Budget

We **approve Phase 3** as a strictly disjoint two-track execution (**Track 3A — GPT Sol** and **Track 3B — Antigravity Core**) with **four empirically verified corrections** that prevent over-budgeting or breaking frozen contracts:

1. **Prioritize validation first — highest independent ROI across CPU and bundle.**
   `attribute.gleam` UTF-codepoint list materialization (`string.to_utf_codepoints` + `ascii_lowercase` + redundant re-validation across `kernel.gleam`, `lui_dom_ffi.mjs`, and `host_reconcile_adopted_attrs`) accounts for **42.2%** of `rows:plain:create10k`, **41.6%** of `rows:component:create1k`, **30–32%** of `rows:*:hydrate`, **41.6–45.5%** of `headless:*:mount` (55–63.5% of JS), and **64.1%** of `headless:plain:hydrate`, plus **3,197 B** mapped minified in `attribute.mjs` (~4.0 KB with UTF/stdlib helpers). Replacing its internals with zero-allocation JS primitive validators in host-neutral `src/lui_ffi.mjs` (behind the existing `attribute.gleam` Gleam API) and enforcing a single checked writer per browser path delivers the largest single speed + bundle win while keeping `dist/server.js` 100% DOM-free.
2. **Replace browser event attachment via per-root `BrowserOps` — do NOT mutate `renderer.Host` or `HostEventRecord`.**
   Unowned `src/lui/testing/test_host.gleam:104-149,665-677` constructs `renderer.Host` directly and dispatches `HostEventRecord`. Instead of altering `Host` or duck-typing records, bind an immutable, labelled Gleam `ElementEvents(h)` value directly onto the browser DOM expando via a per-root `BrowserOps(h)` adapter, dispatched by three module-level Gleam functions (`live_event_names`, `live_event_options`, `dispatch_live_event`). This eliminates per-element `Some` (88 B) + `Ref` (16 B) + 2-tuple (36 B) + 2 closures (56 B) + V8 `Context` (24 B) = **220 B/evented-el (440 B/row = ~4.20 MiB gross @ 10k)** while keeping public `Host` and `TestHost` 100% intact.
3. **Eliminate the *reason* ordinary instances allocate `inst.extra` — and fix two heap accounting traps.**
   - `ViewContext` (`src/lui/view.gleam:253-260`), `PartContext` (`src/lui/component.gleam:141-149`), and `UpdateContext` (`src/lui/component.gleam:36-38`) are all **`pub opaque type`**. Adding private live variants backed by a constructor-less external `ffi.ContextInstance` removes the 3 per-instance closures, closure `Context`, `ViewContext` cache, and `Object.create(null)` dictionary from all 10k ordinary component rows (**~224 B/row = ~2.14 MiB @ 10k**).
   - **`EMPTY_VEC` is ALREADY shipped** (`src/lui_ffi.mjs:17,93-95`; `src/lui/internal/kernel.gleam:2561-2611`), and in `plain_row` only 2 of 8 elements (`span`, final `td`) are childless (the other 20k `Array`s in the 80k count were the `#(scope, events)` 2-tuples!). **Budget 0 MiB** for empty-children sharing.
   - **Signed `perRowComponentBytesAt10k` math:** Removing 224 B/row from `lui-component` **while also** replacing `MountedElement.key: Option(String)` (`Some[0]` 88 B) with a labelled `NoKey | Keyed(value: String)` (~16 B, saving ~72 B/row on **`lui-plain` only**, since `lui-component` keys `MountedChild.key: String`) mathematically predicts `290 − 224 + 72 ≈ 138 B/row` (target **125–170 B/row**), NOT 64 B/row — because `lui-plain` itself becomes leaner than v1!
4. **Do NOT budget a 1.97 KB gzip DOM Head bundle saving under the frozen synchronous `Host` contract.**
   `src/lui/head.gleam` is unowned and only calls `ffi.register_head_engine(fold_head_tree, resolved_signature)`. Meanwhile `browser_host.build_host` (`src/lui/html/browser_host.gleam:203-254`) synchronously wires `Host.apply_head -> enable_dom_head + apply_document_head_for_host`, and `test/review_regressions_test.gleam:251-266` directly applies a raw `ResolvedHead` to `browser_host.make_host(container)`. Moving DOM head into a neutral registrar would violate DOM-free `dist/server.js`; making it async breaks synchronous commit/disposal; `/*#__PURE__*/` on registrations is forbidden. Therefore **zero DOM Head DCE is credited in Phase 3** (bundle savings come honestly from `attribute.gleam` JS migration and cutting `component.preload` out of `counter`).

---

## Non-Negotiable Rules

### Rule #1 — 100% Gleam Official Docs Compliance (`docs/gleam-reference.md`)
- **NEVER** mutate compiled Gleam `CustomType` instances in JavaScript (`docs/gleam-reference.md` E §7.4).
- **NEVER** read undocumented compiled internals (`opt[0]`, `instanceof Some`, `NonEmpty`/`.head`/`.tail`, `new Ok`/`new Error`, `CustomType` + `Object.keys` reflection).
- **NEVER** duck-type JS objects/classes as Gleam records (`FastViewContext`, `FastEventRecord`, etc.).
- **NEVER** use `undefined` as an absence sentinel for generic `Option(a)` (`Some(Nil)` is `undefined` in JS).
- **ONLY allowed FFI patterns:**
  1. Constructor-less opaque external types (`pub type Foo`) owned and manipulated exclusively by JS (E §§3–4),
  2. Primitive `String` / `Int` / `Float` / `Bool` / `Nil` and immutable tuple externals (E §7.4),
  3. Official Gleam v1.13+ functional interop APIs (`List$*`, `Result$*`, `Option$*`, `TypeName$*`) and regular compiled Gleam module exports (E §§7.3–7.4).

### Rule #2 — Zero Correctness or Compatibility Regressions
Preserve ALL **108 existing tests** unchanged + ALL P1/P2 invariants from `docs/optimization-audit.md` and `1c02daa`:
- Identical HTML & SVG tag/attribute/style/data/URL validation across SSR, DOM, `head.gleam`, and `TestHost` (including ASCII case-folding, `data-eui` rejection, HTML PCEN ranges, per-plane supplementary noncharacters, SVG single-colon grammar, grapheme-exact `data-` length and `--` custom property prefix drop).
- Feature swap identity (`object_identity_token` on local sync/lazy features, excluded from serialized SSR/hydrate paths).
- Cold `router.render_stack` keep-alive auto-registration via `view.keep_alive_when`.
- Hydration: stale ordinary SSR attr/style removal, HTML custom-element (`Html` namespace + `tag.includes("-")`) undeclared attr/style & interleaved light-DOM preservation (never applied to SVG tags), pre-hydration dirty form-control preservation (`<input>`, `<textarea>`, `<select>`/`<option>` with `multiple`/`size`/`optgroup`/`disabled`), `<foreignObject>` & nested `<svg>` namespace switching, discarding saved SSR state when `state_codec == None`.
- **100% DOM-free `dist/server.js`**: zero `lui_dom_ffi.mjs` contribution across the entire static and dynamic chunk closure of `dist/server.js`.
- Nested-root delegated & direct event isolation (`node.__lui_ev_owner === state`), explicit 3-mode event storage (never mutating Gleam objects in `host_remove_event`), `hops === 0`, `try_finally` flush/dispatch recovery.
- Direct-listener and open-dialog $O(1)$/$O(N)$ teardown (zero $O(N^2)$ root scans).
- Zero edits to unowned files (`head.gleam`, `feature.gleam`, `router.gleam`, `route.gleam`, `query.gleam`, `virtualizer.gleam`, `testing/*`, `html/subscription.gleam`, `bench/*`, `src/lui.gleam`, `test/*`).

---

## 1. Hotspot-by-Hotspot Compliant v3 Designs

### Hotspot 1 (P0): `attribute.gleam` Validation (41.6%–64.1% CPU, ~3.2–4.0 KB min bundle)

**Root Cause Verified:** `src/lui/internal/attribute.gleam:13-129,321-374` converts every tag/attribute/style string via `string.to_utf_codepoints` (allocating `Array.from` + mapped linked-list `NonEmpty` cons cells via `gleam_stdlib`), and `valid_attribute_name` / `url_attribute` run `ascii_lowercase` beforehand. Furthermore, `kernel.gleam`, `lui_dom_ffi.mjs:create_element`/`set_attr`, and `host_reconcile_adopted_attrs` re-validate the same strings 2–6× across mount and hydrate.

**Approved v3 Design:**
1. **JS-only primitive validators in `src/lui_ffi.mjs` (Track 3B), bound by `src/lui/internal/attribute.gleam` (Track 3A):**
   - `gleam.toml` targets JavaScript only; Gleam E §§2, 7 explicitly permits bodyless target-specific externals, avoiding a duplicate pure-Gleam security policy.
   - Must live in host-neutral `src/lui_ffi.mjs` — **never** `src/lui_dom_ffi.mjs` — because `server.gleam`, `head.gleam`, and `renderer.gleam` import `attribute.gleam` without a browser.
   - Implement allocation-free ASCII `charCodeAt` fast loops; advance by full Unicode codepoint (`codePointAt` + surrogate pair stride) wherever the policy inspects codepoints. Compare against ASCII literals (`"data-eui"`, `"href"`, `"src"`, `"action"`, `"formaction"`, `"xlink:href"`, `"data"`, `"to"`, `"from"`, `"by"`, `"values"`) via bitmask/charCode without allocating a lowercase copy.
   - **Exact grammar & edge-case parity:**
     - Preserve HTML PCEN ranges, supplementary noncharacter rejection (`(cp & 0xffff) >= 0xfffe`), C0/C1 controls, HTML multiple separated colons vs SVG at-most-one colon with legal segment starts (do NOT unify with a generic XML regex; do NOT use JS `/i` Unicode folding).
     - **Grapheme-exact parity** (`attribute.gleam:53-59,89-95`): `valid_data_attribute` uses `string.length(name) > 5` (graphemes) and `valid_style_name` uses `string.drop_start(name, 2)` (graphemes). Fast-path pure ASCII (`code < 0x80` after `"data-"` or `"--"`); when a non-ASCII code unit follows the prefix, delegate boundary counting/dropping to `length` / `drop_start` imported from `../gleam_stdlib/gleam/string.mjs` (verified exported in `build/dev/javascript/gleam_stdlib/gleam/string.mjs:16,50,225`) so both `Intl.Segmenter` and its fallback match HEAD bit-for-bit.
   - **No cache initially:** ASCII `charCodeAt` checks on `"tr"`, `"td"`, `"id"`, `"class"` take nanoseconds with zero allocation; a `Map` adds hashing and retains caller strings. Revisit only if post-v3 profiles show residual validator cost (and never cache URL values).
2. **Single checked writer per browser path (NEVER an unchecked export):**
   - Public VNodes can bypass `html.*` helpers, so **no** `set_attr_unchecked`, `create_unchecked`, or global trusted-host flag is permitted.
   - Instead, assign one checked authority per path:
     - **Browser create:** `BrowserOps.create_checked(ns, tag)` validates once inside `lui_dom_ffi.mjs:host_create_checked`, returning `ElementCreation$Created(dom)` or `ElementCreation$InvalidTag()` (kernel still emits `"view"` / `"Invalid tag name: ..."` on `InvalidTag`). Standalone exported `create_element`/`create_svg_element` retain their existing validation + error throws.
     - **Browser attrs:** `BrowserOps.write_attr(dom, name, value, had_old)` validates once inside `lui_dom_ffi.mjs:host_write_runtime_attr`; invalid name is a no-op, blocked URL omits when `!had_old` and removes (including `xlink:href` NS) when `had_old`. Standalone `set_attr` retains its existing blocked-URL removal behavior.
     - **Browser attr removals & styles:** `lui_dom_ffi.mjs:remove_attr`, `set_style`, and `remove_style` already validate (`lui_dom_ffi.mjs:517-567`), so when `tree.browser_ops` is `Some(_)`, `kernel.gleam` calls `host.remove_attr`/`host.set_style`/`host.remove_style` directly without redundant pre-validation.
     - **Generic / custom / `TestHost`:** `kernel.gleam` retains full pre-validation (never sends invalid writes to arbitrary hosts).
     - **Controlled / `ErasedProp` properties:** Keep both kernel and DOM checks on unwrapped values (an `ErasedProp` can carry a blocked URL string) and retain `clearBlockedUrlProp`.

---

### Hotspot 2 (P0): Browser Event Attachment, V8 `Some[0]` Trap & `MountedElement` Layout (+4.81 MiB @ 10k)

**Root Cause Verified:**
- On HEAD, every event-bearing element (`20k` `<a>`s @ 10k) retains `MountedElement.event_state = Some(ev_ref)` (`12 + 76 = 88 B` because `class Some` sets numeric `this[0]`, triggering V8's 76 B `HOLEY_ELEMENTS` backing array!) + `Ref` (`16 B`) + `#(scope, events)` 2-tuple (`36 B`) + 2 closures (`56 B`) + V8 `Context` (`24 B`) = **220 B/evented-el (440 B/row = 4.20 MiB gross @ 10k)**, plus `HostEventRecord` (`24 B`).
- `MountedElement.key: Option(String)` hits the same 88 B `Some[0]` trap on all 10k `<tr>`s in `lui-plain` (`0.84 MiB`).
- `MountedElement` grew 12 → 14 fields (`+0.61 MiB` across 80k elements).
- Verified: `EMPTY_VEC` is **already shipped** (`src/lui_ffi.mjs:17,93-95`; `kernel.gleam:2561-2611`) — budget **0 MiB** for empty children.

**Approved v3 Design:**
1. **Immutable labelled `ElementEvents(h)` binding for browser hosts (replaces BOTH `events` and `event_state` on `MountedElement`):**
   - Replace `MountedElement`'s two fields (`events`, `event_state`) with a single `events: ElementEvents(host_node)` field (shrinking `MountedElement` from **14 → 13 fields**, ~0.31 MiB across 80k elements if V8 drops a slot).
   - `ElementEvents(h)` has 4 explicit variants:
     - `NoEvents` (nullary singleton — 0 allocation for elements with no handlers)
     - `BrowserEvents(tree: Tree(h), owner: Instance(h), handlers: List(EventHandler(Erased)))` (labelled fields → named JS properties, NO numeric `[0]` backing array, NO closures, NO `Ref`, NO tuple, NO `Some`, NO `HostEventRecord`!)
     - `RecordEvents(handlers: List(EventHandler(Erased)), state: EventRecordState(h))` (preserves exact HEAD behavior for generic/custom hosts with `set_event_record: Some(_)`, including `TestHost`)
     - `IndividualEvents(handlers: List(EventHandler(Erased)))` (preserves exact HEAD behavior for hosts with `set_event_record: None`)
   - On browser hosts, `BrowserOps.bind_events(dom, binding, names_changed)` stores the **same immutable `BrowserEvents` object** on `dom.__lui_ev` alongside `dom.__lui_ev_owner = state` and an explicit 3-value `dom.__lui_ev_mode` (`EV_MODE_MAP = 0`, `EV_MODE_RECORD = 1`, `EV_MODE_LIVE = 2`).
   - Three module-level Gleam functions in `kernel.gleam` (`live_event_names`, `live_event_options`, `dispatch_live_event`) are imported directly by `lui_dom_ffi.mjs` from `./lui/internal/kernel.mjs` (verified acyclic DAG: `browser_host → lui_dom_ffi → kernel`; `dist/server.js` never touches `lui_dom_ffi.mjs`).
   - **Patching invariant:** If `ffi.identical(old_owner, dispatch_scope) && ffi.identical(old_handlers, new_handlers)`, skip `bind_events` completely. Otherwise build a new `BrowserEvents` and call `bind_events(dom, binding, !same_event_names(old_handlers, new_handlers))`. `host_bind_live_events` ALWAYS updates `node.__lui_ev = binding` synchronously (so changed closures/owners/options take effect even when event names are unchanged), and ONLY reconciles native delegated/direct listeners when `namesChanged || prevOwner !== state || prevMode !== EV_MODE_LIVE`.
   - **Explicit 3-mode isolation (`lui_dom_ffi.mjs`):** Replace `__lui_ev_is_record` boolean checks everywhere (`invokeNodeHandler`, `host_set_event`, `host_remove_event`, `host_clear_events`, `host_set_event_record`, `host_remove_node`, `host_clear_children`, `host_dispose`, `remove_node`) with `__lui_ev_mode`. `host_remove_event` MUST ONLY `delete evStore[evType]` when `node.__lui_ev_mode === EV_MODE_MAP` so it can NEVER mutate a Gleam `ElementEvents` or `HostEventRecord`! All delegated and direct dispatch paths still check `node.__lui_ev_owner === state`, preserve `try_finally`, stop at `state.container`, and share one unified `applyDispatchOutcome` pipeline.
2. **Labelled internal `ElementKey` (`NoKey | Keyed(value: String)`):**
   - Verified against Gleam `1.19.2` compiled output (`kernel.mjs:575-618,731-736`; `view.mjs:111-119`): single-field labelled variants emit `this.value = value` (named property, ~16 B, zero `HOLEY_ELEMENTS` array), whereas `Some` emits `this[0] = $0` (88 B).
   - Replace `MountedElement.key: Option(String)` with private `ElementKey { NoKey Keyed(value: String) }`. Keep `NoKey` distinct from `Keyed("")` (`Some("")`). Compare directly against public VNode `Option(String)` without allocating wrappers during diffing. Saves **~0.69 MiB** on `lui-plain` @ 10k (`~72 B/row`) with 100% pure Gleam.
   - Reject moving all `MountedElement` fields into an external JS object for v3 (already named properties; typed pattern matching stays fast and safe).

---

### Hotspot 3 (P0): `LuiInstance.extra` Dictionary + Cached `ViewContext` (+224 B/row = +2.14 MiB @ 10k)

**Root Cause Verified:**
- `LuiInstance.extra` already starts `undefined` (`src/lui_ffi.mjs:922`), but `runtime.gleam:2355-2390` caches a 3-closure `ViewContext` (or `PartContext`) inside `inst.extra = Object.create(null)`, forcing an 80 B dictionary + 12 B shell + 28 B `ViewContext` + 84 B closures + 20 B closure `Context` = **224 B/row** on all 10k `RowComponent`s!
- Verified: `ViewContext` (`src/lui/view.gleam:253`), `PartContext` (`src/lui/component.gleam:141`), and `UpdateContext` (`src/lui/component.gleam:36`) are ALL **`pub opaque type`**.

**Approved v3 Design:**
1. **Zero-closure live variants on all three opaque context types:**
   - Move canonical constructor-less `pub type Instance(host_node)` + `pub type ContextInstance` + `@external` `instance_context(instance: Instance(h)) -> ContextInstance` into `src/lui/internal/ffi.gleam`, and keep `pub type Instance(host_node) = ffi.Instance(host_node)` alias in `src/lui/internal/kernel.gleam` (avoids any `view → kernel → view` cycle while staying 100% type-safe).
   - Keep existing callback-based constructors (`view.make_context`, `component.make_part_context`, `component.make_update_context`) unchanged for SSR (`server.gleam`) and `testing/scene.gleam`.
   - Add private live variants:
     - `view.ViewContext(msg)`: `LiveViewContext(instance: ffi.ContextInstance)` via `pub fn make_live_context(instance: ffi.ContextInstance) -> ViewContext(msg)`
     - `component.PartContext(msg)`: `LivePartContext(instance: ffi.ContextInstance)` via `pub fn make_live_part_context(instance: ffi.ContextInstance) -> PartContext(msg)`
     - `component.UpdateContext(props)`: `LiveUpdateContext(props: props, instance: ffi.ContextInstance)` via `pub fn make_live_update_context(props: props, instance: ffi.ContextInstance) -> UpdateContext(props)` (captures `props` value for that update so later mutations to `inst.props` are never observed!).
   - Live accessors dispatch directly on `instance` via `ffi` (`ctx_instance_id`, `ctx_instance_depth`, `ctx_instance_path`, `call_share_read`, `call_cmd_is_running`). `runtime.gleam` constructs a transient young-gen `LiveViewContext` / `LivePartContext` / `LiveUpdateContext` per render/update and **stops caching contexts in `inst.extra`** — 0 closures, 0 `Context`, 0 retained bytes per row! (Escaped contexts held by user code continue to work.)
2. **Promote hot boolean/presence state to `LuiInstance.flags` bitmask & replace cold `Object.create(null)` with monomorphic `LuiExtra`:**
   - Free flag bits (`1 << 12`+ verified unused across all engines):
     - `f_ns_svg = 4096` (`1 << 12`): `0 = Html`, `1 = Svg` (eliminates `"namespace"` from `inst.extra` and `Some` boxing on every child/headless patch!).
     - `f_failed = 8192` (`1 << 13`): failed state flag (eliminates `"failed"` presence checks from `inst.extra`; failure reason stored in `extra.failureReason` when `f_failed` is set so `Some("")` remains distinct from `None`).
     - `f_has_last_parts = 16384` (`1 << 14`): explicit presence bit for headless `lastParts` (preserves `Some(Nil)` where JS payload is `undefined`!).
   - Replace `Object.create(null)` in `getExtra(inst)` (`src/lui_ffi.mjs:927-934`) with a lazy monomorphic `class LuiExtra` having fixed named fields for all known cold slots (`path`, `pathPrefix`, `fallback`, `onFailure`, `failureReason`, `headlessRender`, `lastParts`, `lazyUnsub`, `mountCursor`, `parentAnchor`, `parentAnchorUp`, `stateCodec`, `slots`, `slotOutlets`, `refs`, `children`, `keptChildren`, `keptBacklink`, `activeSubs`, `runningCmds`, `readBindings`, `sharedChannels`) + a lazy `custom: Map | null` fallback for any arbitrary generic string key — with explicit presence tracking for generic `Option(a)` slots (`Some(Nil)` ≠ `None`).
   - All readers/writers across `lui_ffi.mjs`, `kernel.gleam`, `runtime.gleam`, and the 4 engines (`share_engine`, `cmd_engine`, `sub_engine`, `keep_alive_engine`) MUST agree on one authoritative location per field.
   - Result: on ordinary `RowComponent` instances, `inst.extra` stays `undefined` forever — eliminating **all 224 B/row (`2.14 MiB` @ 10k)**. (Note: parent `onEmit` lambda in `rows_bench.gleam` stays 28 B/row since benchmarks are unowned.)

---

### Hotspot 4 (P0): Rolldown Bundle Size (`counter` 31.97 KB gz, `features` 35.65 KB gz)

**Honest Audit & Verdicts:**
1. **DOM Head (~6.99 KB min / ~1.97 KB gz) — ZERO credit in Phase 3 (architectural ceiling under frozen contracts):**
   - `head.gleam` is unowned and only registers `(fold_head_tree, resolved_signature)` with neutral `lui_ffi.mjs`.
   - `browser_host.build_host` statically references `enable_dom_head` + `apply_document_head_for_host`, and `test/review_regressions_test.gleam:251-266` directly passes a raw `ResolvedHead` to `browser_host.make_host(container).apply_head(raw)`.
   - Keeping `dist/server.js` DOM-free + keeping `apply_head` synchronous + preserving unowned `head.gleam` and `test/review_regressions_test.gleam` means `applyDocumentHeadImpl` cannot be tree-shaken out of `browser_host` in Phase 3 without changing the public entrypoint/host architecture (a post-v3 architectural option, e.g., an optional `browser_host.mount_with_head` or explicit head plugin, NOT silently breaking `make_host`).
2. **`attribute.gleam` → JS primitive validators in `src/lui_ffi.mjs` — APPROVE (biggest real bundle win):**
   - Removes **3,197 B** mapped minified `attribute.mjs` + unused `do_to_utf_codepoints`/`string_to_codepoint_integer_list` helpers, offset by compact JS validators + retained `gleam/string.{length,drop_start}` for non-ASCII grapheme boundaries.
   - **`[INFERENCE]`** Net saving: **~1.5–2.8 KB minified (~0.4–0.8 KB gzip)** on both `counter` and `features`.
3. **`component.preload` / `lazy_subscribe` edge cut — APPROVE (`counter`-only win):**
   - `LazyComponent` (`src/lui/component.gleam:178-188`) is `pub opaque type` and only constructed by `component.lazy_load`.
   - Store a shared unbound `subscribe` function field on `LazyComponent` inside `lazy_load` (`subscribe: do_lazy_subscribe`), and have `component.lazy_subscribe(lazy_comp, on_settled)` dispatch `lazy_comp.subscribe(lazy_comp, on_settled)`!
   - When an app never calls `lazy_load` (like `counter`), Rolldown sees `runtime.gleam`'s `component.lazy_subscribe` call no longer statically references `preload` or `do_lazy_subscribe`, allowing **~2.1 KB unmin / ~0.7–1.0 KB min (~0.25–0.35 KB gz)** of `preload` + waiter logic to tree-shake cleanly out of `counter`! (`features` genuinely calls `provide_async` → `lazy_load`, so it retains `preload`.)
   - Preserves deduplication, throwing-loader `try_call` safety (`1c02daa`), synchronous settlement, failure retry, and idempotent unsubscribe with zero per-handle closures.
4. **Retained subsystems (ZERO credit — do NOT break correctness):**
   - `BitArray` via `prelude.isEqual`: required for structural `a == b` on arbitrary erased props/lazy deps; never replace with `Object.keys` reflection or pointer-only equality. (Still replace internal `Namespace == Namespace` and `list.contains` on strings with zero-alloc concrete helpers for CPU, even though `isEqual` stays reachable via `fast_equal_erased`.)
   - `extract_event_payload`, `host_set_prop` / controlled inputs, `fail_instance_at`, `KeepAlive` / Slots / Headless / Cmd / Sub / Share: retain all public behavior and fallbacks; guard expensive env construction on empty registries if measured, never mark side-effectful registrations `/*#__PURE__*/`.
   - Hydration (`hydrate_node`, `host_reconcile_adopted_attrs`, `host_capture_dirty_control`, and new `AdoptionOps`) is **already tree-shaken out** of `counter` and `features` — keep `AdoptionOps` strictly inside `make_browser_adoption` (NEVER constructed in `mount_with`).

---

### Hotspot 5 (P1): Residual CPU (`select`/`swap`, `owner-readers:open`, `hydrate`, `clear1k`)

1. **`select` / `swap` (`runtime.gleam:1409-1528,1705-1718`):**
   - **Single identity check + zero `Ok` boxing in `props_equal`:** HEAD calls `identical_erased` in `props_equal`, then on default `None` calls `fast_equal_erased` (redundant second identity check) and allocates fresh `Ok(True)`/`Ok(False)`. Fix: check `ffi.identical_erased(old_props, new_props)` once; on default `None`, evaluate `old_props == new_props` directly and return shared module constants `const eq_true = Ok(True)` / `const eq_false = Ok(False)` (or branch inline into the continuation). Keep `try_call2` + `"props_equal"` failure phase for custom `Some(eq)` comparators.
   - **Cheap `inst_update_callbacks` & zero `extra` probes in `patch_child_spec`/`patch_resolved_child`:** Preserve ordering (refresh callbacks BEFORE deferred/failed/props checks). Make `inst_update_callbacks` fast when `fallback`/`onFailure` are absent both before and after (`inst.extra === undefined`), while still updating `onEmit` and clearing removed `fallback`/`onFailure`. Check `f_failed` and `f_ns_svg` via bitmask flags instead of `inst_extra_opt`. Skip redundant `compDef` store if `ffi.identical`.
2. **`owner-readers:open` (`runtime.gleam:1613-1703`, `kernel.gleam:3822-3870,4048-4178`, `share_engine.gleam:205-235`):**
   - Verified: `view.read_or` (`src/lui/view.gleam:350-359`) **already** matches `ctx.read_shared` directly (no double-rebox bug left).
   - Eliminate `inst_extra_opt` `Some` boxing on hot paths: `f_failed` / `f_ns_svg` flags + direct `inst_headless_render` / `inst_last_parts` accessors (with `f_has_last_parts` flag for `Some(Nil)` safety) + no `viewContext`/`partContext` cache lookup.
   - In `share_engine.gleam:205-235`, avoid copying bound map values into a fresh `Vec` on every read if bound-channel lookup stays hot; preserve nearest-owner lookup and present `Nil`.
   - **Already-matched prefix fast path in `stream_prefix_in_place` (`kernel.gleam:4048-4178`):** When `stream_prefix_in_place` already verified an element or non-deferred child matches in key+kind+token, dispatch directly into a specialized matched-patch entry avoiding repeated `same_key_kind`, `patch_ignores_anchor`, and `needs_rebind_after_patch` work. Keep the full anchored slow path for deferred children, fragments, lazy wrappers, slots, keep-alive, empty↔live transitions, and mismatches. Never infer same tag/namespace from same key.
   - Replace `Namespace == Namespace` with pattern-matched `same_namespace(a, b)` and `list.contains` on small `String` lists with a direct string-equality loop (avoiding `isEqual` dispatch overhead).
3. **Hydration (`kernel.gleam:2754-2951`, `lui_dom_ffi.mjs:738-750,1057-1179`):**
   - **Single-pass all-or-decline `AdoptionOps.try_apply`:**
     - Always call `hooks.capture_dirty_control(dom, tag)` FIRST (preserving `<input>`/`<textarea>`/`<select>`/`<option>` dirty state).
     - On browser adoption, call `adoption.try_apply(dom, el_ns, class_name, attrs, styles)`.
     - Inside `lui_dom_ffi.mjs:host_try_apply_adopted`:
       - **Decline immediately (`return false`) with ZERO writes/removals** if: actual DOM namespace mismatches `ns`; element is an HTML custom element (`!isSvg && tag.includes("-")`); `attrs` contains any `Property` or `RefKey` (anything where `!Attr$isAttribute(a)`); `attrs` contains raw `"class"` or `"style"` (ASCII case-insensitive) or `xlink:href` or duplicate names; or `styles` has ambiguous/non-plain CSS normalization or priorities (`!important`).
       - Otherwise, validate every client attr/style name (using `valid_attribute_name_js`, `url_attribute_js`, `is_blocked_url`, `valid_style_name_js`) and reconcile + apply in ONE pass:
         - Fast-path clean/small elements with **zero `Set` / `Array` allocations** (exact coverage check of names, values, class, and styles — NEVER count-only equality!).
         - Bound linear scans to small attr/style counts (e.g., ≤ 8); lazily allocate a `Set`/`Map` only above the threshold so large elements never go quadratic.
         - Remove stale ordinary DOM attrs/styles and write changed/missing ones directly, then return `true`.
     - When `try_apply` returns `true`, `kernel.gleam` skips `hooks.reconcile_adopted_attrs`, `host.set_class`, `apply_initial_attrs` (knowing `refs == []` and `has_prop == False`), AND `apply_initial_styles`! When `false`, `kernel.gleam` executes the exact canonical path unchanged.
   - **Zero-allocation browser cursor traversal (`AdoptionOps.first_or_end` / `next_or_end`):**
     - `first_child_or_end(node, end)` returns `node.firstChild ?? end`; `next_sibling_or_end(node, end)` returns `node.nextSibling ?? end`.
     - Pass the cursor's `parent_dom` as `end`! Because a DOM tree is acyclic, `parent_dom` can NEVER be its own `firstChild` or a `nextSibling` of any of its children. Comparing `ffi.identical(cur, parent_dom)` detects end-of-siblings with **zero `Option$Some` allocations**, **zero `null`/`undefined` crossing as `h`**, and 100% Gleam type safety!
     - Store a raw-browser cursor mode in `HydrationCursor` so comment skipping, sibling search, text matching, drain, and cursor advance stay unboxed end-to-end; convert to `Option(h)` only at generic anchor boundaries (including fallback handling at `runtime.gleam:2146-2164`). Never re-wrap `next_or_end` into `Some`.
4. **`clear1k` (`rows: lui-lazy:clear1k`) — NO generic bulk-release shortcut:**
   - Confirmed: `host_clear_children` (`parent.textContent = ""`) is **91.6% self-time** and JS release is only **1.9%** (~0.04 ms); v1's 0.5 ms median was a bimodal Blink sample artifact (`[2, 0.4, 0.5, 1.9, 0.4]` vs v2 `[2, 2, 2, 2.1, 2.1]`).
   - Do **not** add a bulk-release shortcut that skips child disposal, mounts/subs/cmds teardown, refs/direct-listeners/dialogs cleanup, or KeepAlive parking.

---

## 2. FROZEN Phase 3 Cross-Track Interface Contract

> **Freeze Rule:** Everything in this section is the **complete, frozen cross-track ABI** between Track 3A and Track 3B. Every existing cross-track import, public facade, JS export/alias, constructor, label, argument order, and return type NOT explicitly modified below remains **identical to HEAD `2af212f`**. Neither track may edit unowned files, tests, or `rolldown.config.mjs`, and neither track should run `gleam build`/`gleam test` concurrently during parallel Phase 3 edits (full build/test runs in Phase 4 integration).

### 2.1 Strictly Disjoint File Ownership (ZERO Overlap)

| Track | Owner | Exclusively Owned Files | Forbidden Files |
|---|---|---|---|
| **Track 3A** | **GPT Sol** (`openai-codex/gpt-6.2-sol`, `high`) | `src/lui/internal/attribute.gleam`, `src/lui/html.gleam`, `src/lui/html/server.gleam`, `src/lui/html/hydrate.gleam`, `src/lui/html/browser_host.gleam`, `src/lui_dom_ffi.mjs` | All Track 3B files + all Unowned files |
| **Track 3B** | **Antigravity Core Engineer** | `src/lui/internal/kernel.gleam`, `src/lui/internal/runtime.gleam`, `src/lui/internal/ffi.gleam`, `src/lui/internal/share_engine.gleam`, `src/lui/internal/keep_alive_engine.gleam`, `src/lui/internal/cmd_engine.gleam`, `src/lui/internal/sub_engine.gleam`, `src/lui/internal/mount_engine.gleam`, `src/lui/view.gleam`, `src/lui/component.gleam`, `src/lui/renderer.gleam`, `src/lui_ffi.mjs` | All Track 3A files + all Unowned files |
| **Unowned (Read-Only)** | Phase 4 only | `src/lui.gleam`, `src/lui/head.gleam`, `src/lui/feature.gleam`, `src/lui/router.gleam`, `src/lui/route.gleam`, `src/lui/query.gleam`, `src/lui/virtualizer.gleam`, `src/lui/step.gleam`, `src/lui/command.gleam`, `src/lui/subscription.gleam`, `src/lui/mount.gleam`, `src/lui/validation.gleam`, `src/lui/html/subscription.gleam`, `src/lui/testing/*`, `src/lui/bench/*`, `test/*`, `benchmark/*`, `rolldown.config.mjs`, `gleam.toml`, `package.json` | Neither 3A nor 3B may edit |

---

### 2.2 Seam A & B: Validation & Neutral SSR Services (`lui_ffi.mjs` ↔ `attribute.gleam` / `lui_dom_ffi.mjs` / `server.gleam` / `hydrate.gleam`)

**Track 3B exports in `src/lui_ffi.mjs`** (pure DOM-free JS, total on typed `Boolean`/`String` inputs, returns primitive JS `boolean`, never throws on invalid names, never imports `lui_dom_ffi.mjs` or `attribute.mjs`):

```javascript
// May import ONLY for non-ASCII grapheme slow paths in valid_style_name_js / valid_data_attribute_js:
import {
  length as graphemeLength,
  drop_start as dropGraphemes,
} from "../gleam_stdlib/gleam/string.mjs";

export function valid_tag_name_js(svg, name) { /* -> boolean */ }
export function valid_attribute_name_js(svg, name) { /* -> boolean */ }
export function valid_style_name_js(name) { /* -> boolean */ }
export function valid_data_attribute_js(name) { /* -> boolean */ }
export function url_attribute_js(svg, name) { /* -> boolean */ }
```

**Track 3A implements `src/lui/internal/attribute.gleam`** (exact complete public surface — preserves 100% compatibility with `kernel.gleam`, `runtime.gleam`, `renderer.gleam`, `server.gleam`, unowned `head.gleam`, `lui_dom_ffi.mjs`, and `test/review_regressions_test.gleam`):

```gleam
pub type Namespace {
  Html
  Svg
}

fn is_svg(ns: Namespace) -> Bool {
  case ns {
    Html -> False
    Svg -> True
  }
}

@external(javascript, "../../lui_ffi.mjs", "valid_tag_name_js")
fn valid_tag_name_js(svg: Bool, name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "valid_attribute_name_js")
fn valid_attribute_name_js(svg: Bool, name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "valid_style_name_js")
pub fn valid_style_name(name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "valid_data_attribute_js")
pub fn valid_data_attribute(name: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "url_attribute_js")
fn url_attribute_js(svg: Bool, name: String) -> Bool

pub fn valid_tag_name(namespace: Namespace, name: String) -> Bool {
  valid_tag_name_js(is_svg(namespace), name)
}

pub fn valid_attribute_name(namespace: Namespace, name: String) -> Bool {
  valid_attribute_name_js(is_svg(namespace), name)
}

pub fn url_attribute(namespace: Namespace, name: String) -> Bool {
  url_attribute_js(is_svg(namespace), name)
}
```

- `src/lui_dom_ffi.mjs` (3A) may import `{ valid_tag_name_js, valid_attribute_name_js, valid_style_name_js, valid_data_attribute_js, url_attribute_js, is_blocked_url }` directly from `./lui_ffi.mjs` (passing `Boolean` `isSvg` derived from `node.namespaceURI === SVG_NS` or `Namespace$isSvg(ns)` from `./lui/internal/attribute.mjs`).
- **Unchanged neutral SSR/hydrate wire exports in `src/lui_ffi.mjs`** (3B preserves verbatim; 3A `server.gleam` & `hydrate.gleam` consume verbatim):
  - `escape_html_text(str: String) -> String`
  - `escape_html_attr(str: String) -> String`
  - `is_blocked_url(value: String) -> Bool`
  - `encode_ssr_state(rootKey: String, isStatic: Bool, statesMap: MutMap(String, Erased), deferredVec: Vec(String)) -> String`
  - `decode_ssr_state(rawJson: String) -> Result(#(String, Bool, MutMap(String, Erased), MutSet(String)), String)`
- **Unchanged Track 3B helpers consumed by `server.gleam`:** `kernel.{child_segment, slot_path_prefix, resolve_element_namespace, child_namespace_for}`, `view.{make_context, normalize_children, is_void_tag}`, `component.{make_part_context, lazy_state}`, `ffi.{unsafe_coerce, vec_new, vec_push, vec_get, vec_length, vec_truncate, vec_join, map_new, map_get, map_set, map_delete, try_call, next_uid, is_blocked_url, escape_json_for_script}`.

---

### 2.3 Seam C: Browser Fast-Path Adapter (`kernel.gleam` & `runtime.gleam` ↔ `browser_host.gleam`, `hydrate.gleam`, `lui_dom_ffi.mjs`)

`renderer.Host(h)`, `HostEventRecord`, `EventDispatchResult`, `MountOptions`, `MountedRoot`, `HydrationDomHooks(h)`, `browser_host.make_host`, `browser_host.make_hydration_host`, `runtime.mount_root*`, and `runtime.hydrate_root*` all remain **100% source- and behavior-compatible**. Browser specialization flows through explicit per-root ops records constructed from the same `HostState`:

#### Track 3B Exports in `src/lui/internal/kernel.gleam`
```gleam
pub type ElementCreation(h) {
  Created(element: h)
  InvalidTag
}

pub opaque type ElementEvents(h) {
  NoEvents
  BrowserEvents(
    tree: Tree(h),
    owner: Instance(h),
    handlers: List(EventHandler(Erased)),
  )
  RecordEvents(
    handlers: List(EventHandler(Erased)),
    state: EventRecordState(h),
  )
  IndividualEvents(handlers: List(EventHandler(Erased)))
}

pub type BrowserOps(h) {
  BrowserOps(
    create_checked: fn(Namespace, String) -> ElementCreation(h),
    write_attr: fn(h, String, String, Bool) -> Nil,
    bind_events: fn(h, ElementEvents(h), Bool) -> Nil,
  )
}

pub type AdoptionOps(h) {
  AdoptionOps(
    try_apply: fn(h, Namespace, String, List(Attr), List(#(String, String))) ->
      Bool,
    first_or_end: fn(h, h) -> h,
    next_or_end: fn(h, h) -> h,
  )
}

pub fn live_event_names(binding: ElementEvents(h)) -> List(String)

pub fn live_event_options(
  binding: ElementEvents(h),
  name: String,
) -> Option(EventOptions)

pub fn dispatch_live_event(
  binding: ElementEvents(h),
  name: String,
  payload: EventPayload,
) -> EventDispatchResult
```
*(Invariance: `kernel.gleam` passes ONLY `BrowserEvents(...)` to `ops.bind_events`. If any non-`BrowserEvents` variant reaches the three `live_event_*` helpers, they return `[]`, `None`, and the unhandled `EventDispatchResult(False, PreventNever, False)`.)*

#### Track 3B Exports in `src/lui/internal/runtime.gleam`
```gleam
pub fn mount_root_with_browser_ops(
  host: Host(h),
  container: h,
  comp: Component(p, m, msg, e),
  props: p,
  opts: MountOptions,
  root_namespace: Namespace,
  ops: kernel.BrowserOps(h),
) -> MountedRoot(msg)

pub fn hydrate_root_with_browser_ops(
  host: Host(h),
  container: h,
  comp: Component(p, m, msg, e),
  props: p,
  opts: MountOptions,
  hooks: kernel.HydrationDomHooks(h),
  ops: kernel.BrowserOps(h),
  adoption: kernel.AdoptionOps(h),
) -> MountedRoot(msg)
```

#### Track 3A Imports & Exports in `src/lui_dom_ffi.mjs`
`src/lui_dom_ffi.mjs` imports from `./lui/internal/kernel.mjs` (official Gleam v1.13+ generated API + compiled module functions; verified acyclic DAG):
```javascript
import {
  ElementCreation$Created,
  ElementCreation$InvalidTag,
  live_event_names,
  live_event_options,
  dispatch_live_event,
} from "./lui/internal/kernel.mjs";
```

Track 3A exports these 6 new JS functions from `src/lui_dom_ffi.mjs`:

| JS Export & Parameter Order | Exact Contract |
|---|---|
| `host_create_checked(ns, tag)` | Uses `isSvg = Namespace$isSvg(ns)`. Validates via `valid_tag_name_js(isSvg, tag)`. Returns `ElementCreation$InvalidTag()` on policy failure; otherwise creates HTML or SVG element (sharing a module-private helper with `create_element`/`create_svg_element`) and returns `ElementCreation$Created(el)`. Never swallows unrelated DOM exceptions. |
| `host_write_runtime_attr(node, name, value, hadOld)` | `"class"` delegates to `set_class(node, value)`. Checks `isSvg = node.namespaceURI === SVG_NS`. If `!valid_attribute_name_js(isSvg, name)` returns `undefined`. If `url_attribute_js(isSvg, name) && is_blocked_url(value)`: when `hadOld === true`, removes `xlink:href` NS (if ASCII-lowercase `"xlink:href"`) and `if (node.hasAttribute(name)) node.removeAttribute(name)`; when `hadOld === false`, no-op. Otherwise sets `setAttributeNS(XLINK_NS, "xlink:href", value)` for `"xlink:href"` or `node.setAttribute(name, value)`. Returns `undefined`. |
| `host_bind_live_events(state, node, binding, namesChanged)` | Reads `prevOwner = node.__lui_ev_owner`, `prevMode = node.__lui_ev_mode`. Publishes `node.__lui_ev = binding; node.__lui_ev_mode = EV_MODE_LIVE; node.__lui_ev_owner = state;` synchronously. When `namesChanged \|\| prevOwner !== state \|\| prevMode !== EV_MODE_LIVE`, enumerates `live_event_names(binding)` via `List$isNonEmpty`/`List$NonEmpty$first`/`List$NonEmpty$rest` to attach direct listeners / ensure delegated listeners on `state.container`, and detaches stale direct listeners from `node.__lui_direct`. Returns `undefined`. |
| `host_try_apply_adopted(node, ns, className, attrs, styles)` | All-or-decline single-pass reconcile + apply. Returns `false` BEFORE any DOM mutation if: DOM namespace ≠ `ns`; HTML custom element (`!isSvg && tag.includes("-")`); any `attrs` item has `!Attr$isAttribute(a)` (i.e., `Property` or `RefKey`); `attrs` contains ASCII-case-insensitive `"class"`/`"style"`, `"xlink:href"`, or duplicate normalized names; or `styles` contains `!important` / non-simple normalization. Otherwise validates every attr/style name & URL, removes stale ordinary attrs/styles, writes only missing/changed class/attrs/styles (zero `Set`/`Array` alloc on clean/small ≤ 8 elements; lazy `Set` above threshold), and returns `true`. |
| `first_child_or_end(node, end)` | Returns `node.firstChild ?? end`. (`end` is `parent_dom`; never leaks `null`/`undefined` as `h`.) |
| `next_sibling_or_end(node, end)` | Returns `node.nextSibling ?? end`. (Caller guarantees never called on `end`.) |

#### Track 3A Bindings & Factories in `src/lui/html/browser_host.gleam` & `src/lui/html/hydrate.gleam`
- `browser_host.gleam` binds the 6 new externals (`ffi_create_checked`, `ffi_write_runtime_attr`, `ffi_bind_live_events`, `ffi_try_apply_adopted`, `ffi_first_child_or_end`, `ffi_next_sibling_or_end`).
- `browser_host.mount_with` creates ONE `state = ffi_create_host_state(container)`, builds `host = build_host(state)` and `ops = build_browser_ops(state)` (**NEVER** constructs `AdoptionOps` here so hydration stays tree-shaken out of `counter` & `features`!), and calls `runtime.mount_root_with_browser_ops(host, container, comp, props, opts, root_ns, ops)`.
- `browser_host.gleam` adds internal/pub factory `make_browser_adoption(container: DomNode) -> #(Host(DomNode), kernel.HydrationDomHooks(DomNode), kernel.BrowserOps(DomNode), kernel.AdoptionOps(DomNode))` (sharing one hydrating `HostState`), and keeps existing `make_host` and `make_hydration_host` 100% intact.
- `hydrate.gleam` calls `browser_host.make_browser_adoption(container)` and delegates to `runtime.hydrate_root_with_browser_ops(host, container, comp, props, mount_opts, hooks, ops, adoption)`.
- **Head ABI unchanged:** `ffi.register_head_engine(fold_fn, sig_fn)`, `ffi.call_head_fold`, `ffi.call_head_sig`, `browser_host` `ffi_enable_dom_head` / `ffi_apply_document_head_for_host`, and `Host.apply_head: fn(ResolvedHead) -> Nil` stay verbatim.

---

### 2.4 Unowned Consumer Compatibility Gates

| Unowned Files | Frozen Requirement |
|---|---|
| `src/lui/testing/test_host.gleam`, `testing/scene.gleam`, `testing/play.gleam`, `testing/story.gleam` | Preserve all `renderer.Host` fields/labels/order, `HostEventRecord`, `EventDispatchResult`, `MountOptions`, `MountedRoot`, `SnapshotNode`, public `view.Node`/`Attr`/`EventHandler` constructors, `view.make_context`, `component.make_part_context`, `component.make_update_context`, `runtime.{mount_root,mount_root_logged,set_root_props,get_root_model,get_emitted,get_log,get_pending_commands,snapshot_tree}`, `kernel.child_segment`. |
| `src/lui/head.gleam` | Preserve `attribute.{type Namespace, Html, Svg, valid_data_attribute, valid_attribute_name, url_attribute}`, `ffi.{register_head_engine, is_blocked_url}`, raw `ResolvedHead` application via `browser_host.make_host(c).apply_head(raw)`. Zero DOM imports in `head.gleam`. |
| `src/lui/feature.gleam`, `src/lui/router.gleam`, `src/lui/route.gleam`, `src/lui/query.gleam`, `src/lui/virtualizer.gleam` | Preserve `ffi.object_identity_token` feature swap comparison (excluded from SSR/hydrate paths), `view.keep_alive_when` cold registration, all 6 `history_*` exports in `lui_dom_ffi.mjs`, query snapshot & scalar decoders, URI codecs, and pure `virtualizer`. |
| `src/lui/html/subscription.gleam` | Preserve all legacy exports in `lui_dom_ffi.mjs`: `on_document_event`, `on_window_event`, `on_animation_frame`, `on_popstate`, `get_pathname`, `get_search`, `push_state`, `replace_state`. |
| `src/lui.gleam`, `src/lui/bench/*`, `test/*` | Preserve all facade aliases/entrypoints, `ffi.throw_error`, `lui_dom_ffi.mjs` camelCase aliases (`:2801-2830`), generic `runtime.{mount_root,hydrate_root,flush_sync,get_root_model}`, `browser_host.{make_host,make_hydration_host}`. |

---

## 3. Disjoint Track Implementation Checklists

### Track 3A — GPT Sol (`openai-codex/gpt-6.2-sol`, `high`)
**Owned files ONLY:** `src/lui/internal/attribute.gleam`, `src/lui/html.gleam`, `src/lui/html/server.gleam`, `src/lui/html/hydrate.gleam`, `src/lui/html/browser_host.gleam`, `src/lui_dom_ffi.mjs`.

1. **`src/lui/internal/attribute.gleam`**: Replace Gleam codepoint-list validators with the exact Seam A `@external(javascript, "../../lui_ffi.mjs", "*_js")` wrappers (keeping `pub type Namespace { Html Svg }` and all 5 public signatures identical).
2. **`src/lui_dom_ffi.mjs`**:
   - Import `{ valid_tag_name_js, valid_attribute_name_js, valid_style_name_js, valid_data_attribute_js, url_attribute_js, is_blocked_url }` from `./lui_ffi.mjs` and `{ ElementCreation$Created, ElementCreation$InvalidTag, live_event_names, live_event_options, dispatch_live_event }` from `./lui/internal/kernel.mjs`.
   - Use primitive `*_js` validators directly in `create_element`, `create_svg_element`, `set_attr`, `remove_attr`, `set_style`, `remove_style`, `host_reconcile_adopted_attrs`, and `applyDocumentHeadImpl` (using `node.namespaceURI === SVG_NS` or `Namespace$isSvg`).
   - Implement explicit 3-mode event storage (`EV_MODE_MAP = 0`, `EV_MODE_RECORD = 1`, `EV_MODE_LIVE = 2`) across ALL readers/writers/removers/cleaners (`invokeNodeHandler`, `dispatchDelegatedEvent`, `attachDirectListener`, `host_set_event`, `host_remove_event`, `host_clear_events`, `host_set_event_record`, `host_bind_live_events`, `host_remove_node`, `host_clear_children`, `host_dispose`, `remove_node`). Share one unified dispatch-outcome path; ensure `host_remove_event` ONLY deletes keys in `EV_MODE_MAP`.
   - Implement the 6 frozen Seam C exports: `host_create_checked`, `host_write_runtime_attr`, `host_bind_live_events`, `host_try_apply_adopted` (strict all-or-decline with zero writes on decline and zero `Set`/`Array` allocations on clean/small ≤ 8 elements), `first_child_or_end`, `next_sibling_or_end`.
   - Preserve ALL legacy exports (`get_pathname`, `get_search`, `push_state`, `replace_state`, `on_popstate`, `history_*`, `enable_dom_head`, `apply_document_head_for_host`, camelCase aliases).
3. **`src/lui/html/browser_host.gleam` & `src/lui/html/hydrate.gleam`**:
   - Bind the 6 Seam C externals; build `BrowserOps` in `mount_with` (calling `runtime.mount_root_with_browser_ops`, NEVER instantiating `AdoptionOps`).
   - Add `make_browser_adoption` sharing one hydrating `HostState` and wire `hydrate.gleam` to `runtime.hydrate_root_with_browser_ops`. Keep `make_host` and `make_hydration_host` untouched in signature and semantics.
4. **`src/lui/html.gleam` & `src/lui/html/server.gleam`**: Keep existing public APIs intact; verify zero DOM imports in `server.gleam` (only tiny local cleanups if strictly beneficial).

### Track 3B — Antigravity Core Engineer
**Owned files ONLY:** `src/lui/internal/{kernel,runtime,ffi,share_engine,keep_alive_engine,cmd_engine,sub_engine,mount_engine}.gleam`, `src/lui/{view,component,renderer}.gleam`, `src/lui_ffi.mjs`.

1. **`src/lui_ffi.mjs` (Validators + Monomorphic Instance Storage + Live Context Accessors)**:
   - Implement & export the 5 Seam A primitive validators (`valid_tag_name_js`, `valid_attribute_name_js`, `valid_style_name_js`, `valid_data_attribute_js`, `url_attribute_js`) with exact HTML/SVG/PCEN/noncharacter/colon/ASCII-fold/grapheme parity (importing `length` & `drop_start` from `../gleam_stdlib/gleam/string.mjs` ONLY for non-ASCII boundaries after `data-`/`--`). Zero DOM imports.
   - Add `LuiInstance` flag bits (`f_ns_svg = 4096`, `f_failed = 8192`, `f_has_last_parts = 16384`) and fast typed accessors for namespace, failed/failureReason, headlessRender, lastParts (preserving `Some(Nil)`), and `ctx_instance_*` (`id`, `depth`, `path`).
   - Replace `Object.create(null)` in `getExtra(inst)` with lazy monomorphic `class LuiExtra` (fixed named slots for all known cold fields + lazy `Map` for arbitrary keys, preserving `Some(Nil)` vs `None` presence). Make `inst_update_callbacks` fast when `fallback`/`onFailure` are absent both before and after while still updating `onEmit` and clearing removed callbacks.
2. **`src/lui/internal/ffi.gleam`, `src/lui/view.gleam`, `src/lui/component.gleam`**:
   - Define canonical `pub type Instance(h)` and `pub type ContextInstance` + `instance_context` in `ffi.gleam` (re-aliased as `pub type Instance(h) = ffi.Instance(h)` in `kernel.gleam`).
   - Add zero-closure `LiveViewContext`, `LivePartContext`, `LiveUpdateContext` variants + `make_live_*` constructors while preserving `make_context`, `make_part_context`, `make_update_context` for SSR & `scene.gleam`.
   - Cut `component.preload` out of `counter`: store unbound `subscribe` function field on opaque `LazyComponent` inside `lazy_load`, and have `lazy_subscribe` dispatch through `lazy_comp.subscribe` (preserving dedup, `try_call`, retry, synchronous settlement, and idempotent unsubscribe).
3. **`src/lui/internal/kernel.gleam`**:
   - Export frozen Seam C types & functions (`ElementCreation`, `ElementEvents`, `BrowserOps`, `AdoptionOps`, `live_event_names`, `live_event_options`, `dispatch_live_event`).
   - Store `browser_ops: Option(BrowserOps(h))` and `adoption_ops: Option(AdoptionOps(h))` on `Tree(h)`.
   - Replace `MountedElement`'s `events` + `event_state` with single `events: ElementEvents(h)`, and replace `MountedElement.key: Option(String)` with labelled `ElementKey { NoKey Keyed(value: String) }`.
   - Route browser element creation, attr write, attr removal, style write/removal, and live event binding/patching through `BrowserOps` (single checked authority; unchanged pre-validation on generic/test hosts).
   - Route browser hydration adoption through `hooks.capture_dirty_control` → `adoption.try_apply` (falling back to canonical reconcile+apply on `false`) and use unboxed `first_or_end` / `next_or_end` raw cursor traversal throughout comment skipping, matching, advancing, and draining (converting to `Option` only at generic anchor boundaries).
   - Specialize already-matched prefix patching in `stream_prefix_in_place` (avoiding redundant `same_key_kind`/`patch_ignores_anchor`/`needs_rebind_after_patch` while keeping anchored slow path for deferred/fragment/lazy/slot/KA/mismatch). Replace internal `Namespace == Namespace` and `list.contains` on strings with concrete non-`isEqual` helpers.
4. **`src/lui/internal/runtime.gleam` & engines (`share_engine`, `keep_alive_engine`, `cmd_engine`, `sub_engine`, `mount_engine`)**:
   - Export frozen Seam C entrypoints `mount_root_with_browser_ops` and `hydrate_root_with_browser_ops` while keeping all existing `mount_root*` / `hydrate_root*` entrypoints intact.
   - Use `make_live_context` / `make_live_part_context` / `make_live_update_context` without caching in `inst.extra`.
   - Optimize `props_equal` (single `identical_erased` check, direct `old_props == new_props` with shared `Ok(True)`/`Ok(False)` constants on default `None`; retain `try_call2` + `"props_equal"` phase on custom `Some(eq)`).
   - Migrate `namespace`, `failed`, `headlessRender`, `lastParts` reads/writes across `runtime.gleam` and all 4 engines to the authoritative new flag/slot helpers (zero `Some` boxing in `inst_extra_opt` hot paths). Avoid unnecessary `Vec` copy in `share_engine` bound reads if hot while preserving nearest-owner + present-`Nil` semantics.

---

## 4. Target Metrics (`[INFERENCE]`) & Release Verification Gates

### 4.1 Timing Targets (Unprofiled Medians, ms)
*(Re-baseline HEAD `2af212f` in the same session as v3; archived v2 medians are from `e86456a`.)*

| Workload | v1 (`abd63f5`) | v2 (`e86456a`) | v3 Target `[INFERENCE]` | Primary Lever |
|---|---:|---:|---:|---|
| `rows: lui-plain:create10k` | 81.2 | 107.3 | **70–84** | JS validators, `BrowserOps` events, lower GC |
| `rows: lui-lazy:clear1k` | 0.5 *(bimodal)* | 2.0 | **1.8–2.2** *(Blink mode)* | Non-regression; report full distribution |
| `rows: lui-component:create1k` | 7.0 | 10.8 | **6.9–8.4** | JS validators, zero-closure contexts, live events |
| `rows: lui-component:select` | 0.5 | 0.9 | **0.70–0.84** | Single `identical` + zero `Ok` box, fast callbacks, prefix |
| `rows: lui-component:swap` | 0.5 | 0.9 | **0.70–0.85** | Equality, callbacks, matched-prefix specialization |
| `rows: lui-plain:hydrate` (warm) | 6.4 | 14.4 | **8.5–10.8** | JS validators, single-pass `try_apply`, unboxed cursor |
| `rows: lui-component:hydrate` (warm) | 7.9 | 14.6 | **9.0–11.4** | Same + zero-closure contexts |
| `rows: lui-plain:hydrate` (first) | 20.4 | 29.3 | **23–28** | Track cold JIT separately |
| `rows: lui-component:hydrate` (first) | 21.1 | 30.6 | **24–29** | Track cold JIT separately |
| `headless: lui-plain:mount` | 4.1 | 12.1 | **6.9–8.4** | JS validators (Blink `(program)` share remains) |
| `headless: lui-plain:hydrate` | 4.4 | 15.9 | **6.6–8.8** | Largest validator share (64.1%) + `try_apply` |
| `headless: lui-wrapped:mount` | 8.9 | 12.7 | **8.0–9.9** | JS validators + zero-closure `PartContext` |
| `headless: lui-owner-readers:open` | 1.9 | 2.8 | **2.15–2.55** | Headless flags/slots, zero `inst_extra_opt` box, prefix |

### 4.2 Retained Heap @ 10k & Rolldown Bundle Targets

| Metric | v1 (`abd63f5`) | v2 Archive / HEAD `2af212f` | v3 Target `[INFERENCE]` | Notes |
|---|---:|---:|---:|---|
| `lui-plain` @ 10k (min `usedSize`) | 14.84 MiB | 19.45 / **19.223 MiB** | **13.9–14.9 MiB** | Beats/matches v1 (−4.2 MiB events, −0.69 MiB `ElementKey`, −0.31 MiB slot) |
| `lui-component` @ 10k (min `usedSize`) | 15.45 MiB | 22.27 / **21.989 MiB** | **15.1–16.5 MiB** | Matches/beats v1 (−4.2 MiB events, −2.14 MiB contexts/`extra`) |
| `perRowComponentBytesAt10k` | 64 B | 295 / **290 B** | **125–170 B** *(paired)* | `290 − 224 + 72 ≈ 138 B/row` because `lui-plain` itself saved ~72 B/row via `ElementKey` |
| `counter` bundle (gzip level 9) | 27,674 B *(Vite)* | 31,883 / **31,967 B** *(Rolldown)* | **30,800–31,700 B** | Net validator + `preload` DCE minus small `BrowserOps` adapter; DOM Head honest ceiling |
| `features` bundle (gzip level 9) | 31,284 B *(Vite)* | 35,539 / **35,650 B** *(Rolldown)* | **34,900–35,500 B** | Net validator saving (`features` genuinely uses `preload`/share/slots) |

### 4.3 Seven Mandatory Release Gates (Phase 4 & 5)

1. **Build & Test Compatibility:** `gleam build --target javascript --warnings-as-errors`, all **108 existing tests** unchanged, `gleam format --check`, and `pnpm run build` clean. Run cold registration (`router.render_stack` keep-alive) and raw `browser_host.make_host(c).apply_head(raw)` checks in fresh processes (no warmed singleton registries).
2. **Differential Validator Proof (v3 JS vs HEAD Gleam):** Exhaustive differential harness over both `Html` and `Svg` namespaces and all 5 predicates: empty strings, ASCII delimiters, C0/C1 controls, SVG segment starts, repeated/trailing colons, `data-eui` case permutations, HTML PCEN boundary codepoints, supplementary noncharacters (`U+1FFFE`, `U+10FFFF`), unpaired surrogates, combining marks directly after `data-` and `--`, `Intl.Segmenter` present vs absent, safe→blocked URL replacement, and SVG animation URL attributes (`to`/`from`/`by`/`values`). Verify across direct DOM exports, SSR, `kernel`→`TestHost`, and raw `ResolvedHead`.
3. **Browser Hydration & Adoption Proof:** Verify ordinary stale attr/style removal, equal-count mismatched stale attr (proving no count-only shortcut), `xlink:href` NS, HTML custom-element prepended/interleaved light DOM & preserved classes, `<foreignObject>` roots and nested `<svg>`, dirty `<input>`/`<textarea>`/`<select>`/`<option>` (`multiple`/`size`/`optgroup`/`disabled`), first commit preservation + subsequent explicit model writes, zero duplicate setter calls on accepted `try_apply`, and zero DOM mutations before decline on fallback.
4. **Events & Lifecycle Proof:** Same names with new closure; owner change through slots; options-only change; adding/removing a direct (`non-bubbling`) event after mount; nested roots (delegated + direct isolation); throwing handler & comparator followed by clean subsequent dispatch; `host_remove_event` safety on live/record nodes; detach/dispose/park/restore; `hops === 0`; feature-swap disposal; $O(1)$/$O(N)$ direct-listener/dialog cleanup on 1k/10k removals.
5. **Heap & Retainer Proof:** Repeat ready→10k with 3× `HeapProfiler.collectGarbage`. Verify zero browser-retained event `Some`/ref/tuple/closure graphs, one shared `BrowserEvents` binding per evented element, zero cached context or `extra` dictionary on ordinary `RowComponent` rows, named `Keyed` wrappers on `lui-plain`, and zero detached-root leaks after clear/dispose.
6. **Whole-Chunk Bundle & DOM-Free SSR Proof:** Measure `counter`, `features`, and all 5 `rolldown.config.mjs` distribution entries using `benchmark/compare_bundle_size.mjs` (gzip level 9 + VLQ sourcemaps). Verify `preload` disappears from `counter`, net validator bytes drop, `AdoptionOps`/`hydrate` remain absent from `counter` and `features`, and **walk the complete static + dynamic chunk closure of `dist/server.js` confirming 0 bytes from `lui_dom_ffi.mjs`** + run SSR in a DOM-free Node process.
7. **Incremental Attribution & No Contract Weakening:** Attribute wins across milestones (validators; browser events + `ElementKey`; zero-closure contexts + flags/`LuiExtra`; adoption + unboxed cursor; patch + `preload` DCE) using unprofiled medians & dispersion. A missed speed target triggers revisiting an optimization, **never** relaxing Rule #1 or Rule #2.
