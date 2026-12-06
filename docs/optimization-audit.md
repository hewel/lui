# `lui` Re-Audit & Phase 3 Optimization Plan (Antigravity + GPT Astra)

> **Audit Basis:** Gleam `1.19.2` (`gleam.toml`: `target = "javascript"`, `gleam = ">= 1.14.0"`, dependency `gleam_stdlib`), official Gleam reference saved at [`docs/gleam-reference.md`](./gleam-reference.md) (**C** = Part 1 Conventions, Patterns & Anti-patterns; **E** = Part 2 Externals Guide), and the Rolldown multi-entry build at [`rolldown.config.mjs`](../rolldown.config.mjs).
>
> **Method:** Read-only source and generated-artifact inspection performed independently by Antigravity and **GPT Astra** (`openai-codex/gpt-6.2-astra`, `xhigh`), then cross-checked against compiled `build/dev/javascript/` and `dist/` outputs. Byte savings, runtime timings, and compile/test passes are intentionally not claimed here; they are Phase 4/5 verification gates.

---

## Executive Summary & Four Ground-Truth Corrections

We **approve the two-track Phase 3 split**, prioritizing **correctness, Gleam externals compliance, and serialization/lifecycle safety** ahead of speculative micro-optimizations.

Four verified ground-truth discoveries materially reshape the plan:

1. **`head.gleam` is NOT the only SSR → DOM dependency edge.**
   `src/lui/html/server.gleam:38-50` directly binds `escape_html_text`, `escape_html_attr`, and `encode_ssr_state` from `../../lui_dom_ffi.mjs` (and `hydrate.gleam` binds `decode_ssr_state`). In the current Rolldown build, `dist/server.js:1` imports `./chunks/component-KsaBGdOQ.js`, which includes DOM element creation and delegated browser event dispatch (bytes loaded, though not executed by SSR). Severing SSR from DOM requires **both** removing `enable_dom_head` from `head.gleam` **and** moving host-neutral HTML/SSR escaping & codec functions from `lui_dom_ffi.mjs` to `lui_ffi.mjs`.
2. **Direct `@external` bindings are NOT inherently illegal; relying on undocumented JS internals IS.**
   `docs/gleam-reference.md` E §7.1–7.3 explicitly permits relative `.mjs` `@external` bindings. The defect in `head.gleam:310` is **dependency direction**, not FFI syntax. By contrast, constructing/inspecting pre-v1.13 compiled JS internals (`new Some`, `opt[0]`, `propValue[0]`, `new Ok`, `instanceof NonEmpty`, `.head`/`.tail`, `CustomType` + `Object.keys` reflection, in-place `CustomType` field mutation, duck-typed JS context/event classes) **directly violates E §7.4** and must be replaced with the official Gleam v1.13+ functional interop API (`List$*`, `Result$*`, `Option$*`, `TypeName$*`) or pure Gleam / dedicated external handles.
3. **Several earlier hypotheses were broader than actual code.**
   - `router.dispose` (`router.gleam:607-618`) *does* detach the `popstate` listener; the issue is explicit lifetime ownership (e.g., `bench/routing_app.gleam` drops it) and repeated `listen()` calls overwriting `pop_listener_ref` without unsubscribing the prior listener.
   - `view.read_or` (`view.gleam:334-351`) performs one unnecessary typed `Some` re-wrap via `read` (plus path-dependent boxing inside `share_engine`), not always 3 allocations; fix cleanly with a direct `case ctx.read_shared(...)` match (never an `undefined` sentinel).
   - `virtualizer.build_layout` already uses O(1) arithmetic when `measured_sizes` is empty; the O(N log N) rebuild triggers once any measurement exists, and `plan()` builds twice only when `pending_scroll` is `Some`.
   - `host_remove_node` (`lui_dom_ffi.mjs:1496-1531`) allocates `Array.from(...)` and scans `state.openDialogs` / `state.directNodes` only when those sets are non-empty; once populated, bulk leaf removals become $O(N \cdot M)$ / $O(N^2)$.
4. **Two unowned-file ABI constraints govern Phase 3.**
   - `src/lui/html/subscription.gleam:22-35` (unowned in Phase 3) still consumes legacy `get_pathname`, `get_search`, `push_state`, `replace_state`, `on_popstate` from `lui_dom_ffi.mjs`. Therefore, router's native history FFI **must use new export names** (`history_open`, `history_current`, `history_push`, `history_replace`, `history_go`, `history_listen`) without mutating legacy exports.
   - `src/lui/testing/scene.gleam:14-21` pattern-matches `view.Node` variants directly, `src/lui/testing/test_host.gleam:104-149` constructs `renderer.Host`, and `src/lui/bench/*.gleam` + tests still call `ffi.throw_error`. Therefore, Phase 3 must keep `Node`, `Host`, and `ffi.throw_error` source-compatible while retiring `throw_error` from all production runtime paths and deferring `Node` opacity / `src/lui/bench/` relocation to Phase 4 / post-Phase-3 cleanup.

---

## 1. Gleam Official Docs Compliance Audit

Citations reference `docs/gleam-reference.md`: **C** = Part 1 (`conventions-patterns-and-anti-patterns`), **E** = Part 2 (`externals`).

### 1.1 `@external` Surface & JS FFI Representation Violations

`lui` currently contains **258 `@external` declarations across 12 Gleam modules** backed by `src/lui_ffi.mjs` (1469 lines) and `src/lui_dom_ffi.mjs` (1913 lines).

| # | Violation / Finding | Verified Source Locations | Ref | Phase 3 Disposition |
|---|---|---|---|---|
| 1 | **Pre-v1.13 compiled JS class internals & field indexing:** `new Ok`/`GleamError`, `instanceof Some`/`None`, `opt[0]`, `new Empty`/`NonEmpty`, `.head`/`.tail`, `toList`, `instanceof Ltr`, `propValue[0]`, raw `.title`/`.identity`/`.event_names`/`.prevent_default` reads | `src/lui_ffi.mjs:1-14,156-167,284-292,787-825,943-986,1065-1075,1200-1205,1253-1256,1278-1285`; `src/lui_dom_ffi.mjs:1-40,121-155,193,244-251,518,631-634,814-924,1132-1321,1461-1482,1851-1880` | E §7.3–7.4 | **REPLACE IN PHASE 3.** Migrate all JS interop to Gleam v1.13+ official functional APIs (`List$*`, `Result$*`, `Option$*`, `TypeName$*`). Importing compiled `.mjs` modules is supported; reading private class layouts is not. |
| 2 | **`fast_equal` compiler reflection:** inspects `a instanceof CustomType`, caches `Object.keys(a)` per constructor in `WeakMap`, calls prelude `isEqual`, special-cases `UtfCodepoint` | `src/lui_ffi.mjs:40-101`; `src/lui/internal/ffi.gleam:41-45` | E §7.4 | **REPLACE IN PHASE 3.** No documented universal custom-type field enumerator exists. Replace JS `fast_equal` with Gleam-level `pub fn fast_equal(a: a, b: a) -> Bool { identical(a, b) || a == b }` (and `fast_equal_erased` identically). Preserves the zero-allocation `===` fast path (avoiding prelude `isEqual`'s `[x, y]` array allocation on reference hits) while delegating structural equality to Gleam's native `==`! |
| 3 | **In-place mutation of compiled Gleam `CustomType` records:** `mounted_text_set`, `mounted_el_update`, `mounted_frag_update`, `mounted_lazy_update` overwrite compiled record properties | `src/lui_ffi.mjs:1150-1194`; `src/lui/internal/kernel.gleam:346-384` | E §§3, 4, 7.4 | **REFACTOR IN PHASE 3.** Functional getters do not authorize mutating compiled `CustomType` instances. Use immutable Gleam record updates (`MountedText(..node, ...)`, `MountedElement(..node, ...)`, etc.) in `kernel.gleam`, storing any genuinely mutable handler/dispatch state in a dedicated external `Ref` cell owned by the runtime. |
| 4 | **Duck-typed JS classes masquerading as Gleam `CustomType` records:** `FastViewContext`, `FastPartContext`, `FastUpdateContext`, `FastEventRecord` (plus unconstrained generic return types in `ffi.gleam:444-463`) | `src/lui_ffi.mjs:1088-1146,1209-1251`; `src/lui/internal/ffi.gleam:444-463`; `src/lui/internal/runtime.gleam:2024-2034,2245`; `src/lui/view.gleam:290-301` | E §§2–4, 7.4 | **REFACTOR IN PHASE 3 (paired with #3).** Construct genuine `ViewContext`, `PartContext`, `UpdateContext`, and `HostEventRecord` instances through their defining Gleam modules. Back `HostEventRecord` dispatch/options with an explicit runtime-owned `Ref(#(ref_owner, events))` (or update the record when handlers/owner change) so immutable `MountedNode` updates never cause stale event dispatch. |
| 5 | **`undefined` used as absence sentinel in generic optional storage:** `inst_extra_opt` confuses `Some(Nil)` (`undefined`) with `None` | `src/lui_ffi.mjs:970-986`; `src/lui/internal/kernel.gleam:282-294` | E §7.4 (L408–417) | **FIX IN PHASE 3.** Track presence via `Object.prototype.hasOwnProperty.call(extra, key)` + `delete extra[key]` (or `Map.has`/`Map.delete`) and return `Option$Some(val)` / `Option$None()`. Never test `val === undefined` for generic `Option(a)`. |
| 6 | **`throw_error(String) -> a`, unchecked `vec_get`, and unvalidated `unsafe_coerce` decoders** | `src/lui/internal/ffi.gleam:32-33,95-99,246-247`; `src/lui_ffi.mjs:27-29,174-188,429`; `src/lui/query.gleam:744-768` | C §§1.3, 3.3; E §§2, 4 | **CONTAIN IN PHASE 3; REMOVE `throw_error` IN PHASE 4+.** Never use `unsafe_coerce` as a JSON/wire decoder (add validated `decode_query_snapshot` + `decode_json_*` + validated `decode_ssr_state`). Keep `ffi.throw_error` exported only until unowned `src/lui/bench/` and tests migrate to a test-only helper; zero production calls. |
| 7 | **SSR → DOM dependency edges:** `head.gleam` binds `enable_dom_head` and `server.gleam` binds `escape_html_*`/`encode_ssr_state` from `lui_dom_ffi.mjs` | `src/lui/head.gleam:310-319`; `src/lui/html/server.gleam:38-50`; `src/lui/html/hydrate.gleam:30-33`; `src/lui/html/browser_host.gleam:174` | Dependency direction / Rolldown | **SPLIT IN PHASE 3.** Move `enable_dom_head` privately into `browser_host.gleam` (lazily activated on first `apply_head`); move `escape_html_text`, `escape_html_attr`, `encode_ssr_state`, `decode_ssr_state` into host-neutral `lui_ffi.mjs`. |

#### Verified Gleam v1.13+ Supported JS Interop Contract (Confirmed Against `build/dev/javascript/`)

Every name below was directly verified against the project's Gleam `1.19.2` generated JS output:
- From `./gleam.mjs` (`build/dev/javascript/prelude.mjs:78-92, 1463-1479`):
  - `List$Empty`, `List$NonEmpty`, `List$isEmpty`, `List$isNonEmpty`, `List$NonEmpty$first`, `List$NonEmpty$rest`
  - `Result$Ok`, `Result$Error`, `Result$isOk`, `Result$isError`, `Result$Ok$0`, `Result$Error$0`
  - **Reference Erratum Note:** `docs/gleam-reference.md:424` transcribes the upstream docs spelling `BitArray$data`, whereas compiled `prelude.mjs:301` exports **`BitArray$BitArray$data`** (alongside `BitArray$BitArray`, `BitArray$isBitArray`). `lui` does not require `BitArray` FFI.
- From `../gleam_stdlib/gleam/option.mjs` (`build/dev/javascript/gleam_stdlib/gleam/option.mjs:16-23`):
  - `Option$Some`, `Option$None`, `Option$isSome`, `Option$isNone`, `Option$Some$0`
- From compiled local modules (`./lui/view.mjs`, `./lui/head.mjs`, `./lui/renderer.mjs`, `./lui/internal/attribute.mjs`):
  - `PropValue$isStringProp`, `PropValue$StringProp$0`, `PropValue$isBoolProp`, `PropValue$BoolProp$0`, `PropValue$isIntProp`, `PropValue$IntProp$0`, `PropValue$isFloatProp`, `PropValue$FloatProp$0`, `PropValue$isModalProp`, `PropValue$isErasedProp`, `PropValue$ErasedProp$0`
  - `Direction$isLtr`, `ResolvedHead$ResolvedHead$title` (and labelled accessors for `lang`, `dir`, `metas`, `links`, `json_lds`, `html_classes`, `body_classes`, `html_data`, `body_data`), `MetaTag$MetaTag$*`, `LinkTag$LinkTag$*`, `JsonLdTag$JsonLdTag$*`
  - `Namespace$Html`, `Namespace$Svg`
- **Tuples & Primitives:** Reading `pair[0]`/`pair[1]` on a statically typed Gleam tuple `#(a, b)` **is supported** (immutable JS array; never mutate). Passing `NaN`/`Infinity` as Gleam `Float` or non-integers as Gleam `Int` is forbidden (E §7.4).

### 1.2 Conventions, Patterns, Anti-Patterns & Public API Hygiene

| Ref | Verified Codebase Status | Decision |
|---|---|---|
| **C §1.1–1.2** (Unqualified fn imports & annotations) | **Clean:** 0 unqualified function/constant imports and 0 unannotated module functions across `src/**/*.gleam`. | Maintain invariant. |
| **C §1.3 & §1.7** (`Result` vs `Option` for fallible ops) | **Violations in routing:** `route.try_print_url` returns `Option(String)`, `route.print_url` silently falls back to `base`, `route.print_path` falls back to `"/"`, and `router.link_href` produces a plausible-looking fallback URL on unprintable routes (`route.gleam:751-784`, `router.gleam:766-771`). Legitimate absence (`Option` for optional match, `focused`, `previous`) is fine. | **Fix in Phase 3:** `route.try_print_url` / `try_print_path` return `Result(String, PrintError)`; `router.push`/`replace`/`go`/`back`/`forward`/`retry`/`patch_search`/`link_href`/`browser`/`make`/`from_route`/`test_router_from_route` return `Result`. Keep lossy `print_url`/`print_path` temporarily for display-only tests, forbidden in navigation/link/stack paths. |
| **C §1.6** (Conversion naming) | `browser_host.as_dom_node` (`:249`), `test_host.as_test_node` (`:303`) violate `x_to_y` convention. | Defer rename to post-Phase-3 API polish (`to_dom_node` / `to_test_node`) to avoid breaking unowned tests. |
| **C §1.8** (Use core libraries) | `route.gleam:654-662` and `head.gleam:333,826` call `ffi.sort_list` instead of `gleam/list.sort`. Note: do **not** blindly replace `route`'s URI encoder with `gleam/uri.percent_encode` because `gleam_stdlib` rewrites `%2B` to `+`, breaking query-space vs literal `+` semantics (`route.gleam:941-950`). | **Phase 3:** Prefer `gleam/list.sort` in Sol modules (`head`, `route`, `virtualizer`). Keep `ffi.sort_list` exported in `ffi.gleam` for compatibility. |
| **C §1.9–1.10** (Tool config & `src/` vs `dev/`) | **Violation:** `src/lui/bench/{counter_app,features_app,routing_app,rows_bench,headless_rows_bench}.gleam` ship inside library `src/` (and contain 3 `panic`s at `headless_rows_bench.gleam:554,561,573` + `ffi.throw_error` calls). `rolldown.config.mjs` contains executable plugin code (virtual testing barrel), so keeping it outside `gleam.toml` is justified. Public `src/lui/testing/` is a legitimate library distribution entry. | **Post-Phase-3 / coordinated cleanup:** Move `src/lui/bench/` → `dev/lui/bench/` together with benchmark driver scripts (`benchmark/`). Do not move in Phase 3 (unowned). |
| **C §2.3–2.4** (Invalid states & Boolean blindness) | Concrete boolean blindness: `router.AttemptNavigate(..., replace: Bool)`, `router.patch_search(..., Bool)`, `virtualizer.init(..., follow_end: Bool)`, `route.gleam:208-220` tuple flags, `validation.url(require_protocol: Bool, ...)`. (`at_end`, `is_primary`, `is_waiting` are legitimate predicates.) | **Phase 3:** Keep existing public parameter shapes stable where callers would churn heavily; introduce named types for all **new** Phase 3 APIs (`PrintError`, `NavigationError`, `Traversal`, `FetchError`, `Namespace`). Migrate remaining boolean params in a coordinated API cleanup. |
| **C §3.1** (Abbreviations) | Local abbreviations (`rem1`/`inv1`/`redir1`/`nf1` in `route.gleam:208-220`, `idx`/`vp`/`st`/`cc`) reduce clarity. | Improve opportunistically in edited functions; not a standalone rename pass. |
| **C §3.3, §3.7, §3.8** (`panic`, `let assert`, `Dynamic`) | 0 `let assert`, 0 `Dynamic`, 0 `panic` in production library modules; 3 `panic`s exist only in `src/lui/bench/headless_rows_bench.gleam`. | Maintain zero `panic`/`let assert`/`Dynamic` across `src/lui/`. |
| **C §3.9** (Catch-all wildcards on custom types) | Catch-alls over evolving unions in `kernel.gleam:523-541`, `runtime.gleam:1196,1215-1225`, `router.gleam:777-789`, `component.gleam:1043-1056`, `query.gleam:90-138`, `validation.gleam:87-138`. | **Phase 3:** Exhaustively match lifecycle/identity/event unions in all edited modules (`runtime`, `kernel`, `router`, `query`, `head`). |
| **Public `Erased` Leakage & Phantom String Keys** | `Erased` (and `MutMap`/`MutSet`) leak in `view.Node(msg)` (non-opaque), `ChildSpec`, `HeadlessSpec`, `ChildKind`, `KeepAlivePolicy`, `PropValue`, `EventPayload`, `component.StateCodec`/`with_state_codec*`, `query.QueryCodec`, `renderer.MountOptions`/`MountedRoot`/`SnapshotNode`, `hydrate.HydrateOptions`/`ParsedState`, `server.ServerOptions`, `step.Step`, `subscription.Subscription`, `mount.Mount`. `step.SharedKey` & `feature.FeatureKey` rely purely on caller strings (`router.shared_key() -> SharedKey(Router(a), Nil)` shares one string across all `a`). | **Phase 3:** Stop adding erased public APIs; add `view.keep_alive_when` so callers don't touch `KeepAlive`/`KeepWhen`; close all wire-data `unsafe_coerce` holes; give provided features a distinct runtime implementation token; keep existing `Node`/`ChildSpec`/`HeadlessSpec`/`MountOptions`/`StateCodec`/`QueryCodec` source-compatible (unowned `testing/scene.gleam` pattern-matches `Node`). **Post-Phase-3:** Move internal AST/tree handles to `lui/internal/*`, migrate `StateCodec`/`QueryCodec` to JSON-document `String` (or typed JSON AST), and split typed in-process tokens from serializable path names for `SharedKey`/`FeatureKey`. |

---

## 2. Verdicts on Optimization Directions (A–F) & Rolldown Ablations

| Track / Area | Proposal | Verdict | Concrete Rationale & Specification |
|---|---|---|---|
| **A. Virtualizer** (`virtualizer.gleam`) | Fix viewport-disjoint clamping (`first_visible`/`last_visible`), stale `measured_sizes >= count` poisoning average, and `reset_measurements` dropping `focused` | **APPROVE (P1/P2)** | Compute half-open row intersection (`row.end > viewport.start && row.start < viewport.end`), excluding zero-height rows and empty viewports. Standardize empty visible pair to **`first_visible: 0, last_visible: -1`** (documented behavior change across empty datasets and non-intersecting viewports). Filter `0 <= idx < count && size >. 0.0` in `fallback_item_size`. Preserve `focused` in `reset_measurements` (ignore out-of-range focus in `plan`). |
| **A. Virtualizer** | Reuse single layout inside `plan()` for viewport + `pending_scroll` | **APPROVE** | Add private `scroll_to_index_in(layout, index, align, current_scroll, viewport_size) -> Float`; `plan()` builds layout **once** instead of twice. |
| **A. Virtualizer** | Cross-call measured-layout cache | **REFINE (Pure Gleam `PreparedLayout`)** | **Reject** JS `WeakMap`, mutable `Ref`, global cache, or breaking `Config`/`Model` record fields (violates E §1 & breaks transparent records; `plan` returns `Plan`, not `#(Model, Plan)`). Instead export pure-Gleam **`pub opaque type PreparedLayout`** with `prepare(config)`, `prepare_for_model(model, count, item_size)`, `plan_with_layout(layout, model, overscan)`, and `prepared_{total_size,item_offset,index_at_offset,visible_range,scroll_to_index}` for $O(\log N)$ per-scroll planning with zero rebuilds. Optionally optimize sparse measurements ($M \ll N$) purely in Gleam using prefix deltas over measured rows. |
| **A. Virtualizer** | Replace `gleam/list.sort` with `ffi.sort_list` | **REJECT** | `virtualizer.gleam` is `lui`'s only 100% pure target-independent module. Sorting tiny sticky/range lists does not justify adding JS FFI (E §1). |
| **B. SSR** (`server.gleam` + `lui_dom_ffi.mjs`) | Shared namespace-aware tag/attr/style/data/URL validation | **APPROVE (P1)** | Single source of truth in new `src/lui/internal/attribute.gleam` (imported by `head.gleam`, `server.gleam`, `renderer.gleam`, and `lui_dom_ffi.mjs`). Fold ASCII case for policy checks (never for SVG serialization); reject reserved `data-eui` case-insensitively; prevent link extra attrs overriding managed `rel`/`href`/`data-eui`; omit invalid attr/style/data names and reject invalid tag names safely without raw HTML emission. |
| **B. SSR** | Head-free subtree pruning | **APPROVE** | Accumulate private `Option(HeadNode)` inside `server.gleam`. Omit only when `entries == [] && reducer == None && kept_children == []`. Never alter `head.HeadNode` or flatten across `TitleTemplate`, reducers, paths, or sibling conflicts. |
| **B. SSR** | Eliminate per-node `Ok(Nil)` allocation + rollback cleanup | **REFINE** | First hoist a shared Gleam module constant **`const render_ok = Ok(Nil)`** (eliminates repeated `new Ok(undefined)` while preserving idiomatic `Result(Nil, String)` per C §1.3). **Reject** a renderer-wide sticky error flag as first fix. Use `ffi.vec_truncate` for append-only `buf`/`deferred`/`child_heads` rollback; journal previous `Option(Erased)` per state key so rollback restores overwritten state entries rather than blindly deleting them. |
| **B. SSR** | Switch `Vec(String)` buffer to `gleam/string_tree` | **REJECT** | Current SSR needs O(1) append, checkpoint, rollback (`vec_truncate`), and final join. `Vec(String)` already serves this cleanly; no measured win for switching to a persistent tree. |
| **C. Hydration** (`hydrate.gleam`, `kernel.gleam`, `runtime.gleam`, `browser_host.gleam`) | Remove stale SSR attrs/styles, preserve custom-element light DOM, preserve pre-hydration dirty form controls, reject raw state without codec, carry SVG/HTML namespaces | **APPROVE + REFINE (P1)** | 1) On adopted ordinary elements, remove stale ordinary SSR attrs/styles not in client VNode (preserving managed/live state). 2) For HTML custom elements (`Html` namespace + `tag.includes("-")`), reconcile declared framework children but do not drain extra widget-owned light DOM (never walk shadow roots). 3) Capture dirty `value`/`checked`/`selected` vs SSR defaults *before* initial attrs/children/props write, preserve across adoption + first commit without breaking caret/composition, and yield to subsequent explicit model updates (`input`, `textarea`, `select`/`option`). 4) When saved SSR state exists for a component with `state_codec == None`, discard/report and run `init(props)` (also harden `decode_ssr_state` envelope validation). 5) Carry `Namespace` (`Html`/`Svg`) through mount, replacement, and adoption (`svg` → `Svg`, `foreignObject` children → `Html`, nested `svg` → `Svg`, seeded from container; SVG tags matched case-sensitively + namespace-checked). 6) Do not add a second competing cursor or break `renderer.Host` arity; thread browser-only adoption helpers via internal hooks. |
| **D. Query** (`query.gleam`) | Fix waiter stranding, `start_fetch` reentrancy, `subscribe` leak, optimistic rollback clobber, `invalidate_keys` dedup, key collisions, hydration casts & late codec, `peek` mutation | **APPROVE (P1/P2)** | Every item approved: 1) Private waiter API with explicit cancel settlement (`resolve(None)` for `fetch_command`, `Error(FetchCancelled)` for `fallible_fetch_command`). 2) Recheck run identity after subscriber notify; detach old run & commit idle *before* running cancel callbacks; if cancelled while `def.fetch` builds cancel thunk, invoke thunk once on return (unless synchronously settled). 3) `subscribe` cleanup calls `maybe_cancel_if_unused`. 4) Optimistic write token: rollback only matching live entry & current token, restoring **predecessor token** (preserving LIFO nested rollbacks). 5) Deduplicate `invalidate_keys` by **entry identity** before cancelling/refetching. 6) Injective storage key (`q:<esc-name>:<esc-subkey>`) with `key_fn` as raw subkey. 7) Validate full v2 snapshot `{"v":2,"rows":[[name,subkey,val,ts],...]}` via `ffi.decode_query_snapshot` before mutating; keep pending wire payload separate from typed `Success` until codec decodes; require registered codec for serialization/hydration (provide `string_codec`/`int_codec`/`float_codec`/`bool_codec`). 8) Make `peek` strictly read-only (no `sync_entry_metadata` or closure allocation). |
| **E. Router & Route** (`router.gleam`, `route.gleam`, `lui_dom_ffi.mjs`) | Cold `render_stack` keep-alive, native `history.go` + entry identity + hash URLs, fallible print | **APPROVE (P1)** | 1) `render_stack` calls new `view.keep_alive_when` (registering keep-alive engine automatically). 2) Browser history uses native `history_open`/`history_push`/`history_replace`/`history_go`/`history_listen` with versioned state stamps `#(lineage, entry_id, local_index)` and full `pathname + search + hash`. 3) `route.try_print_url`/`try_print_path` and router navigation/link helpers return `Result` (never silently substituting base URL). 4) Validate memory bounds before firing blockers; on browser blocked pop, compensate by native delta and suppress only matching `(lineage, entry_id)` echo; treat foreign/unmanaged pops honestly without claiming browser stayed put. |
| **E. Router** | Replace `List(String)` history with FFI `Vec` & monomorphize `find_last_index` | **REJECT** | Browser history must NOT maintain a shadow URL array at all, and URL matching cannot establish entry identity for duplicate URLs. Memory history should use a pure-Gleam zipper (prev/current/next + lengths) — zero new FFI. |
| **F. Core Runtime, DOM & Head** | Feature swap identity, SSR/client feature path, lazy placeholder crash, flush `try/finally`, DOM removal $O(N^2)$, nested-root event isolation, `emitted_root`, lazy unsubscribe, nested KeepAlive restore, shell classes, head signature/conflicts, `view.read_or` & lazy docs | **APPROVE (P1/P2)** | All approved with sharp refinements: 1) Feature entries carry a unique local implementation token (`Int` UID); changed token forces dispose+remount while serialized paths use contract name consistently across mount/hydrate/SSR. 2) Distinguish failed placeholder explicitly from component instances so `resolve_fallback` never reads `comp.on_error` on `Nil`. 3) Guard custom equality (`props_equal`, shared `equals`) via `ffi.try_call` and guarantee `flushing = False` restoration via `try/finally` across flush/mount/hydrate. 4) Track direct listeners & open dialogs per-node / per-subtree cleanly on release & detach instead of `Array.from` root-wide scans on every `host_remove_node`. 5) Tag `__lui_ev` / direct listener ownership with root host state so nested roots never double-dispatch. 6) Return idempotent unsubscribe from `component.lazy_subscribe` and detach on placeholder disposal. 7) Separate `parked_self` from ancestor-hidden state in `keep_alive_engine` so outer restore never unparks an independently-parked nested KeepAlive. 8) Only add classes to `managedHtmlClasses`/`managedBodyClasses` when `lui` actually added them (`!classList.contains(cls)`). 9) Make `head.resolved_signature` tagged + length-delimited (distinguishing `None` vs `Some("")` and including `conflicts`), fix `merge_slot` to union all conflict paths deterministically, and compose multiple `TitleTemplate`s on the same node. 10) Fix `view.read_or` & `component.update_read_or` via direct `case ctx.read_shared(...)` match; correct `view.lazy`/`lazy2`/`lazy3` doc comments to structural comparison. |
| **F. DOM Events** | Reorder `!state.listening.has(evType)` / gate on `isFirst` in `host_set_event_record` | **REJECT as correctness fix** | `!state.listening.has(evType)` is already checked at `lui_dom_ffi.mjs:1478`, and patches can introduce new event types after first mount (must never gate delegated listener registration on `isFirst`). Only skip stale-direct-listener cleanup on first mount if `node.__lui_direct` is absent (already an O(1) falsy check at L1486). |
| **F. Rolldown Bundle-Size Ablations** | Split SSR/head from DOM; measure per-entry chunks; pure-annotate registrations; delete `src/lui.gleam` barrel | **SPLIT VERDICT** | **APPROVE:** Sever `head.gleam` & `server.gleam` → `lui_dom_ffi.mjs` edges now; measure transitive unique chunks per Rolldown entry + minimal direct-import vs barrel consumer apps in Phase 4/5. **REJECT:** Never mark side-effectful `register_*_engine` calls `/*#__PURE__*/` (causes cold keep-alive / head bugs!). Do not delete `src/lui.gleam` barrel without consumer measurements; relocate `src/lui/bench/` for package hygiene (C §1.10), not claimed bundle savings. |

---

## 3. Prioritized P1/P2 Correctness Fix Checklist

### GPT Sol Track (`virtualizer`, `query`, `route`, `router`, `head`)
- [ ] **P1 (`router.gleam`)**: Replace raw `view.KeepAlive(KeepWhen(...))` in `render_stack` with `view.keep_alive_when(...)` so cold route-only apps automatically register the keep-alive engine.
- [ ] **P1 (`router.gleam`)**: Replace shadow-array `browser_history` with native `history_open`/`history_current`/`history_push`/`history_replace`/`history_go`/`history_listen` using versioned lineage/entry stamps and full `pathname + search + hash`.
- [ ] **P1 (`route.gleam`, `router.gleam`)**: Make `route.try_print_url` / `try_print_path` return `Result(String, PrintError)` and make `router.push`/`replace`/`push_href`/`replace_href`/`go`/`back`/`forward`/`retry`/`patch_search`/`link_href`/`make`/`browser`/`from_route`/`test_router_from_route` fallible (`Result`); fix `link` not to attach broken href/handler; fix stack screen equality to require two `Ok` equal paths.
- [ ] **P1 (`router.gleam`)**: Fix memory `go` to check bounds before firing blockers; use pure-Gleam zipper for `memory_history`; prevent `listen`/`block` on disposed routers and unsubscribe prior listener if `browser_history.listen` is called again.
- [ ] **P1 (`query.gleam`)**: Fix `cancel_in_flight` stranding `fetch_command` / `fallible_fetch_command` waiters via private waiter API with distinct cancellation settlement (`FetchCancelled`).
- [ ] **P1 (`query.gleam`)**: Fix `start_fetch` reentrancy (recheck run identity after `notify_subscribers`; commit idle & detach before calling cancel callbacks; handle cancel during `def.fetch` construction without cancelling synchronous completion).
- [ ] **P1 (`query.gleam`)**: Fix `subscribe` unsubscribe cleanup to call `maybe_cancel_if_unused`.
- [ ] **P1 (`query.gleam`)**: Fix `OptimisticSnapshot` / `rollback` with write-ownership tokens restoring the predecessor token (preventing stale rollback from clobbering newer writes/fetches while preserving nested LIFO rollbacks).
- [ ] **P1 (`query.gleam`)**: Deduplicate matched entries in `invalidate_keys` by entry identity before cancelling/refetching; fix key-prefix collisions with injective `q:<esc-name>:<esc-subkey>` keys.
- [ ] **P1 (`query.gleam`)**: Migrate dehydration/hydration to validated v2 snapshots (`ffi.encode_query_snapshot` / `ffi.decode_query_snapshot`), separate pending wire payloads from typed `Success` until codec decodes, require registered codec for serialization/hydration, and provide `string_codec` / `int_codec` / `float_codec` / `bool_codec`.
- [ ] **P2 (`query.gleam`)**: Make `peek` strictly read-only (no `sync_entry_metadata` mutation or refetch closure allocation).
- [ ] **P1 (`virtualizer.gleam`)**: Fix viewport-disjoint clamping (`first_visible: 0, last_visible: -1` on empty/non-intersecting), filter `0 <= idx < count && size >. 0.0` in `fallback_item_size`, preserve `focused` in `reset_measurements`, reuse one layout in `plan()` via `scroll_to_index_in`, and add pure-Gleam `PreparedLayout` (`prepare`, `prepare_for_model`, `plan_with_layout`, `prepared_*`).
- [ ] **P1/P2 (`head.gleam`)**: Remove `@external(..., "enable_dom_head")` (call 2-arg `ffi.register_head_engine`), validate `HtmlData`/`BodyData`/`Link.attrs` via `lui/internal/attribute`, fix `resolved_signature` (`None` vs `Some("")` + length-delimited + includes `conflicts`), fix `merge_slot` conflict path union, compose multiple `TitleTemplate`s on the same node, use `gleam/list.sort`.

### Antigravity Core Track (`view`, `component`, `step`, `feature`, `renderer`, `html`, `html/*`, `internal/*`, `lui_ffi.mjs`, `lui_dom_ffi.mjs`, `lui.gleam`)
- [ ] **P1 (`internal/attribute.gleam`, `server.gleam`, `renderer.gleam`, `lui_dom_ffi.mjs`)**: Create shared `lui/internal/attribute.gleam` (`Namespace`, `valid_tag_name`, `valid_attribute_name`, `valid_style_name`, `valid_data_attribute`, `url_attribute`) and enforce identically across SSR and DOM (with ASCII case-folding URL policy).
- [ ] **P1 (`feature.gleam`, `runtime.gleam`, `kernel.gleam`, `server.gleam`)**: Assign each provided feature implementation a unique local token so swapping `ImplA` → `ImplB` cleanly disposes A and mounts B; align SSR & client feature contract paths (keeping implementation token out of serialized paths).
- [ ] **P1 (`hydrate.gleam`, `browser_host.gleam`, `kernel.gleam`, `runtime.gleam`, `lui_dom_ffi.mjs`)**: Remove stale ordinary SSR attrs/styles on adoption; preserve extra light-DOM children on HTML custom elements (`tag.includes("-")`); capture and preserve pre-hydration dirty controlled inputs (`input`/`textarea`/`select`); discard/report saved SSR state when `state_codec == None` and harden `decode_ssr_state`; carry `Html`/`Svg` namespace across mount, replace, and adoption.
- [ ] **P1 (`runtime.gleam`, `share_engine.gleam`, `lui_ffi.mjs`)**: Mark failed lazy/feature placeholders explicitly so `resolve_fallback` never reads `comp.on_error` on `Nil`; guard custom `props_equal` / shared `equals` via `ffi.try_call`; guarantee `tree.flushing = False` restoration via `try/finally` on mount/hydrate/flush.
- [ ] **P1 (`keep_alive_engine.gleam`)**: Distinguish self-parked vs ancestor-hidden instances so restoring an outer `KeepAlive` never unparks an independently-parked nested `KeepAlive` or double-counts head/mounts/subs.
- [ ] **P1 (`lui_dom_ffi.mjs`)**: Isolate nested-root delegated & direct events by tagging event storage with owning root host state.
- [ ] **P1 (`lui_ffi.mjs`, `lui_dom_ffi.mjs`, `internal/ffi.gleam`, `kernel.gleam`, `runtime.gleam`)**: Migrate all JS interop to Gleam v1.13+ `List$*` / `Result$*` / `Option$*` / `TypeName$*`; replace JS `fast_equal` with `identical(a, b) || a == b`; eliminate in-place `MountedNode` mutation and duck-typed `Fast*Context`/`FastEventRecord`; fix `inst_extra_opt` `undefined`-vs-`None` presence check; move `escape_html_*`/`encode_ssr_state`/`decode_ssr_state` to `lui_ffi.mjs`; move `enable_dom_head` privately into `browser_host.gleam`; implement the 6 new `history_*` exports in `lui_dom_ffi.mjs` without altering legacy exports.
- [ ] **P2 (`lui_dom_ffi.mjs`, `server.gleam`, `view.gleam`, `component.gleam`, `runtime.gleam`)**: Eliminate $O(N^2)$ `Array.from` root-wide scans in `host_remove_node` / `host_clear_children`; fix head shell-class preservation (`managed*Classes.add` only when `!classList.contains(cls)`); prune head-free SSR subtrees (`Option(HeadNode)`) + `const render_ok = Ok(Nil)` + `vec_truncate` & state-journal rollback; fix `view.read_or` & `component.update_read_or`; fix `view.lazy*` doc comments; return unsubscribe from `component.lazy_subscribe` & detach on placeholder disposal; bound/clear `emitted_root` on dispose; add `view.keep_alive_when`.

---

## 4. Frozen Phase 3 Cross-Track Interface Contracts

### 4.1 Disjoint File Ownership (ZERO Overlap)

| Track | Exclusively Owned Files | Forbidden Files |
|---|---|---|
| **GPT Sol Track** | `src/lui/virtualizer.gleam`, `src/lui/query.gleam`, `src/lui/route.gleam`, `src/lui/router.gleam`, `src/lui/head.gleam` | Everything else (do NOT run `gleam build`/`gleam test` during parallel Phase 3) |
| **Antigravity Core Track** | `src/lui/view.gleam`, `src/lui/component.gleam`, `src/lui/step.gleam`, `src/lui/feature.gleam`, `src/lui/renderer.gleam`, `src/lui/html.gleam`, `src/lui/html/server.gleam`, `src/lui/html/hydrate.gleam`, `src/lui/html/browser_host.gleam`, `src/lui/internal/*.gleam` (including new `src/lui/internal/attribute.gleam`), `src/lui_ffi.mjs`, `src/lui_dom_ffi.mjs`, `src/lui.gleam` | Sol's 5 files + unowned files below (do NOT run `gleam build`/`gleam test` during parallel Phase 3) |
| **Unowned in Phase 3 (Phase 4 only)** | `src/lui/command.gleam`, `src/lui/subscription.gleam`, `src/lui/mount.gleam`, `src/lui/html/subscription.gleam`, `src/lui/validation.gleam`, `src/lui/testing/*.gleam`, `src/lui/bench/*.gleam`, `test/*.gleam`, `benchmark/*`, `rolldown.config.mjs` | Neither Phase 3 track may edit these |

---

### 4.2 Seam 1: `lui/internal/ffi` → Sol Track

**Existing functions retained verbatim** (consumed by `query`, `route`, `router`, `head`; `virtualizer` imports **none**):
```gleam
pub type Erased
pub type Ref(a)
pub type MutMap(k, v)
pub type Vec(a)

pub fn unsafe_coerce(value: a) -> b
pub fn next_uid() -> Int
pub fn now_ms() -> Int

pub fn new_ref(initial: a) -> Ref(a)
pub fn get_ref(ref: Ref(a)) -> a
pub fn set_ref(ref: Ref(a), value: a) -> Nil

pub fn map_new() -> MutMap(k, v)
pub fn map_get(m: MutMap(k, v), key: k) -> Option(v)
pub fn map_set(m: MutMap(k, v), key: k, value: v) -> Nil
pub fn map_delete(m: MutMap(k, v), key: k) -> Bool
pub fn map_has(m: MutMap(k, v), key: k) -> Bool
pub fn map_clear(m: MutMap(k, v)) -> Nil
pub fn map_size(m: MutMap(k, v)) -> Int
pub fn map_values(m: MutMap(k, v)) -> List(v)
pub fn map_entries(m: MutMap(k, v)) -> List(#(k, v))

pub fn vec_new() -> Vec(a)
pub fn vec_push(v: Vec(a), value: a) -> Nil
pub fn vec_get_opt(v: Vec(a), index: Int) -> Option(a)

pub fn try_call(f: fn() -> a) -> Result(a, String)
pub fn json_parse(raw: String) -> Result(Erased, String)
pub fn json_stringify(value: Erased) -> Result(String, String)
pub fn escape_json_for_script(json: String) -> String
pub fn encode_uri_component(s: String) -> String
pub fn decode_uri_component(s: String) -> Result(String, String)
pub fn is_blocked_url(value: String) -> Bool
pub fn sort_list(items: List(a), cmp: fn(a, a) -> Int) -> List(a)
pub fn str_cmp_int(a: String, b: String) -> Int
```
*(Guarantees: `map_get`/`vec_get_opt` distinguish missing/OOB from present `Nil`; `map_values`/`map_entries` return snapshots safe to iterate during mutation; `json_stringify` never returns `Ok(undefined)`.)*

**Changed & added functions in `lui/internal/ffi.gleam` (Core implements; Sol consumes):**
```gleam
// CHANGED from 3 args to 2 args (removes DOM apply callback from head engine registration):
@external(javascript, "../../lui_ffi.mjs", "register_head_engine")
pub fn register_head_engine(
  fold_fn: fn(a) -> b,
  sig_fn: fn(b) -> String,
) -> Nil

// NEW: Validated Query v2 Snapshot codec (`{"v":2,"rows":[[name,subkey,value,updatedAt],...]}`):
@external(javascript, "../../lui_ffi.mjs", "encode_query_snapshot")
pub fn encode_query_snapshot(
  rows: List(#(String, String, Erased, Int)),
) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "decode_query_snapshot")
pub fn decode_query_snapshot(
  raw_json: String,
) -> Result(List(#(String, String, Erased, Int)), String)

// NEW: Runtime-checked JSON scalar decoders for safe built-in QueryCodecs:
@external(javascript, "../../lui_ffi.mjs", "decode_json_string")
pub fn decode_json_string(value: Erased) -> Result(String, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_int")
pub fn decode_json_int(value: Erased) -> Result(Int, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_float")
pub fn decode_json_float(value: Erased) -> Result(Float, String)

@external(javascript, "../../lui_ffi.mjs", "decode_json_bool")
pub fn decode_json_bool(value: Erased) -> Result(Bool, String)
```
**v2 Snapshot wire contract (`encode_query_snapshot` / `decode_query_snapshot`):**
- Format: `{"v":2,"rows":[[name, subkey, wireValue, updatedAt], ...]}`.
- `encode_query_snapshot`: serializes the list of 4-tuples using `List$isNonEmpty`/`List$NonEmpty$first`/`List$NonEmpty$rest`; returns `Result$Error` if any value is non-JSON-serializable (`undefined` / circular / `BigInt`) or `updatedAt` is not a non-negative safe integer; returns `Result$Ok(jsonString)`.
- `decode_query_snapshot`: parses JSON, requires plain object with `v === 2` and `Array.isArray(rows)`, validates **every** row BEFORE returning (`row.length === 4`, `typeof name === "string"`, `typeof subkey === "string"`, `Number.isSafeInteger(updatedAt) && updatedAt >= 0`, no duplicate `(name, subkey)` pair), rejects legacy v1 arrays and malformed input with `Result$Error(reason)`, and builds the returned list with `List$Empty`/`List$NonEmpty` and immutable 4-element tuple arrays `[name, subkey, val, updatedAt]`.

---

### 4.3 Seam 2: `src/lui_dom_ffi.mjs` → `lui/router` (Browser History ABI)

Core **keeps legacy** `get_pathname`, `get_search`, `push_state`, `replace_state`, `on_popstate` **unchanged** for unowned `src/lui/html/subscription.gleam:22-35`, and **adds 6 new exports**:

**Sol (`src/lui/router.gleam`) declares:**
```gleam
// Stamp = #(lineage, entry_id, local_index)
type Stamp =
  #(String, String, Int)

type ObservedEntry =
  #(String, Option(Stamp))

type ManagedEntry =
  #(String, Stamp)

@external(javascript, "../lui_dom_ffi.mjs", "history_open")
fn history_open() -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_current")
fn history_current() -> Result(ObservedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_push")
fn history_push(url: String) -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_replace")
fn history_replace(url: String) -> Result(ManagedEntry, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_go")
fn history_go(delta: Int) -> Result(Nil, String)

@external(javascript, "../lui_dom_ffi.mjs", "history_listen")
fn history_listen(
  on_pop: fn(ObservedEntry) -> Nil,
) -> Result(fn() -> Nil, String)
```

**Core (`src/lui_dom_ffi.mjs`) exports (using Gleam v1.13+ `Result$Ok`, `Result$Error`, `Option$None`, `Option$Some`):**

| JS Export | `Result$Ok` Payload | Required Semantics |
|---|---|---|
| `history_open()` | `[actualUrl, [lineage, key, index]]` | Full URL = `pathname + search + hash`. Reuses valid existing versioned stamp across reload; otherwise augments current state object (preserving unrelated properties; returning `Result$Error` if non-augmentable foreign state would be lost) via `replaceState` with fresh `lineage`, fresh `key`, and `index = 0`. |
| `history_current()` | `[actualUrl, Option$Some(stamp) \| Option$None()]` | Read-only. Validates versioned stamp fields (strings + safe int index). Foreign/missing state ⇒ `Option$None()`. Never infers identity from URL. |
| `history_push(url)` | `[actualUrl, [lineage, newKey, nextIndex]]` | Calls native `window.history.pushState(stampedState, "", url)` with incremented local index and new `entry_id`; returns `Result$Error` on `SecurityError`/unavailable API without mutating lineage. |
| `history_replace(url)` | `[actualUrl, [lineage, sameKey, index]]` | Calls native `window.history.replaceState(stampedState, "", url)` preserving `lineage`, `key`, and `index`. |
| `history_go(delta)` | `undefined` (`Nil`) | Rejects `delta === 0` or non-safe-int with `Result$Error`. Calls native `window.history.go(delta)`. `Ok(Nil)` means traversal *requested*, not synchronously completed. |
| `history_listen(onPop)` | `() => undefined` (idempotent unsubscribe) | Registers `"popstate"` listener invoking `onPop([actualUrl, validatedStampOpt])` once per native pop; unsubscribe removes that exact listener. Never synthesizes pop on `push`/`replace`/`go`. |

---

### 4.4 Seam 3: `lui/view` → `lui/router`

Core preserves all existing `view` types/functions consumed by `router.gleam` (`Node(msg)`, `EventHandler(msg)`, `EventPayload` including `EmptyPayload` & `PointerPayload`, `EventOptions`, `PreventOnHandled`, `view.empty`, `view.default_event_options`, `view.with_attr`, `view.with_event`, `view.keep_alive`) and **adds**:

```gleam
// In src/lui/view.gleam (Core implements; Sol's router.render_stack calls):
pub fn keep_alive_when(
  key: String,
  keep: fn(String) -> Bool,
  child: Node(msg),
) -> Node(msg) {
  register_keep_alive()
  KeepAlive(
    key: key,
    policy: KeepWhen(fn(k, _model, _props) { keep(k) }),
    child: child,
  )
}
```
Sol removes `KeepAlive`/`KeepWhen` imports from `router.gleam` and calls `view.keep_alive_when(...)` in `render_stack`. (`component.keep_alive_when` and `html.keep_alive_when` remain untouched.)

---

### 4.5 Seam 4: `lui/head` ↔ Core & Shared `lui/internal/attribute`

**1. Core creates `src/lui/internal/attribute.gleam`** (imports only `gleam/string`; zero cycles; consumed by Sol's `head.gleam`, Core's `server.gleam`, Core's `renderer.gleam`, and `src/lui_dom_ffi.mjs`):
```gleam
pub type Namespace {
  Html
  Svg
}

pub fn valid_tag_name(namespace: Namespace, name: String) -> Bool
pub fn valid_attribute_name(namespace: Namespace, name: String) -> Bool
pub fn valid_style_name(name: String) -> Bool
pub fn valid_data_attribute(name: String) -> Bool
pub fn url_attribute(namespace: Namespace, name: String) -> Bool
```
- `valid_tag_name`: validates HTML/SVG element names (no whitespace, HTML delimiters, control chars, leading non-ASCII-letter; SVG permits standard case-sensitive local names).
- `valid_attribute_name`: validates HTML/SVG attribute names (rejects empty string, control chars, whitespace, `"`, `'`, `>`, `/`, `=`, non-characters; supports `xlink:href`/`xml:lang` in SVG).
- `valid_style_name`: validates CSS standard property names and `--*` custom properties (no `;`, `:`, whitespace, control chars, quotes).
- `valid_data_attribute`: validates complete `data-*` attribute name (non-empty valid suffix, rejects reserved `data-eui` ASCII case-insensitively).
- `url_attribute`: ASCII case-folded classification of URL-bearing attributes (`href`, `src`, `action`, `formaction`, `xlink:href`, `data`, plus SVG animation attrs `to`, `from`, `by`, `values` under `Svg` — and `href`/`src`/`action`/`formaction`/`xlink:href`/`data` under `Html`).

**2. Sol freezes `src/lui/head.gleam` public types & functions identically:**
- Public types unchanged (`head.gleam:7-88`): `Direction { Ltr Rtl }`, `HeadEntry`, `MetaTag`, `LinkTag`, `JsonLdTag`, `HeadConflict`, `HeadNode`, `ResolvedHead`.
- Public functions unchanged:
  ```gleam
  pub fn empty_resolved() -> ResolvedHead
  pub fn apply_template(template: String, title: String) -> String
  pub fn fold_head(entries: List(HeadEntry)) -> ResolvedHead
  pub fn fold_head_tree(root: HeadNode) -> ResolvedHead
  pub fn resolved_signature(head: ResolvedHead) -> String
  pub fn register_engine() -> Nil {
    ffi.register_head_engine(fold_head_tree, resolved_signature)
  }
  ```
- **No `@external` to `lui_dom_ffi.mjs` in `head.gleam`.** Core binds `enable_dom_head` privately in `src/lui/html/browser_host.gleam` and removes `call_browser_apply_head` from `lui_ffi.mjs`.

---

### 4.6 Seam 5: `lui/query` ↔ Core (`command`, `subscription`, `step`, `renderer`, `lui`)

- Core freezes `renderer.MountOptions` verbatim (`renderer.gleam:95-108`) and leaves `command`, `subscription`, `step.shared_key`/`shared_key_id`, and `lui.AsyncResult(a, e)` / `lui.QueryClient` aliases unchanged.
- Sol freezes `QueryDef`, `AsyncResult`, `QueryCodec(a)` (with existing `Erased` fields for Phase 3), opaque `OptimisticSnapshot`, and opaque `QueryClient`, with these exact integration signatures:
  ```gleam
  pub type FetchError(e) {
    FetchFailed(e)
    FetchCancelled
  }

  // Built-in runtime-type-checked scalar codecs (using ffi.decode_json_*):
  pub fn string_codec() -> QueryCodec(String)
  pub fn int_codec() -> QueryCodec(Int)
  pub fn float_codec() -> QueryCodec(Float)
  pub fn bool_codec() -> QueryCodec(Bool)

  // Command helpers (only fallible_fetch_command changes return error type to FetchError(e)):
  pub fn fetch_command(
    client: QueryClient,
    def: QueryDef(args, a, e),
    args: args,
    to_msg: fn(Result(a, e)) -> msg,
  ) -> Command(msg)

  pub fn fallible_fetch_command(
    client: QueryClient,
    def: QueryDef(args, a, e),
    args: args,
  ) -> command.Unmatched(a, FetchError(e))

  pub fn prefetch_command(client: QueryClient, def: QueryDef(args, a, e), args: args) -> Command(msg)
  pub fn invalidate_command(client: QueryClient, keys: List(String)) -> Command(msg)
  pub fn watch_subscription(client: QueryClient, def: QueryDef(args, a, e), args: args, to_msg: fn(AsyncResult(a, e)) -> msg) -> Subscription(msg)
  pub fn subscription(client: QueryClient, def: QueryDef(args, a, e), args: args, to_msg: fn(AsyncResult(a, e)) -> msg) -> Subscription(msg)
  pub fn attach_to_mount_options(opts: MountOptions, client: QueryClient) -> MountOptions
  pub fn dehydrate(client: QueryClient) -> String
  pub fn dehydrate_for_script(client: QueryClient) -> String
  pub fn hydrate(client: QueryClient, raw_json: String) -> Result(Nil, String)
  ```
- **Cache key format freeze:** `key_fn(args)` produces the raw subkey; storage key is injective `q:<esc(name)>:<esc(subkey)>` escaping `%` → `%25`, `:` → `%3A`, `*` → `%2A` (in that order).

---

### 4.7 Seam 6: `lui/route` & `lui/router` ↔ Core (`lui.gleam`)

Core keeps `pub type Route(a)`, `pub type Router(a)`, `pub type Location(a)` aliases in `src/lui.gleam:107-115` unchanged.

**Sol freezes in `src/lui/route.gleam`:**
```gleam
pub type PrintError {
  NoMatchingEncoder
}

pub fn try_print_url(route: Route(a), value: a) -> Result(String, PrintError)
pub fn try_print_path(route: Route(a), value: a) -> Result(String, PrintError)
pub fn base(route: Route(a)) -> String
pub fn parse_url(route: Route(a), raw_url: String) -> Option(a)
// Existing lossy display helpers `print_url`, `print`, `href`, `print_path` remain temporarily
// for display-only callers; NEVER used by router navigation, links, or stack identity.
```

**Sol freezes in `src/lui/router.gleam`:**
```gleam
pub type Outcome {
  Navigated
  Blocked
  Requested
}

pub type NavigationError {
  Unprintable(route.PrintError)
  UnsafeUrl
  HistoryError(String)
}

pub type NavigationResult =
  Result(Outcome, NavigationError)

pub type PatchOutcome {
  PatchNavigated
  PatchBlocked
  PatchStale
}

pub type EntryId {
  EntryId(lineage: String, key: String, index: Int)
}

pub type HistoryEntry {
  HistoryEntry(url: String, id: Option(EntryId))
}

pub type Traversal {
  Traversed
  BlockedTraversal
  RequestedTraversal
}

pub type HistoryPort {
  HistoryPort(
    open: fn() -> Result(HistoryEntry, String),
    push: fn(String) -> Result(HistoryEntry, String),
    replace: fn(String) -> Result(HistoryEntry, String),
    go: fn(Int) -> Result(Traversal, String),
    listen: fn(fn(HistoryEntry) -> Bool) -> Result(fn() -> Nil, String),
  )
}

pub fn browser_history() -> HistoryPort
pub fn memory_history(initial_url: String) -> HistoryPort
pub fn make(routes: Route(a), history: HistoryPort, fallback: a) -> Result(Router(a), NavigationError)
pub fn browser(routes: Route(a), fallback: a) -> Result(Router(a), NavigationError)
pub fn memory(routes: Route(a), initial_url: String, fallback: a) -> Router(a)
pub fn static(routes: Route(a), url: String, fallback: a) -> Router(a)
pub fn from_route(routes: Route(a), initial_route: a) -> Result(Router(a), NavigationError)
pub fn new_test_router(routes: Route(a), initial_url: String, fallback: a) -> TestRouter(a)
pub fn test_router_from_route(routes: Route(a), initial_route: a) -> Result(TestRouter(a), NavigationError)

pub fn push(router: Router(a), target: a) -> NavigationResult
pub fn replace(router: Router(a), target: a) -> NavigationResult
pub fn push_href(router: Router(a), href: String) -> NavigationResult
pub fn replace_href(router: Router(a), href: String) -> NavigationResult
pub fn go(router: Router(a), delta: Int) -> NavigationResult
pub fn back(router: Router(a)) -> NavigationResult
pub fn forward(router: Router(a)) -> NavigationResult
pub fn retry(router: Router(a), attempt: Attempt) -> NavigationResult
pub fn patch_search(router: Router(a), next_route: a, replace_history: Bool) -> Result(PatchOutcome, NavigationError)
pub fn link_href(routes: Route(a), target: a) -> Result(String, NavigationError)
pub fn link(node: Node(msg), routes: Route(a), target: a, on_navigate: fn(a) -> msg) -> Node(msg)

pub fn push_cmd(router: Router(a), target: a, to_msg: fn(NavigationResult) -> msg) -> Command(msg)
pub fn replace_cmd(router: Router(a), target: a, to_msg: fn(NavigationResult) -> msg) -> Command(msg)
pub fn go_cmd(router: Router(a), delta: Int, to_msg: fn(NavigationResult) -> msg) -> Command(msg)
pub fn back_cmd(router: Router(a), to_msg: fn(NavigationResult) -> msg) -> Command(msg)
pub fn forward_cmd(router: Router(a), to_msg: fn(NavigationResult) -> msg) -> Command(msg)
pub fn push_noop(router: Router(a), target: a) -> Command(msg)
pub fn replace_noop(router: Router(a), target: a) -> Command(msg)
pub fn back_noop(router: Router(a)) -> Command(msg)
```
*(Existing `Location(a)` fields remain `route, url, hash, action, seq, index`; `memory`/`static`/`new_test_router` factor a private infallible constructor rather than `let assert Ok(...) = make(...)`.)*

---

### 4.8 Seam 7: `lui/virtualizer` (Zero Cross-Module Imports)

Pure Gleam, zero Core or FFI imports. Existing `Config`, `Model`, `VirtualItem`, `VisibleRange`, `Plan`, and all existing functions stay source-compatible; Sol **adds**:
```gleam
pub opaque type PreparedLayout

pub fn prepare(config: Config) -> PreparedLayout
pub fn prepare_for_model(model: Model, count: Int, item_size: Float) -> PreparedLayout
pub fn prepared_total_size(layout: PreparedLayout) -> Float
pub fn prepared_item_offset(layout: PreparedLayout, index: Int) -> Float
pub fn prepared_index_at_offset(layout: PreparedLayout, offset: Float) -> Int
pub fn prepared_visible_range(
  layout: PreparedLayout,
  scroll_offset: Float,
  viewport_size: Float,
  overscan: Int,
) -> VisibleRange
pub fn prepared_scroll_to_index(
  layout: PreparedLayout,
  index: Int,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
) -> Float
pub fn plan_with_layout(layout: PreparedLayout, model: Model, overscan: Int) -> Plan
```
Empty/non-intersecting visibility contract: `first_visible: 0, last_visible: -1` (both `VisibleRange` and `Plan`).

---

## 5. Phase 4 Integration Checklist & Deferred Post-Phase-3 Work

### Unavoidable Mechanical Caller Updates in Phase 4 (Before First `gleam build`)
1. **`src/lui/bench/routing_app.gleam:810-830`** (compiled as part of `src/`): handle `router.browser(...) -> Result(Router(a), NavigationError)` (plus `router.push`/`link_href` if used) and handle `Ok`/`Error` cleanly.
2. **`test/subsystems_test.gleam`**:
   - Router assertions (`~L1639-1740`): update `Navigated`/`Blocked`/`PatchNavigated` to `Ok(...)`, handle `Result` on `from_route`/`test_router_from_route`/`link_href`, adapt any custom `HistoryPort`.
   - Query assertions (`~L88-93`, `~L600-737`): update `cache_key` expectations to injective `q:...`, register scalar codecs (`query.string_codec()`, `query.int_codec()`) for hydrated scalar tests, update v2 snapshot expectations, and handle `FetchError(e)` in `fallible_fetch_command` tests. Preserve nested LIFO optimistic rollback assertions (`~L554-572`).
   - Virtualizer assertions (`~L2572-2594`): update empty-dataset / non-intersecting visibility expectations to `first_visible: 0, last_visible: -1`.
3. **`test/lui_test.gleam:1121`**: handle `Result` from `router.link_href`.
4. **Phase 4 Verification Gates:**
   - `gleam format --check src test && gleam build --warnings-as-errors && gleam test`
   - `pnpm run build` (Rolldown) + verify `dist/server.js` transitive chunks no longer include `document.createElement` / DOM event delegation
   - Dedicated regression tests covering cold-process `render_stack` keep-alive, real-browser history traversal/nested roots/dirty inputs/SVG adoption, query cancellation/reentrancy/LIFO rollback, SSR attribute/URL safety, feature swap, and `resolve_fallback`/flush containment.

### Deferred Post-Phase-3 Hygiene Migrations (Tracked Separately)
- Move `src/lui/bench/*.gleam` → `dev/lui/bench/` alongside `benchmark/` driver updates and replace `ffi.throw_error` in tests with a test-only throwing external (then delete `ffi.throw_error` from `src/lui/internal/ffi.gleam`).
- Seal public `Erased` representations (`Node`, `ChildSpec`, `HeadlessSpec`, `MountedRoot`, `MountOptions`, `StateCodec`/`QueryCodec` → JSON-document `String` or typed JSON AST) and split typed in-process `SharedKey`/`FeatureKey` tokens from serializable path names.
- Rename `as_dom_node`/`as_test_node` → `to_dom_node`/`to_test_node` (C §1.6) and eliminate remaining legacy `Bool` parameters (`replace_history`, `follow_end`, `require_protocol`) and lossy `route.print_url`/`print_path`.
