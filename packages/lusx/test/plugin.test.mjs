import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync } from "node:fs";
import { cp, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import { rolldown } from "rolldown";
import { lusxPlugin } from "../plugin/rolldown.mjs";

const TEST_DIR = dirname(fileURLToPath(import.meta.url));
const BUILD_DIR = resolve(TEST_DIR, "../build/dev/javascript/lusx");
const CARD_FIXTURE = resolve(BUILD_DIR, "fixtures/card_fixture.mjs");
const NAMED_FIXTURE = resolve(BUILD_DIR, "fixtures/named_fixture.mjs");
const SPREAD_FIXTURE = resolve(BUILD_DIR, "fixtures/spread_fixture.mjs");
const BAD_SPREAD_FIXTURE = resolve(BUILD_DIR, "fixtures/bad_spread_fixture.mjs");

const STEP3_FORBIDDEN_CORE = [
  "lusx/s.mjs",
  "lusx_fold_ffi.mjs",
];

function assertZeroRenderedModules(output, forbiddenSubpaths, buildDir = BUILD_DIR) {
  const rootNorm = buildDir.replace(/\\/g, "/");
  const chunks = output.filter((o) => o.type === "chunk");
  assert.ok(chunks.length > 0, "expected at least one JS chunk");
  for (const chunk of chunks) {
    for (const [id, mod] of Object.entries(chunk.modules ?? {})) {
      const normId = id.replace(/\\/g, "/");
      for (const sub of forbiddenSubpaths) {
        if (normId === `${rootNorm}/${sub}`) {
          assert.equal(
            mod?.renderedLength ?? 0,
            0,
            `Expected ${sub} (${normId}) to have renderedLength === 0 in chunk ${chunk.fileName}, got ${mod?.renderedLength}`,
          );
        }
      }
    }
  }
}

async function bundleEntry(input, pluginOptions = {}, extraInputCode = null, rolldownOptions = {}) {
  let capturedCss = "";
  const warnings = [];
  const virtualPlugins = extraInputCode
    ? [
        {
          name: "virtual-entry",
          resolveId(id) {
            if (id === "\0virtual-entry.mjs") return id;
            return null;
          },
          load(id) {
            if (id === "\0virtual-entry.mjs") return extraInputCode;
            return null;
          },
        },
      ]
    : [];

  const plugin = rolldownOptions.plugin ?? lusxPlugin({
    ...pluginOptions,
    onCss(css) {
      capturedCss = css;
    },
  });

  const bundle = await rolldown({
    input: extraInputCode ? "\0virtual-entry.mjs" : input,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    onwarn(warning) {
      warnings.push(warning);
    },
    plugins: [...virtualPlugins, plugin],
  });

  const { output } = await bundle.generate({ format: "esm", ...(rolldownOptions.output ?? {}) });
  await bundle.close();

  const jsChunk = output.find((o) => o.type === "chunk");
  const cssAsset = output.find((o) => o.type === "asset" && o.fileName === (pluginOptions.fileName ?? "lusx.css"));
  return {
    js: jsChunk ? jsChunk.code : "",
    css: cssAsset ? String(cssAsset.source) : "",
    capturedCss,
    warnings,
    output,
  };
}

test("folds static lusx.style, resolves cross-module tokens, and tree-shakes lusx/s & lusx_engine to 0 bytes", async () => {
  // Entry using ONLY static card_style + compact_override + render_card_html (no runtime c.alpha)
  const entryCode = `
    import { render_card_html, compact_override } from ${JSON.stringify(CARD_FIXTURE)};
    import { Some } from ${JSON.stringify(resolve(BUILD_DIR, "../gleam_stdlib/gleam/option.mjs"))};
    export function run() {
      return render_card_html(new Some(compact_override()));
    }
  `;

  const { js, css, output } = await bundleEntry(null, {}, entryCode);

  assert.ok(css.length > 0, "should emit non-empty lusx.css");
  // Cross-module tokens folded statically (Tailwind v4 oklch)
  assert.match(css, /--ui-surface:\s*oklch\(21% 0?\.006 285\.885\)/, "set_color(tokens.surface, zinc_900) emitted statically");
  assert.match(css, /background-color:\s*var\(--ui-surface\)/, "c.var(tokens.surface) emitted statically");
  assert.match(css, /border-top-left-radius:\s*var\(--ui-radius-card\)/, "rounded_var(tokens.radius_card) emitted statically");
  assert.match(css, /color:\s*oklch\(54\.6% 0?\.245 262\.881\)/, "tokens.brand (c.blue_600) emitted statically");

  // Tree-shaking verification: pure Gleam core, planner, and declaration library stripped completely
  assertZeroRenderedModules(output, [
    ...STEP3_FORBIDDEN_CORE,
    "lusx/c.mjs",
  ]);
  assert.doesNotMatch(js, /plan_module|fold_decls/, "pure Gleam planner/fold must be tree-shaken out");
  assert.doesNotMatch(js, /padding-top/, "lusx/s.mjs static declarations must be tree-shaken out");
  assert.doesNotMatch(js, /54\.6% 0\.245 262\.881/, "lusx/c.mjs static palette must be tree-shaken out");
  assert.match(js, /__c\(/, "static lusx.style folded to hoisted __c(...)");

  // Execute the compiled bundle and verify runtime override semantics!
  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const html = mod.run();
  assert.match(html, /class="[^"]+"/, "rendered HTML carries resolved atomic classes");
  // Verify `pt(0)` replaced `pt(6)` and `unset_pb` removed `pb(6)`
  const pt0Cls = css.match(/\.([a-z0-9]+)\s*\{\s*padding-top:\s*0;?\s*\}/)?.[1];
  const pt6Cls = css.match(/\.([a-z0-9]+)\s*\{\s*padding-top:\s*1\.5rem;?\s*\}/)?.[1];
  const pb6Cls = css.match(/\.([a-z0-9]+)\s*\{\s*padding-bottom:\s*1\.5rem;?\s*\}/)?.[1];
  const pr6Cls = css.match(/\.([a-z0-9]+)\s*\{\s*padding-right:\s*1\.5rem;?\s*\}/)?.[1];
  assert.ok(pt0Cls && pt6Cls && pb6Cls && pr6Cls, "expected padding rules in CSS");
  assert.ok(html.includes(pt0Cls), "overridden pt(0) class present");
  assert.ok(html.includes(pr6Cls), "untouched pr(6) class preserved");
  assert.ok(!html.includes(pt6Cls), "overridden pt(6) class removed");
  assert.ok(!html.includes(pb6Cls), "unset_pb class removed");
});

test("collapses static lusx.inline and lusx.part_inline directly to html.class / part.class with zero lusx runtime", async () => {
  const entryCode = `
    import { static_inline_only_node, static_part_builder } from ${JSON.stringify(CARD_FIXTURE)};
    export { static_inline_only_node, static_part_builder };
  `;

  const { js, css, output } = await bundleEntry(null, {}, entryCode);

  assert.match(css, /display:\s*flex/, "inline flex rule emitted");
  assert.match(css, /padding-left:\s*1rem/, "inline px(4) rule emitted");
  assert.match(css, /align-items:\s*center/, "part_inline items_center rule emitted");

  // Zero lusx runtime (no __c, no merge_styles, no apply_styles) in bundle!
  assertZeroRenderedModules(output, [
    ...STEP3_FORBIDDEN_CORE,
    "lusx_runtime_ffi.mjs",
    "lusx.mjs",
    "lusx/c.mjs",
  ]);
  assert.doesNotMatch(js, /merge_styles|apply_styles|__c\(|__d\(|plan_module|fold_decls/, "zero lusx runtime when only static inline/part_inline used");
  // Direct static class string passed to html.class / part.class
  assert.match(js, /"x[a-z0-9]{7}(?: x[a-z0-9]{7})+"/, "collapsed directly into a single static class string");
});

test("emits CSS rules in strictly deterministic cascade priority order (vars < longhands < LVFHA < attr < pseudo-elem < ascending @media)", async () => {
  const { css } = await bundleEntry(CARD_FIXTURE);

  const idxVar = css.indexOf("--ui-surface: oklch(21% .006 285.885)");
  const idxLonghand = css.indexOf("padding-top: 1.5rem;");
  const idxHover = css.indexOf(":hover {\n  background-color: oklch(27.4% .006 286.033);");
  const idxFocus = css.indexOf(":focus {\n  border-color: oklch(70.7% .165 254.624);");
  const idxFocusVis = css.indexOf(":focus-visible {\n  border-color: oklch(62.3% .214 259.815);");
  const idxActive = css.indexOf(":active {\n  background-color: oklch(44.2% .017 285.786);");
  const idxDisabled = css.indexOf(":disabled {\n  opacity: .4;");
  const idxData = css.indexOf('[data-state="open"]');
  const idxAria = css.indexOf('[aria-expanded="true"]');
  const idxBefore = css.indexOf(':before {\n  content: "*";');
  const idxDark = css.indexOf("@media (prefers-color-scheme: dark)");
  const idxSm = css.indexOf("@media (width >= 40rem)");
  const idxMdBase = css.indexOf("@media (width >= 48rem)");
  const idxMdHover = css.indexOf(":hover {\n    background-color: oklch(37% .013 285.805);");
  const idxLg = css.indexOf("@media (width >= 64rem)");

  const ordered = [
    ["var", idxVar],
    ["longhand", idxLonghand],
    ["hover", idxHover],
    ["focus", idxFocus],
    ["focus-visible", idxFocusVis],
    ["active", idxActive],
    ["disabled", idxDisabled],
    ["aria/data", Math.min(idxAria, idxData)],
    ["before", idxBefore],
    ["dark", idxDark],
    ["sm", idxSm],
    ["md", idxMdBase],
    ["md:hover", idxMdHover],
    ["lg", idxLg],
  ];

  for (const [name, pos] of ordered) {
    assert.ok(pos >= 0, `expected rule for ${name} to exist in emitted CSS`);
  }
  for (let i = 1; i < ordered.length; i++) {
    assert.ok(
      ordered[i - 1][1] < ordered[i][1],
      `expected ${ordered[i - 1][0]} (${ordered[i - 1][1]}) before ${ordered[i][0]} (${ordered[i][1]})`,
    );
  }
});

test("compiles dynamic atoms to var(--x-*) rules, handles pseudo dynamic vars, and cleans up inline vars on override/unset", async () => {
  const entryCode = `
    import {
      render_progress_html,
      render_dynamic_inline_html,
      make_full_override,
      make_unset_override,
    } from ${JSON.stringify(CARD_FIXTURE)};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { None, Some } from ${JSON.stringify(resolve(BUILD_DIR, "../gleam_stdlib/gleam/option.mjs"))};
    export function runBase() {
      return render_progress_html(42.5, blue_600, 4, new None());
    }
    export function runOverridden() {
      return render_progress_html(42.5, blue_600, 4, new Some(make_full_override()));
    }
    export function runUnset() {
      return render_progress_html(42.5, blue_600, 4, new Some(make_unset_override()));
    }
    export function runDynInline() {
      return render_dynamic_inline_html(120, 6);
    }
  `;

  const { js, css, output } = await bundleEntry(null, {}, entryCode);

  assertZeroRenderedModules(output, STEP3_FORBIDDEN_CORE);

  // Dynamic var CSS rules emitted
  const widthVarMatch = css.match(/\.([a-z0-9]+)\s*\{\s*width:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  const plVarMatch = css.match(/\.([a-z0-9]+)\s*\{\s*padding-left:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  const prVarMatch = css.match(/\.([a-z0-9]+)\s*\{\s*padding-right:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  const bgVarMatch = css.match(/\.([a-z0-9]+)\s*\{\s*background-color:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  const hoverBgVarMatch = css.match(/\.([a-z0-9]+):hover\s*\{\s*background-color:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);

  assert.ok(widthVarMatch, "dynamic width var rule emitted");
  assert.ok(plVarMatch && prVarMatch, "dynamic px shorthand expanded to pl & pr var rules");
  assert.ok(bgVarMatch && hoverBgVarMatch, "base bg and :hover bg got separate dynamic var rules");
  assert.notEqual(bgVarMatch[2], hoverBgVarMatch[2], "base bg var and :hover bg var must have distinct names");

  const [, wCls, wVar] = widthVarMatch;
  const [, plCls, plVar] = plVarMatch;
  const [, prCls, prVar] = prVarMatch;
  const [, , bgVar] = bgVarMatch;
  const [, , hoverBgVar] = hoverBgVarMatch;

  // Execute bundled JS and verify runtime HTML output!
  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);

  const baseHtml = mod.runBase();
  assert.ok(baseHtml.includes(wCls), "dynamic width class present");
  assert.ok(baseHtml.includes(`${wVar}:42.5%`), "dynamic width CSS var emitted inline");
  assert.ok(baseHtml.includes(`${plVar}:1rem`), "dynamic pl CSS var emitted inline");
  assert.ok(baseHtml.includes(`${prVar}:1rem`), "dynamic pr CSS var emitted inline");
  assert.ok(baseHtml.includes(`${bgVar}:oklch(54.6% 0.245 262.881)`), "dynamic bg CSS var emitted inline");
  assert.ok(baseHtml.includes(`${hoverBgVar}:color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)`), "dynamic :hover bg var emitted inline");

  // Override width with static w_full AND pl with static pl(0):
  // MUST strip both dynamic width class+var AND pl class+var, while keeping pr dynamic var!
  const overriddenHtml = mod.runOverridden();
  assert.ok(!overriddenHtml.includes(wCls), "overridden dynamic width class removed");
  assert.ok(!overriddenHtml.includes(wVar), "overridden dynamic width inline var removed");
  assert.ok(!overriddenHtml.includes(plCls), "overridden dynamic pl class removed");
  assert.ok(!overriddenHtml.includes(plVar), "overridden dynamic pl inline var removed");
  assert.ok(overriddenHtml.includes(prCls), "untouched dynamic pr class preserved");
  assert.ok(overriddenHtml.includes(`${prVar}:1rem`), "untouched dynamic pr inline var preserved");

  // Unset width removes dynamic width class + var without adding replacement
  const unsetHtml = mod.runUnset();
  assert.ok(!unsetHtml.includes(wCls), "unset dynamic width class removed");
  assert.ok(!unsetHtml.includes(wVar), "unset dynamic width inline var removed");

  // Dynamic inline helper sets both width and expanded px vars
  const dynInlineHtml = mod.runDynInline();
  assert.ok(dynInlineHtml.includes(`${wVar}:120px`), "dynamic inline width var emitted");
  assert.ok(dynInlineHtml.includes(`${plVar}:1.5rem`), "dynamic inline pl var emitted");
  assert.ok(dynInlineHtml.includes(`${prVar}:1.5rem`), "dynamic inline pr var emitted");
});

test("respects darkMode plugin option: media, class, and custom selector", async () => {
  const { css: mediaCss } = await bundleEntry(CARD_FIXTURE, { darkMode: "media" });
  assert.match(mediaCss, /@media \(prefers-color-scheme: dark\)\s*\{\s*\.x[a-z0-9]+\s*\{\s*background-color:\s*oklch\(14\.1% 0?\.005 285\.823\);?\s*\}\s*\}/);

  const { css: classCss } = await bundleEntry(CARD_FIXTURE, { darkMode: "class" });
  assert.match(classCss, /\.dark \.x[a-z0-9]+\s*\{\s*background-color:\s*oklch\(14\.1% 0?\.005 285\.823\);?\s*\}/);
  assert.doesNotMatch(classCss, /prefers-color-scheme/);

  const { css: selCss } = await bundleEntry(CARD_FIXTURE, {
    darkMode: { selector: '[data-theme="dark"]' },
  });
  assert.match(selCss, /\[data-theme="dark"\] \.x[a-z0-9]+\s*\{\s*background-color:\s*oklch\(14\.1% 0?\.005 285\.823\);?\s*\}/);
});

test("supports named imports, nested direct lusx.inline, and dynamic theme var setters", async () => {
  const entryCode = `
    import { named_import_style, nested_direct_inline } from ${JSON.stringify(NAMED_FIXTURE)};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { apply, style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { set_color } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { ColorVar } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/var.mjs"))};
    import { hover } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
    import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};

    const surfaceTok = new ColorVar("--ui-surface");
    export function run() {
      const comp = simple(
        "NamedFixture",
        () => stay(undefined),
        (m) => stay(m),
        () => apply(nested_direct_inline(), toList([named_import_style(blue_600)])),
      );
      return render_to_html(comp, undefined).html;
    }
    export function runHoverCascade(baseCol, hoverCol) {
      const st = style(toList([
        set_color(surfaceTok, baseCol),
        hover(toList([set_color(surfaceTok, hoverCol)])),
      ]));
      const comp = simple(
        "HoverVarCascade",
        () => stay(undefined),
        (m) => stay(m),
        () => apply(nested_direct_inline(), toList([st])),
      );
      return render_to_html(comp, undefined).html;
    }
  `;

  const { js, css, output } = await bundleEntry(null, {}, entryCode);

  assertZeroRenderedModules(output, STEP3_FORBIDDEN_CORE);
  assert.match(css, /display:\s*flex/, "named-import flex emitted");
  assert.match(css, /padding-left:\s*0?\.5rem/, "nested inline px(2) emitted");
  assert.match(css, /:hover\s*\{\s*background-color:\s*var\(--x-[a-z0-9]+\);?\s*\}/, "named-import dynamic hover bg emitted");
  const baseSurfaceMatch = css.match(/\.([a-z0-9]+)\s*\{\s*--ui-surface:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  const hoverSurfaceMatch = css.match(/\.([a-z0-9]+):hover\s*\{\s*--ui-surface:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  assert.ok(baseSurfaceMatch && hoverSurfaceMatch, "base and :hover set_color emit private --x-* CSS rules");
  assert.notEqual(baseSurfaceMatch[2], hoverSurfaceMatch[2], "base and :hover --ui-surface use distinct private --x-* vars");
  assert.doesNotMatch(js, /plan_module|fold_decls/, "pure Gleam planner/fold tree-shaken even with named imports");

  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const html = mod.run();
  assert.ok(html.includes(baseSurfaceMatch[1]), "base --ui-surface class emitted on element");
  assert.ok(html.includes(`${baseSurfaceMatch[2]}:oklch(54.6% 0.245 262.881)`), "dynamic set_color(tokens.surface, accent) sets private --x-* var inline");
  assert.ok(!html.includes("style=\"--ui-surface:"), "no direct inline --ui-surface that would override :hover");
  assert.match(html, /<span class="x[a-z0-9]+/, "nested direct lusx.inline collapsed cleanly on child span");

  const hoverHtml = mod.runHoverCascade({ css: "#111111" }, { css: "#222222" });
  assert.ok(hoverHtml.includes(baseSurfaceMatch[1]) && hoverHtml.includes(hoverSurfaceMatch[1]), "both base and :hover var classes present");
  assert.ok(hoverHtml.includes(`${baseSurfaceMatch[2]}:#111111`), "base private var inline value emitted");
  assert.ok(hoverHtml.includes(`${hoverSurfaceMatch[2]}:#222222`), ":hover private var inline value emitted");
  assert.ok(!hoverHtml.includes("--ui-surface:"), "no direct inline --ui-surface blocking :hover CSS rule cascade");
});

test("split-chunk bundle verifies zero renderedLength across all chunks with live-module positive control", async () => {
  const entryCode = `
    import { render_card_html } from ${JSON.stringify(CARD_FIXTURE)};
    import { None } from ${JSON.stringify(resolve(BUILD_DIR, "../gleam_stdlib/gleam/option.mjs"))};
    export function runMain() {
      return render_card_html(new None());
    }
    export async function loadSplit() {
      const m = await import(${JSON.stringify(SPREAD_FIXTURE)});
      return m.split_chunk_b_html();
    }
  `;

  const { css, output } = await bundleEntry(null, {}, entryCode);
  const chunks = output.filter((o) => o.type === "chunk");
  assert.ok(chunks.length >= 2, `expected >= 2 chunks for dynamic split import, got ${chunks.length}`);

  const findLive = (targetPath) =>
    chunks.some((c) => {
      const normTarget = targetPath.replace(/\\/g, "/");
      const entry = Object.entries(c.modules ?? {}).find(([id]) => id.replace(/\\/g, "/") === normTarget);
      return entry && entry[1].renderedLength > 0;
    });

  // Positive control: live modules actually have renderedLength > 0
  assert.ok(findLive(CARD_FIXTURE), "positive control: card_fixture.mjs must have renderedLength > 0");
  assert.ok(findLive(SPREAD_FIXTURE), "positive control: spread_fixture.mjs must have renderedLength > 0");

  // Negative assertion across EVERY chunk
  assertZeroRenderedModules(output, [
    ...STEP3_FORBIDDEN_CORE,
    "lusx/c.mjs",
  ]);
  assert.match(css, /padding-top:\s*0?\.5rem/, "split chunk CSS rule emitted");
});

test("parseSync preserves parenthesized expressions and UTF-16 offsets after non-ASCII BMP/astral prefix", async () => {
  const entryCode = `// ★ 日本語 🚀
import { style, inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
import { p, bg, flex, px } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
import { div, text } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html.mjs"))};
import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};

const makeNode = () => div(toList([text("ok")]));
export const folded = style(toList([(p(4)), (bg((blue_600)))]));
export function broken(unknownListExpr) { return style(unknownListExpr); }
export function runInline() {
  const comp = simple("Paren", () => stay(undefined), (m) => stay(m), () => inline((makeNode()), toList([(flex), (px(2))])));
  return render_to_html(comp, undefined).html;
}
`;

  const { js, css, warnings } = await bundleEntry(null, {}, entryCode);
  assert.equal(warnings.length, 1, "expected 1 diagnostic warning for unknownListExpr");
  const expectedPos = entryCode.indexOf("style(unknownListExpr)");
  assert.equal(warnings[0].pos, expectedPos, "warning.pos must match UTF-16 offset after BMP/astral prefix");
  assert.equal(warnings[0].loc?.line, 12, "warning.loc.line must match line 12");
  assert.equal(warnings[0].loc?.column, 49, "warning.loc.column must match column 49");

  assert.match(css, /padding-top:\s*1rem/, "parenthesized p(4) folded");
  assert.match(css, /background-color:\s*oklch\(54\.6% 0?\.245 262\.881\)/, "parenthesized bg((blue_600)) folded");
  assert.match(css, /display:\s*flex/, "parenthesized inline flex folded");
  assert.match(css, /padding-left:\s*0?\.5rem/, "parenthesized inline px(2) folded");

  // Without the unextractable `broken` site, parenthesized non-ASCII module tree-shakes internal Gleam core to 0
  const cleanCode = entryCode.replace("export function broken(unknownListExpr) { return style(unknownListExpr); }\n", "");
  const clean = await bundleEntry(null, {}, cleanCode);
  assert.equal(clean.warnings.length, 0);
  assertZeroRenderedModules(clean.output, [...STEP3_FORBIDDEN_CORE, "lusx/c.mjs"]);

  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const html = mod.runInline();
  assert.match(html, /<div class="x[a-z0-9]+ x[a-z0-9]+ x[a-z0-9]+">ok<\/div>/);
});

test("folds toList(elements, tail) spread lists and rejects unknown tail or new Empty(extra) with 0 leaked CSS", async () => {
  // Valid Gleam spread + JS toList(elems, tail) + prepend + new Empty() + List$Empty$const
  const validCode = `
    import { inline_spread_style } from ${JSON.stringify(SPREAD_FIXTURE)};
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p, m, flex, bg, color, text_sm } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600, white } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { toList, prepend, Empty, List$Empty$const } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export const s1 = inline_spread_style();
    export const s2 = style(toList([m(2)], toList([bg(blue_600), text_sm])));
    export const s3 = style(prepend(p(6), toList([flex], new Empty())));
    export const s4 = style(toList([color(white)], List$Empty$const));
  `;
  const valid = await bundleEntry(null, {}, validCode);
  assert.equal(valid.warnings.length, 0);
  assert.match(valid.css, /margin-top:\s*0?\.5rem/);
  assert.match(valid.css, /padding-top:\s*1\.5rem/);
  assert.match(valid.css, /background-color:\s*oklch\(54\.6% 0?\.245 262\.881\)/);
  assert.match(valid.css, /color:\s*#fff/);
  assertZeroRenderedModules(valid.output, [...STEP3_FORBIDDEN_CORE, "lusx/c.mjs"]);

  // Unknown tail -> warning, unrewritten, 0 leaked CSS
  const unknownTailCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p, bg } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export function run(tail) {
      return style(toList([p(4), bg(blue_600)], tail));
    }
  `;
  const badTail = await bundleEntry(null, {}, unknownTailCode);
  assert.equal(badTail.warnings.length, 1);
  assert.equal(badTail.css, "", "0 CSS rules may leak when tail is unknown");
  assert.match(badTail.js, /toList\(/, "call site remains unrewritten");

  // Gleam spread_style() with non-const local tail also warns and leaks 0 CSS
  const gleamBadTailCode = `
    import { spread_style } from ${JSON.stringify(BAD_SPREAD_FIXTURE)};
    export { spread_style };
  `;
  const gleamBad = await bundleEntry(null, {}, gleamBadTailCode);
  assert.equal(gleamBad.warnings.length, 1);
  assert.equal(gleamBad.css, "", "0 CSS rules may leak from Gleam non-const tail");

  // new Empty(extra) rejected
  const badEmptyCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p, bg } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { toList, Empty } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export function run(extra) {
      return style(toList([p(4), bg(blue_600)], new Empty(extra)));
    }
  `;
  const badEmpty = await bundleEntry(null, {}, badEmptyCode);
  assert.equal(badEmpty.warnings.length, 1);
  assert.equal(badEmpty.css, "", "0 CSS rules may leak when new Empty(extra) has arguments");
  assert.match(badEmpty.js, /new Empty\(/, "call site with new Empty(extra) remains unrewritten");
});

test("respects lexical scope shadowing (param, block let/const TDZ, hoisted var, switch) and avoids emitted identifier collisions", async () => {
  const shadowCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p, bg } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};

    export function shadowParam(bg) {
      return style(toList([p(4), bg(blue_600)]));
    }
    export function shadowBlockConst(flag) {
      if (flag) {
        const r = style(toList([bg(blue_600)]));
        const bg = () => null;
        return r;
      }
      return null;
    }
    export function shadowHoistedVar(flag) {
      const r = flag ? style(toList([bg(blue_600)])) : null;
      if (!flag) {
        var bg = () => null;
      }
      return r;
    }
    export function shadowSwitch(k) {
      switch (k) {
        case 1:
          const bg = () => null;
          return bg;
        case 2:
          return style(toList([bg(blue_600)]));
      }
    }
    export function shadowStyle(style) {
      return style(toList([p(4)]));
    }
  `;
  const shadowed = await bundleEntry(null, {}, shadowCode);
  assert.equal(shadowed.warnings.length, 4, "all 4 shadowed bg sites warn instead of miscompiling lusx/s.bg");
  assert.equal(shadowed.css, "", "0 CSS rules emitted when lusx/s.bg or lusx.style is shadowed");

  // Collision with emitted $html, $lusx_rt, $lusx_0, _t, _e0
  const collisionCode = `
    import { style, inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p, w_px, w_full } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { div, text } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html.mjs"))};
    import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
    import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};

    const $html = "user-html";
    const $lusx_rt = "user-rt";
    const $lusx_0 = "user-0";

    export function run(dynW) {
      const _t = "user-t";
      const _e0 = "user-e0";
      const st = style(toList([p(4)]));
      const comp = simple("Coll", () => stay(undefined), (m) => stay(m), () =>
        inline(div(toList([text("ok")])), toList([w_px(dynW()), w_full]))
      );
      return {
        markers: [$html, $lusx_rt, $lusx_0, _t, _e0],
        html: render_to_html(comp, undefined).html,
        st,
      };
    }
  `;
  const collided = await bundleEntry(null, {}, collisionCode);
  assert.equal(collided.warnings.length, 0);
  assert.match(collided.css, /width:\s*100%/);
  assert.doesNotMatch(collided.css, /width:\s*var\(/);

  const mod = await import(`data:text/javascript;base64,${Buffer.from(collided.js).toString("base64")}`);
  let called = 0;
  const res = mod.run(() => { called++; return 99; });
  assert.equal(called, 1);
  assert.deepEqual(res.markers, ["user-html", "user-rt", "user-0", "user-t", "user-e0"]);
  assert.match(res.html, /<div class="xq64pi2t">ok<\/div>/);
});

test("rejects fake suffix paths (foo/lusx.mjs, foo/gleam.mjs, foo/lui/html.mjs)", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-fake-suffix-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const { mkdir } = await import("node:fs/promises");
  await mkdir(join(dir, "foo/lusx"), { recursive: true });
  await mkdir(join(dir, "foo/lui"), { recursive: true });
  await writeFile(join(dir, "foo/lusx.mjs"), `export const style = (x) => ({ fakeStyle: x });`);
  await writeFile(join(dir, "foo/lusx/s.mjs"), `export const p = (n) => ({ fakeP: n });`);
  await writeFile(join(dir, "foo/gleam.mjs"), `
    export class Empty {}
    export const List$Empty$const = new Empty();
    export function toList(arr) { return arr; }
    export function prepend(h, t) { return [h, ...t]; }
  `);
  await writeFile(join(dir, "foo/lui/html.mjs"), `export function class$(n, c) { return { fakeHtml: n, c }; }`);

  // 1. Fake foo/lusx.mjs + foo/lusx/s.mjs + foo/gleam.mjs -> completely ignored, 0 warnings, 0 CSS
  const fakeEntry = join(dir, "entry_fake.mjs");
  await writeFile(fakeEntry, `
    import { style } from "./foo/lusx.mjs";
    import { p } from "./foo/lusx/s.mjs";
    import { toList } from "./foo/gleam.mjs";
    export const out = style(toList([p(4)]));
  `);
  const fakeRes = await bundleEntry(fakeEntry);
  assert.equal(fakeRes.warnings.length, 0);
  assert.equal(fakeRes.css, "");

  // 2. Real lusx.mjs + real lusx/s.mjs + FAKE foo/gleam.mjs -> foo/gleam.mjs rejected with warning, 0 CSS
  const fakeGleamEntry = join(dir, "entry_fake_gleam.mjs");
  await writeFile(fakeGleamEntry, `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from "./foo/gleam.mjs";
    export const out = style(toList([p(4)]));
  `);
  const fakeGleamRes = await bundleEntry(fakeGleamEntry);
  assert.equal(fakeGleamRes.warnings.length, 1);
  assert.equal(fakeGleamRes.css, "");

  // 3. Real lusx.inline + real gleam.mjs alongside unused import from foo/lui/html.mjs -> uses real lui/html.mjs
  const realInlineEntry = join(dir, "entry_real_inline.mjs");
  await writeFile(realInlineEntry, `
    import { inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { p } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { div, text } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html.mjs"))};
    import { class$ as fakeClass } from "./foo/lui/html.mjs";
    import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
    import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};
    export { fakeClass };
    export function run() {
      const comp = simple("RealHtml", () => stay(undefined), (m) => stay(m), () => inline(div(toList([text("ok")])), toList([p(4)])));
      return render_to_html(comp, undefined).html;
    }
  `);
  const realRes = await bundleEntry(realInlineEntry);
  assert.equal(realRes.warnings.length, 0);
  assert.match(realRes.css, /padding-top:\s*1rem/);
  const mod = await import(`data:text/javascript;base64,${Buffer.from(realRes.js).toString("base64")}`);
  assert.match(mod.run(), /<div class="x[a-z0-9 ]+">ok<\/div>/);
});

test("per-call-site staging emits source-located warning and commits 0 CSS on partial fold failure", async () => {
  const entryCode = `
import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
import { p, bg, m, border_w } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};

export const goodSite = style(toList([m(2)]));
export function badSite(dynW) {
  return style(toList([p(6), bg(blue_600), border_w(dynW)]));
}
`;
  const { js, css, warnings } = await bundleEntry(null, {}, entryCode);
  assert.equal(warnings.length, 1);
  assert.equal(warnings[0].pos, entryCode.indexOf("style(toList([p(6)"));
  assert.equal(warnings[0].loc?.line, 9);
  assert.equal(warnings[0].loc?.column, 9);
  assert.match(warnings[0].message, /border_w/);

  // Valid sibling committed
  assert.match(css, /margin-top:\s*0?\.5rem/);
  // Zero rules leaked from partially valid failing site
  assert.doesNotMatch(css, /padding-top:\s*1\.5rem/, "p(6) from failed site must not leak");
  assert.doesNotMatch(css, /54\.6% 0?\.245 262\.881/, "bg(blue_600) from failed site must not leak");
  assert.match(js, /border_w\(/, "failed call site left unrewritten");
});

test("preserves strict left-to-right single evaluation order, short-circuits on throw, and guards await/yield/arguments/super IIFE hazards", async () => {
  // 1. Target-before-decls, 2-arg utility, interleaved setters, overwritten dynamic ops (0 dead CSS/var)
  const orderCode = `
    import { style, inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_px, w_frac, px, w_full, set_color, set_len_px } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600, red_500 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { ColorVar, LenVar } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/var.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { div, text } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html.mjs"))};
    import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
    import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};

    const surfaceVar = new ColorVar("--ui-surface");
    const radiusVar = new LenVar("--ui-radius");

    export function runOrder(trace, step) {
      const makeNode = () => { trace.push("target"); return div(toList([text("ord")])); };
      const comp = simple("Ord", () => stay(undefined), (m) => stay(m), () =>
        inline(makeNode(), toList([
          w_px(step("w", 120)),
          w_frac(step("f1", 1), step("f2", 4)),
          px(step("px", 4)),
          w_full,
          set_color(surfaceVar, step("c1", red_500)),
          set_color(surfaceVar, blue_600),
          set_len_px(radiusVar, step("r", 8)),
        ]))
      );
      return render_to_html(comp, undefined).html;
    }

    export function runTwoArg(step) {
      return style(toList([w_frac(step("num", 1), step("den", 4))]));
    }

    export function runAllOverwritten(trace, step) {
      const makeNode = () => { trace.push("target"); return div(toList([text("dead")])); };
      const comp = simple("Dead", () => stay(undefined), (m) => stay(m), () =>
        inline(makeNode(), toList([w_px(step("w", 99)), w_full]))
      );
      return render_to_html(comp, undefined).html;
    }

    export function runThrow(step, boom) {
      return style(toList([w_px(step("a", 10)), px(boom()), bg_placeholder(step), w_full]));
    }
    function bg_placeholder(s) { return s("c", 1); }
  `;

  // Fix runThrow to use s.bg so valid dynamic op is present after boom()
  const orderCodeFixed = orderCode.replace(
    "import { w_px, w_frac, px, w_full, set_color, set_len_px }",
    "import { w_px, w_frac, px, w_full, set_color, set_len_px, bg }",
  ).replace("bg_placeholder(step)", "bg(step(\"c\", blue_600))")
   .replace("function bg_placeholder(s) { return s(\"c\", 1); }", "");

  const res = await bundleEntry(null, {}, orderCodeFixed);
  assert.equal(res.warnings.length, 0);
  const radiusRuleMatch = res.css.match(/\.([a-z0-9]+)\s*\{\s*--ui-radius:\s*var\((--x-[a-z0-9]+)\);?\s*\}/);
  assert.ok(radiusRuleMatch, "set_len_px emits cascade-safe private --x-* CSS rule for --ui-radius");
  const [, radiusCls, radiusPrivateVar] = radiusRuleMatch;
  const mod = await import(`data:text/javascript;base64,${Buffer.from(res.js).toString("base64")}`);

  const trace1 = [];
  const step1 = (label, val) => { trace1.push(label); return val; };
  const html1 = mod.runOrder(trace1, step1);
  assert.deepEqual(trace1, ["target", "w", "f1", "f2", "px", "c1", "r"]);
  assert.ok(html1.includes("xq64pi2t"), "w_full class present");
  assert.ok(html1.includes(radiusCls), "surviving set_len_px class emitted");
  assert.ok(html1.includes(`${radiusPrivateVar}:8px`), "surviving set_len_px private --x-* var emitted");
  assert.ok(!html1.includes("--ui-radius:8px"), "no direct inline --ui-radius overriding conditional rules");
  assert.ok(!html1.includes("63.7% 0.237 25.331"), "overwritten red_500 setter must not emit inline var");
  assert.ok(!html1.includes("120px"), "overwritten w_px value must not emit inline var");
  assert.ok(!html1.includes("25%"), "overwritten w_frac value must not emit inline var");
  assert.ok(html1.includes("1rem"), "surviving px(4) dynamic vars emitted");

  const trace2 = [];
  const st2 = mod.runTwoArg((label, val) => { trace2.push(label); return val; });
  assert.deepEqual(trace2, ["num", "den"]);
  assert.equal(st2.s.w[2], "25%");

  const trace3 = [];
  const html3 = mod.runAllOverwritten(trace3, (label, val) => { trace3.push(label); return val; });
  assert.deepEqual(trace3, ["target", "w"]);
  assert.match(html3, /<div class="xq64pi2t">dead<\/div>/, "no inline --x-* vars on overwritten target");

  const trace4 = [];
  assert.throws(() => {
    mod.runThrow(
      (label, val) => { trace4.push(label); return val; },
      () => { trace4.push("boom"); throw new Error("boom"); },
    );
  }, /boom/);
  assert.deepEqual(trace4, ["a", "boom"], "must short-circuit before evaluating step('c')");

  // Standalone all-overwritten bundle must emit 0 dynamic CSS rules
  const deadDynOnly = await bundleEntry(null, {}, `
    import { inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_px, w_full } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { div, text } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html.mjs"))};
    export function run(step) {
      return inline(div(toList([text("x")])), toList([w_px(step()), w_full]));
    }
  `);
  assert.equal(deadDynOnly.warnings.length, 0);
  assert.match(deadDynOnly.css, /width:\s*100%/);
  assert.ok(!deadDynOnly.css.includes("var(--x-"), "0 dynamic --x-* CSS rules emitted for overwritten dynamic op");

  // IIFE hazard guards: await / yield / arguments / super when IIFE is needed, vs safe non-IIFE await
  const hazardCode = `
    import { style, inline } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_px, w_full } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export async function fAwait(p, dyn) { return inline(await p, toList([w_px(dyn()), w_full])); }
    export function* fYield() { return style(toList([w_px(yield 1), w_full])); }
    export function fArgs() { return style(toList([w_px(arguments[0]), w_full])); }
    class Base { w() { return 10; } }
    export class Sub extends Base { m() { return style(toList([w_px(super.w()), w_full])); } }
  `;
  const haz = await bundleEntry(null, {}, hazardCode);
  assert.equal(haz.warnings.length, 4, "all 4 IIFE hazards emit warnings");
  for (const w of haz.warnings) {
    assert.match(w.message, /await, yield, arguments, or super/);
  }
  assert.equal(haz.css, "", "0 CSS rules committed when IIFE hazard prevents rewrite");

  const awaitSafeCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_px } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export async function fAwaitSafe(p) { return style(toList([w_px(await p)])); }
  `;
  const awaitSafe = await bundleEntry(null, {}, awaitSafeCode);
  assert.equal(awaitSafe.warnings.length, 0);
  assert.match(awaitSafe.css, /width:\s*var\(--x-[a-z0-9]+\)/);
});

test("maintains canonical float parity between uncompiled Gleam, static compile, and compiled dynamic --x-* runtime values", async () => {
  const lusxRuntime = await import(resolve(BUILD_DIR, "lusx.mjs"));
  const sMod = await import(resolve(BUILD_DIR, "lusx/s.mjs"));
  const cMod = await import(resolve(BUILD_DIR, "lusx/c.mjs"));
  const varMod = await import(resolve(BUILD_DIR, "lusx/var.mjs"));
  const gleamMod = await import(resolve(BUILD_DIR, "gleam.mjs"));

  const entryCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_pct, w_rem, w_frac, set_len_rem, bg } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { oklch } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { LenVar } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/var.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};

    const lv = new LenVar("--parity-len");

    export const stat = {
      pct0: style(toList([w_pct(0.0)])),
      pctNeg0: style(toList([w_pct(-0.0)])),
      pct50: style(toList([w_pct(50.0)])),
      pctTiny: style(toList([w_pct(1.0e-7)])),
      rem0: style(toList([w_rem(0.0)])),
      remNeg0: style(toList([w_rem(-0.0)])),
      rem2: style(toList([w_rem(2.0)])),
      remTiny: style(toList([w_rem(1.0e-7)])),
      fracHalf: style(toList([w_frac(1, 2)])),
      fracZero: style(toList([w_frac(1, 0)])),
      fracNeg: style(toList([w_frac(1, -2)])),
      setLen2: style(toList([set_len_rem(lv, 2.0)])),
      oklchVal: style(toList([bg(oklch(0.7, 0.0, 250.0))])),
    };

    export function dyn(n, d) {
      return {
        get pct() { return style(toList([w_pct(n())])); },
        get rem() { return style(toList([w_rem(n())])); },
        get frac() { return style(toList([w_frac(n(), d())])); },
        get setLen() { return style(toList([set_len_rem(lv, n())])); },
      };
    }
  `;

  const { js, css, warnings } = await bundleEntry(null, { lightningcss: false }, entryCode);
  assert.equal(warnings.length, 0);
  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const lv = varMod.len_var("--parity-len");

  const uncompiled = (decl) => lusxRuntime.to_class_string(gleamMod.toList([lusxRuntime.style(gleamMod.toList([decl]))]));
  const staticClass = (st) => lusxRuntime.to_class_string(gleamMod.toList([st]));

  // Uncompiled == Static Compiled class hashes
  assert.equal(staticClass(mod.stat.pct0), uncompiled(sMod.w_pct(0.0)));
  assert.equal(staticClass(mod.stat.pctNeg0), uncompiled(sMod.w_pct(-0.0)));
  assert.equal(staticClass(mod.stat.pct50), uncompiled(sMod.w_pct(50.0)));
  assert.equal(staticClass(mod.stat.pctTiny), uncompiled(sMod.w_pct(1.0e-7)));
  assert.equal(staticClass(mod.stat.rem0), uncompiled(sMod.w_rem(0.0)));
  assert.equal(staticClass(mod.stat.remNeg0), uncompiled(sMod.w_rem(-0.0)));
  assert.equal(staticClass(mod.stat.rem2), uncompiled(sMod.w_rem(2.0)));
  assert.equal(staticClass(mod.stat.remTiny), uncompiled(sMod.w_rem(1.0e-7)));
  assert.equal(staticClass(mod.stat.fracHalf), uncompiled(sMod.w_frac(1, 2)));
  assert.equal(staticClass(mod.stat.fracZero), uncompiled(sMod.w_frac(1, 0)));
  assert.equal(staticClass(mod.stat.fracNeg), uncompiled(sMod.w_frac(1, -2)));
  assert.equal(staticClass(mod.stat.setLen2), uncompiled(sMod.set_len_rem(lv, 2.0)));
  assert.equal(staticClass(mod.stat.oklchVal), uncompiled(sMod.bg(cMod.oklch(0.7, 0.0, 250.0))));

  // Static CSS rules exact canonical strings
  assert.ok(css.includes("{width:0%}"));
  assert.ok(css.includes("{width:50%}"));
  assert.ok(css.includes("{width:1e-7%}"));
  assert.ok(css.includes("{width:0}"));
  assert.ok(css.includes("{width:2rem}"));
  assert.ok(css.includes("{width:1e-7rem}"));
  assert.ok(css.includes("{--parity-len:2rem}"));
  assert.ok(css.includes("{background-color:oklch(0.7 0 250)}"));

  // Dynamic compiled runtime values match canonical static values
  assert.equal(mod.dyn(() => 0.0, () => 2).pct.s.w[2], "0%");
  assert.equal(mod.dyn(() => -0.0, () => 2).pct.s.w[2], "0%");
  assert.equal(mod.dyn(() => 50.0, () => 2).pct.s.w[2], "50%");
  assert.equal(mod.dyn(() => 1.0e-7, () => 2).pct.s.w[2], "1e-7%");
  assert.equal(mod.dyn(() => 0.0, () => 2).rem.s.w[2], "0");
  assert.equal(mod.dyn(() => -0.0, () => 2).rem.s.w[2], "0");
  assert.equal(mod.dyn(() => 2.0, () => 2).rem.s.w[2], "2rem");
  assert.equal(mod.dyn(() => 1.0e-7, () => 2).rem.s.w[2], "1e-7rem");
  assert.equal(mod.dyn(() => 1, () => 2).frac.s.w[2], "50%");
  assert.equal(mod.dyn(() => 1, () => 0).frac.s.w[2], "0%");
  assert.equal(mod.dyn(() => 1, () => -2).frac.s.w[2], "0%");
  assert.equal(mod.dyn(() => 2.0, () => 2).setLen.s["var:--parity-len"][2], "2rem");
});

test("regression: canonical float parity between static compile and dynamic --x-* runtime for positive-exponent scientific notation (1.0e21, 1.5e21)", async () => {
  const entryCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { w_pct, w_rem } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};

    export const statPct = style(toList([w_pct(1.0e21)]));
    export const statRem = style(toList([w_rem(1.5e21)]));

    export function dyn(n) {
      return {
        pct: style(toList([w_pct(n())])),
        rem: style(toList([w_rem(n())])),
      };
    }
  `;
  const { js, css, warnings } = await bundleEntry(null, { lightningcss: false }, entryCode);
  assert.equal(warnings.length, 0);
  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const staticPctVal = css.match(/\{width:([^}]+%)\}/)?.[1];
  const staticRemVal = css.match(/\{width:([^}]+rem)\}/)?.[1];
  assert.ok(staticPctVal && staticRemVal, `expected static scientific rules in CSS: ${css}`);
  assert.equal(
    mod.dyn(() => 1.0e21).pct.s.w[2],
    staticPctVal,
    "compiled dynamic __fmt_pct(1.0e21) must match static compiled CSS value",
  );
  assert.equal(
    mod.dyn(() => 1.5e21).rem.s.w[2],
    staticRemVal,
    "compiled dynamic __fmt_rem(1.5e21) must match static compiled CSS value",
  );
});

test("resolves const vs let/var, export * barrels, explicit precedence, ambiguity, cycles, watch rebuilds, and tree-shaken dead modules", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-graph-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const lusxPath = JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"));
  const sPath = JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"));
  const cPath = JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"));
  const gleamPath = JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"));

  // 1. Cross-module barrel, explicit precedence, diamond, ambiguous export *, cycle, let/var ignored
  await writeFile(join(dir, "tokens_a.mjs"), `
    import { blue_600, emerald_500 } from ${cPath};
    export const pad = 4;
    export const accent = blue_600;
    export function brand() { return emerald_500; }
    export const dup = 2;
  `);
  await writeFile(join(dir, "tokens_b.mjs"), `
    import { red_500 } from ${cPath};
    export const accent = red_500;
    export const dup = 6;
  `);
  await writeFile(join(dir, "diamond.mjs"), `export const shared = 8;`);
  await writeFile(join(dir, "d1.mjs"), `export * from "./diamond.mjs";`);
  await writeFile(join(dir, "d2.mjs"), `export * from "./diamond.mjs";`);
  await writeFile(join(dir, "barrel.mjs"), `
    import { amber_500 } from ${cPath};
    export * from "./tokens_a.mjs";
    export * from "./d1.mjs";
    export * from "./d2.mjs";
    export * from "./tokens_b.mjs";
    export { pad as aliasedPad } from "./tokens_a.mjs";
    export const accent = amber_500;
  `);
  await writeFile(join(dir, "cyc_a.mjs"), `export * from "./cyc_b.mjs"; export const cycVal = 2;`);
  await writeFile(join(dir, "cyc_b.mjs"), `export * from "./cyc_a.mjs"; export const cycOther = 4;`);

  const graphEntry = join(dir, "graph_entry.mjs");
  await writeFile(graphEntry, `
    import { style } from ${lusxPath};
    import { bg, border_w, m } from ${sPath};
    import { toList } from ${gleamPath};
    import { aliasedPad, brand, accent, shared } from "./barrel.mjs";
    import * as BarrelNS from "./barrel.mjs";
    import { cycVal, cycOther } from "./cyc_a.mjs";

    let letPad = 4;
    var varPad = 6;
    const constPad = 2;

    export const okBarrel = style(toList([border_w(aliasedPad), bg(brand()), m(shared)]));
    export const okExplicit = style(toList([bg(accent)]));
    export const okCycle = style(toList([border_w(cycVal), m(cycOther)]));
    export const okConst = style(toList([border_w(constPad)]));
    export const badLet = style(toList([border_w(letPad)]));
    export const badVar = style(toList([border_w(varPad)]));
    export const badDup = style(toList([border_w(BarrelNS.dup)]));
  `);

  const graphRes = await bundleEntry(graphEntry);
  const lusxWarnings = graphRes.warnings.filter((w) => w.plugin === "lusx");
  assert.equal(lusxWarnings.length, 3, "letPad, varPad, and ambiguous dup warn while barrel/explicit/diamond/cycle/const fold");
  assert.match(graphRes.css, /border-top-width:\s*4px/, "aliasedPad folded");
  assert.match(graphRes.css, /background-color:\s*oklch\(69\.6% 0?\.17 162\.48\)/, "0-arg getter brand() folded");
  assert.match(graphRes.css, /margin-top:\s*2rem/, "diamond shared=8 folded");
  assert.match(graphRes.css, /background-color:\s*oklch\(76\.9% 0?\.188 70\.08\)/, "explicit export accent overrides export *");
  assert.ok(!/54\.6% 0?\.245 262\.881/.test(graphRes.css) && !/63\.7% 0?\.237 25\.331/.test(graphRes.css), "shadowed export * accent colors absent");
  assert.match(graphRes.css, /border-top-width:\s*2px/, "cycle cycVal & constPad folded");
  assert.match(graphRes.css, /margin-top:\s*1rem/, "cycle cycOther=4 folded");
  assert.doesNotMatch(graphRes.css, /border-top-width:\s*6px/, "varPad=6 / ambiguous dup=6 not statically folded");

  // 2. Two-consumer watch rebuild (addWatchFile + stale CSS removal when token changes or site removed)
  const watchTokens = join(dir, "watch_tokens.mjs");
  const watchBarrel = join(dir, "watch_barrel.mjs");
  const consumerA = join(dir, "consumer_a.mjs");
  const consumerB = join(dir, "consumer_b.mjs");
  const deadMod = join(dir, "dead_mod.mjs");
  const watchEntry = join(dir, "watch_entry.mjs");

  await writeFile(watchTokens, `import { blue_600 } from ${cPath}; export const tok = blue_600;`);
  await writeFile(watchBarrel, `export * from "./watch_tokens.mjs";`);
  await writeFile(consumerA, `
    import { style } from ${lusxPath};
    import { bg, m } from ${sPath};
    import { toList } from ${gleamPath};
    import { tok } from "./watch_barrel.mjs";
    export const aStyle = () => style(toList([bg(tok), m(10)]));
  `);
  await writeFile(consumerB, `
    import { style } from ${lusxPath};
    import { bg, p } from ${sPath};
    import { toList } from ${gleamPath};
    import { tok } from "./watch_barrel.mjs";
    export const bStyle = () => style(toList([bg(tok), p(2)]));
  `);
  await writeFile(deadMod, `
    import { style } from ${lusxPath};
    import { bg, m } from ${sPath};
    import { red_500 } from ${cPath};
    import { toList } from ${gleamPath};
    export const deadStyle = () => style(toList([bg(red_500), m(12)]));
  `);
  await writeFile(watchEntry, `
    import { aStyle } from "./consumer_a.mjs";
    import { bStyle } from "./consumer_b.mjs";
    import { deadStyle } from "./dead_mod.mjs";
    export function run() {
      if (false) return deadStyle();
      return [aStyle(), bStyle()];
    }
  `);

  const watchedByConsumer = new Map();
  let lastCss = "";
  const rawPlugin = lusxPlugin({
    onCss(css) { lastCss = css; },
  });
  const spyPlugin = {
    ...rawPlugin,
    async transform(code, id) {
      const watches = new Set();
      const origAddWatch = this.addWatchFile.bind(this);
      const ctx = Object.create(this, {
        addWatchFile: {
          value(dep) {
            watches.add(dep);
            return origAddWatch(dep);
          },
        },
      });
      const res = await rawPlugin.transform.call(ctx, code, id);
      if (watches.size) watchedByConsumer.set(id, watches);
      return res;
    },
  };

  // Build 1: initial build
  const b1 = await bundleEntry(watchEntry, {}, null, { plugin: spyPlugin });
  assert.match(b1.css, /background-color:\s*oklch\(54\.6% 0?\.245 262\.881\)/);
  assert.match(b1.css, /margin-top:\s*2\.5rem/);
  assert.match(b1.css, /padding-top:\s*0?\.5rem/);
  // Dead tree-shaken module emits 0 CSS
  assert.doesNotMatch(b1.css, /63\.7% 0?\.237 25\.331/, "dead_mod red_500 must not emit CSS");
  assert.doesNotMatch(b1.css, /margin-top:\s*3rem/, "dead_mod m(12) must not emit CSS");
  const deadEntry = Object.entries(b1.output.find((o) => o.type === "chunk").modules)
    .find(([id]) => id.replace(/\\/g, "/") === deadMod.replace(/\\/g, "/"));
  assert.ok(!deadEntry || deadEntry[1].renderedLength === 0, "dead_mod.mjs must have renderedLength === 0");

  // Both consumers watched both watch_barrel.mjs and transitive watch_tokens.mjs
  for (const cFile of [consumerA, consumerB]) {
    const w = watchedByConsumer.get(cFile);
    assert.ok(w?.has(watchBarrel), `${cFile} must call addWatchFile on watch_barrel.mjs`);
    assert.ok(w?.has(watchTokens), `${cFile} must call addWatchFile on transitive watch_tokens.mjs`);
  }

  // Build 2: change token color -> watchChange + rebuild removes stale blue_600 and emits emerald_500
  await writeFile(watchTokens, `import { emerald_500 } from ${cPath}; export const tok = emerald_500;`);
  rawPlugin.watchChange(watchTokens);
  watchedByConsumer.clear();
  const b2 = await bundleEntry(watchEntry, {}, null, { plugin: spyPlugin });
  assert.match(b2.css, /background-color:\s*oklch\(69\.6% 0?\.17 162\.48\)/);
  assert.doesNotMatch(b2.css, /54\.6% 0?\.245 262\.881/, "stale token CSS rule removed after token change");

  // Build 3: remove call site from consumerA -> consumerA stale CSS (margin-top:2.5rem) removed while consumerB stays
  await writeFile(consumerA, `export const aStyle = () => ({ s: {} });`);
  rawPlugin.watchChange(consumerA);
  const b3 = await bundleEntry(watchEntry, {}, null, { plugin: spyPlugin });
  assert.doesNotMatch(b3.css, /margin-top:\s*2\.5rem/, "stale consumerA CSS removed when site removed");
  assert.match(b3.css, /background-color:\s*oklch\(69\.6% 0?\.17 162\.48\)/);
  assert.match(b3.css, /padding-top:\s*0?\.5rem/);
  assert.equal(lastCss, b3.css);
});

test("lusx_gen --check passes cleanly on repo specs and rejects malformed specs or drifted outputs without mutating repo", async (t) => {
  const pkgRoot = resolve(TEST_DIR, "..");

  // 1. Canonical CLI drift check exits 0
  const okRes = spawnSync("gleam", ["run", "-m", "lusx_gen", "--", "--check"], {
    cwd: pkgRoot,
    encoding: "utf8",
  });
  assert.equal(okRes.status, 0, `expected lusx_gen --check exit 0, stderr: ${okRes.stderr}`);
  assert.match(okRes.stdout, /\[lusx_gen\] catalog is up to date/);

  // 2. Pure generator rejects malformed JSON & invalid slot references without touching files
  const genMod = await import(resolve(BUILD_DIR, "lusx_gen.mjs"));
  const tokensSrc = await readFile(resolve(pkgRoot, "spec/tailwind-tokens.json"), "utf8");
  const catalogSrc = await readFile(resolve(pkgRoot, "spec/lusx-catalog.json"), "utf8");

  const badJsonRes = genMod.generate_all("{not valid json", catalogSrc);
  assert.equal(badJsonRes.isOk(), false, "malformed tokens JSON must return Error");

  const badCatalogObj = JSON.parse(catalogSrc);
  badCatalogObj.static_consts.push({
    name: "bad_const",
    atoms: [{ slot: "nonexistent_slot_id", prop: "x", value: "1" }],
  });
  const badSlotRes = genMod.generate_all(tokensSrc, JSON.stringify(badCatalogObj));
  assert.equal(badSlotRes.isOk(), false, "unknown slot reference must be rejected by spec validator");

  // 3. Isolated temp dir with drifted generated file exits 1 on --check
  const dir = await mkdtemp(join(tmpdir(), "lusx-drift-"));
  t.after(() => rm(dir, { recursive: true, force: true }));
  await cp(resolve(pkgRoot, "spec"), join(dir, "spec"), { recursive: true });
  await cp(resolve(pkgRoot, "src"), join(dir, "src"), { recursive: true });
  await writeFile(join(dir, "src/lusx/s.gleam"), "// drifted synthetic file\n");

  const genEntryUrl = JSON.stringify(resolve(BUILD_DIR, "lusx_gen.mjs"));
  const runnerPath = join(dir, "run_gen.mjs");
  await writeFile(runnerPath, `import { main } from ${genEntryUrl};\nmain();\n`);
  const driftRes = spawnSync(
    process.execPath,
    [runnerPath, "--check"],
    { cwd: dir, encoding: "utf8" },
  );
  assert.equal(driftRes.status, 1, "drifted generated file must fail --check with exit 1");
  assert.match(driftRes.stderr, /Catalog drift detected/);
});

test("emits deterministic Tailwind v4 CSS SHA-256 and pinned v4 invariants (oklch, rem breakpoints, calc line-height, rounded_sm)", async () => {
  // V1 UTF-16 hash/spec unit tests remain pinned in `lusx_core_test.gleam`;
  // raw fixture outputs (`lightningcss: false`) remain pinned to exact Tailwind v4 bytes.
  const sha256 = (text) => createHash("sha256").update(text).digest("hex");

  const cardMedia = await bundleEntry(CARD_FIXTURE, { darkMode: "media", lightningcss: false });
  assert.equal(Buffer.byteLength(cardMedia.css), 3033);
  assert.equal(
    sha256(cardMedia.css),
    "32b0722f6693deb1ebf43278cc9d5d53d194aa0e9b4f2575dee57542c2fd9547",
  );
  assert.ok(cardMedia.css.includes(".xyqma3hy{display:flex}"));
  assert.ok(cardMedia.css.includes("@media (min-width: 40rem){.xa4uvp3n{padding-top:1rem}}"));
  assert.ok(cardMedia.css.includes("@media (min-width: 48rem){.xxgzrjyr:hover{background-color:oklch(37% 0.013 285.805)}}"));
  assert.ok(cardMedia.css.includes(".xgxay4ym{width:var(--x-gexw0q)}"));
  assert.ok(cardMedia.css.includes(".xyzaqhzy{background-color:var(--x-6u5wxe)}"));
  assert.ok(cardMedia.css.includes(".xzshnten:hover{background-color:var(--x-opx81e)}"));

  const cardClass = await bundleEntry(CARD_FIXTURE, { darkMode: "class", lightningcss: false });
  assert.equal(Buffer.byteLength(cardClass.css), 3002);
  assert.equal(
    sha256(cardClass.css),
    "fd83b761ef6dd2c762ff335a57f3188507bcccdeddd50f8cd2ab7b62fe082dac",
  );

  const namedMedia = await bundleEntry(NAMED_FIXTURE, { darkMode: "media", lightningcss: false });
  assert.equal(Buffer.byteLength(namedMedia.css), 371);
  assert.equal(
    sha256(namedMedia.css),
    "711eb9023daf6f6c6ce206d0b3a54bab18a0e90258de581a61726ab0dfff843a",
  );
  assert.ok(namedMedia.css.includes(".xnmsk7yg{--ui-surface:var(--x-xldknm)}"));

  // Pinned Tailwind v4 token checks for text_sm (unitless calc line-height) and rounded_sm (0.25rem)
  const v4TokensSrc = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { text_sm, rounded_sm } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export const st = style(toList([text_sm, rounded_sm]));
  `;
  const v4TokensRaw = await bundleEntry(null, { lightningcss: false }, v4TokensSrc);
  assert.equal(v4TokensRaw.warnings.length, 0);
  assert.ok(v4TokensRaw.css.includes(".xiv4sf0o{line-height:calc(1.25 / 0.875)}"));
  assert.ok(v4TokensRaw.css.includes("{border-top-left-radius:0.25rem}"));

  // Under default Lightning CSS, calc(1.25 / 0.875) folds cleanly to 1.42857 and 0.25rem trims to .25rem.
  const v4TokensProcessed = await bundleEntry(null, {}, v4TokensSrc, { output: { minify: true } });
  assert.equal(v4TokensProcessed.warnings.length, 0);
  assert.ok(v4TokensProcessed.css.includes(".xiv4sf0o{line-height:1.42857}"));
  assert.ok(v4TokensProcessed.css.includes("{border-top-left-radius:.25rem}"));
});

test("legacy JS engine and duplicate Gleam internal compiler files are deleted", () => {
  const pkgRoot = resolve(TEST_DIR, "..");
  for (const rel of [
    "src/lusx_engine.mjs",
    "src/lusx_uncompiled_ffi.mjs",
    "src/lusx_catalog_meta.mjs",
    "src/lusx/internal/catalog.gleam",
    "src/lusx/internal/planner.gleam",
    "src/lusx/internal/uncompiled.gleam",
    "src/lusx/internal/fold.gleam",
    "src/lusx/internal/hash.gleam",
    "src/lusx/internal/fmt.gleam",
    "src/lusx/internal/ir.gleam",
    "src/lusx/internal/meta.gleam",
    "plugin/engine.mjs",
    "plugin/gleam.mjs",
    "plugin/lightningcss.mjs",
  ]) {
    assert.equal(
      existsSync(resolve(pkgRoot, rel)),
      false,
      `Obsolete file ${rel} must stay deleted after TS compiler migration`,
    );
  }
});

test("Step 3 split-bundle E2E compiles c.alpha and w_frac via __fmt_color_alpha / __fmt_frac with 0-byte tree-shaking across all chunks", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-step3-split-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const lusxPath = JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"));
  const sPath = JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"));
  const cPath = JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"));
  const gleamPath = JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"));

  const chunkA = join(dir, "chunk_a.mjs");
  const chunkB = join(dir, "chunk_b.mjs");
  const entry = join(dir, "entry.mjs");

  await writeFile(chunkA, `
    import { style } from ${lusxPath};
    import { bg, border_color } from ${sPath};
    import { alpha, blue_600 } from ${cPath};
    import { toList } from ${gleamPath};

    export function renderAlpha(accent, pct) {
      return style(toList([bg(alpha(accent, 85)), border_color(alpha(blue_600, pct))]));
    }
  `);
  await writeFile(chunkB, `
    import { style } from ${lusxPath};
    import { w_frac } from ${sPath};
    import { toList } from ${gleamPath};

    export function renderFrac(num) {
      return style(toList([w_frac(num, 2)]));
    }
  `);
  await writeFile(entry, `
    export async function runSplit(accent, pct, num) {
      const [a, b] = await Promise.all([
        import("./chunk_a.mjs"),
        import("./chunk_b.mjs"),
      ]);
      return {
        alphaStyle: a.renderAlpha(accent, pct),
        fracStyle: b.renderFrac(num),
      };
    }
  `);

  const { css, warnings, output } = await bundleEntry(entry);
  assert.equal(warnings.length, 0);
  const chunks = output.filter((o) => o.type === "chunk");
  assert.ok(chunks.length >= 3, `expected >= 3 split chunks (entry + 2 dynamic chunks), got ${chunks.length}`);

  const combinedCode = chunks.map((c) => c.code).join("\n");
  assert.match(combinedCode, /__fmt_color_alpha/, "dynamic c.alpha lowers to __fmt_color_alpha");
  assert.match(combinedCode, /__fmt_frac/, "partial-static w_frac lowers to __fmt_frac");
  assert.match(css, /background-color:\s*var\(--x-/);
  assert.match(css, /border-color:\s*var\(--x-/);
  assert.match(css, /width:\s*var\(--x-/);

  // Positive control: live chunk modules have renderedLength > 0
  for (const liveFile of [entry, chunkA, chunkB]) {
    const norm = liveFile.replace(/\\/g, "/");
    const isLive = chunks.some((c) => {
      const m = Object.entries(c.modules ?? {}).find(([id]) => id.replace(/\\/g, "/") === norm);
      return m && m[1].renderedLength > 0;
    });
    assert.ok(isLive, `positive control: ${liveFile} must have renderedLength > 0`);
  }

  // Negative assertion across EVERY chunk: lusx/c, lusx/s, and all lusx/internal/* at 0 rendered bytes
  assertZeroRenderedModules(output, [...STEP3_FORBIDDEN_CORE, "lusx/c.mjs"]);

  // Execute the split entry module from disk
  const cMod = await import(resolve(BUILD_DIR, "lusx/c.mjs"));
  const modDir = join(dir, "dist");
  const { mkdir } = await import("node:fs/promises");
  await mkdir(modDir, { recursive: true });
  for (const item of output) {
    if (item.type === "chunk") {
      await writeFile(join(modDir, item.fileName), item.code);
    }
  }
  const entryChunk = chunks.find((c) => c.isEntry);
  const loaded = await import(join(modDir, entryChunk.fileName));
  const res = await loaded.runSplit(cMod.emerald_500, 60, 1);
  assert.equal(res.alphaStyle.s.bg[2], "color-mix(in oklab, oklch(69.6% 0.17 162.48) 85%, transparent)");
  assert.equal(res.alphaStyle.s.border_color[2], "color-mix(in oklab, oklch(54.6% 0.245 262.881) 60%, transparent)");
  assert.equal(res.fracStyle.s.w[2], "50%");
});

test("examples/lusx builds with 0 warnings, emits Tailwind v4 CSS, and keeps lusx/s and all lusx/internal/* at 0 rendered bytes", async () => {
  const exampleRoot = resolve(TEST_DIR, "../../../examples/lusx");
  const exampleBuildRes = spawnSync("gleam", ["build", "--warnings-as-errors"], {
    cwd: exampleRoot,
    encoding: "utf8",
  });
  assert.equal(exampleBuildRes.status, 0, `examples/lusx gleam build failed: ${exampleBuildRes.stderr}`);

  const exampleEntry = resolve(exampleRoot, "entry.mjs");
  const exampleLusxBuild = resolve(exampleRoot, "build/dev/javascript/lusx");
  const { js, css, warnings, output } = await bundleEntry(
    exampleEntry,
    {
      fileName: "lusx.css",
      darkMode: { selector: '[data-theme="dark"]' },
    },
    null,
    { output: { minify: true } },
  );

  assert.equal(warnings.length, 0, `unexpected warnings in examples/lusx: ${warnings.map((w) => w.message).join("; ")}`);
  assert.ok(css.length > 0, "examples/lusx must emit non-empty lusx.css");
  assert.equal(css.includes("\n"), false, "examples/lusx minified build emits single-line Lightning CSS");
  assert.match(css, /oklch\(/, "examples/lusx CSS contains Tailwind v4 oklch(...) colors");
  assert.ok(css.includes("@media (width>=48rem)"), "examples/lusx CSS contains merged Tailwind v4 rem breakpoint");
  assert.ok(css.includes("line-height:1.42857"), "examples/lusx CSS contains folded Tailwind v4 line-height");

  // Note: `lusx_example.gleam:accent_to_color` dynamically selects between 4 `c.*` Color
  // constants at runtime, so `lusx/c.mjs` retains only those 4 Color constants while
  // `c.alpha` and all `lusx/s` + `lusx/internal/*` modules tree-shake to 0 rendered bytes.
  assertZeroRenderedModules(output, STEP3_FORBIDDEN_CORE, exampleLusxBuild);
  assert.doesNotMatch(js, /function alpha\b|function oklch\b/, "unused c.alpha/c.oklch helpers tree-shaken from example");
});

test("regression: dynamic c.hex and c.oklch lower via __fmt_color / __fmt_oklch with 0 rendered bytes across all chunks", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-dyn-color-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const lusxPath = JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"));
  const sPath = JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"));
  const cPath = JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"));
  const gleamPath = JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"));

  const chunkDyn = join(dir, "chunk_dyn.mjs");
  const entry = join(dir, "entry.mjs");

  await writeFile(chunkDyn, `
    import { style } from ${lusxPath};
    import { bg, color } from ${sPath};
    import { hex, oklch } from ${cPath};
    import { toList } from ${gleamPath};

    export function renderColors(dynHex, dynL) {
      return style(toList([
        bg(hex(dynHex)),
        color(oklch(dynL, 0.2, 250.0)),
      ]));
    }
  `);
  await writeFile(entry, `
    export async function run(dynHex, dynL) {
      const m = await import("./chunk_dyn.mjs");
      return m.renderColors(dynHex, dynL);
    }
  `);

  const { css, warnings, output } = await bundleEntry(entry);
  assert.equal(warnings.length, 0);
  const chunks = output.filter((o) => o.type === "chunk");
  assert.ok(chunks.length >= 2, "expected split chunks");

  const combinedCode = chunks.map((c) => c.code).join("\n");
  assert.match(combinedCode, /__fmt_color/, "dynamic c.hex lowers via __fmt_color");
  assert.match(combinedCode, /__fmt_oklch/, "dynamic c.oklch lowers via __fmt_oklch");
  assert.match(css, /background-color:\s*var\(--x-/);
  assert.match(css, /color:\s*var\(--x-/);

  // Positive control: chunkDyn is live
  assert.ok(
    chunks.some((c) => c.modules?.[chunkDyn]?.renderedLength > 0 ||
      Object.entries(c.modules ?? {}).some(([id, m]) => id.replace(/\\/g, "/") === chunkDyn.replace(/\\/g, "/") && m.renderedLength > 0)),
    "positive control: chunkDyn has renderedLength > 0",
  );
  // Negative check: lusx/c, lusx/s, and all lusx/internal/* at 0 rendered bytes across all chunks
  assertZeroRenderedModules(output, [...STEP3_FORBIDDEN_CORE, "lusx/c.mjs"]);

  const modDir = join(dir, "dist");
  const { mkdir } = await import("node:fs/promises");
  await mkdir(modDir, { recursive: true });
  for (const item of output) {
    if (item.type === "chunk") await writeFile(join(modDir, item.fileName), item.code);
  }
  const loaded = await import(join(modDir, chunks.find((c) => c.isEntry).fileName));
  const res = await loaded.run("#123456", 0.7);
  assert.equal(res.s.bg[2], "#123456");
  assert.equal(res.s.color[2], "oklch(0.7 0.2 250)");
});

test("regression: reassigned top-level function getter is NOT folded statically and evaluates reassigned value at runtime", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-reassigned-fn-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const lusxPath = JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"));
  const sPath = JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"));
  const gleamPath = JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"));

  const gettersMod = join(dir, "getters.mjs");
  const entry = join(dir, "entry.mjs");

  await writeFile(gettersMod, `
    export function pad() { return 1; }
    pad = () => 99;
  `);
  await writeFile(entry, `
    import { style } from ${lusxPath};
    import { p, border_w } from ${sPath};
    import { toList } from ${gleamPath};
    import { pad } from "./getters.mjs";

    function localPad() { return 1; }
    localPad = () => 99;

    export function runDynamic() {
      return {
        remote: style(toList([p(pad())])),
        local: style(toList([p(localPad())])),
      };
    }
    export function runBorderDynamic() {
      return [
        style(toList([border_w(pad())])),
        style(toList([border_w(localPad())])),
      ];
    }
  `);

  const { js, css, warnings } = await bundleEntry(entry);
  // Both border_w(pad()) and border_w(localPad()) MUST warn (not statically folded as 1!)
  const lusxWarnings = warnings.filter((w) => w.plugin === "lusx");
  assert.equal(lusxWarnings.length, 2, "reassigned pad() / localPad() must not statically fold border_w");
  assert.doesNotMatch(css, /padding-top:\s*0?\.25rem/, "p(1) from initial function body must NOT be folded");
  assert.match(css, /padding-top:\s*var\(--x-[a-z0-9]+\)/, "p(pad()) compiles as dynamic var");

  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const res = mod.runDynamic();
  assert.equal(res.remote.s.pt[2], "24.75rem", "99 * 0.25rem = 24.75rem from reassigned remote getter");
  assert.equal(res.local.s.pt[2], "24.75rem", "99 * 0.25rem = 24.75rem from reassigned local getter");
});

test("regression: top-level TDZ getter call before const init is NOT folded and preserves ReferenceError, while post-init call folds cleanly", async () => {
  const lusxPath = JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"));
  const sPath = JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"));
  const gleamPath = JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"));

  // 1. Before `const n = 4`: top-level call `style(toList([p(pad())]))` must NOT fold and must throw ReferenceError on import
  const tdzCode = `
    import { style } from ${lusxPath};
    import { p } from ${sPath};
    import { toList } from ${gleamPath};

    export const before = style(toList([p(pad())]));
    const n = 4;
    function pad() { return n; }
  `;
  const tdzRes = await bundleEntry(null, {}, tdzCode);
  assert.equal(tdzRes.warnings.length, 0);
  assert.doesNotMatch(tdzRes.css, /padding-top:\s*1rem/, "TDZ getter before const n must NOT statically fold p(4)");
  assert.match(tdzRes.css, /padding-top:\s*var\(--x-[a-z0-9]+\)/, "TDZ getter lowers as dynamic var preserving runtime eval");
  await assert.rejects(
    import(`data:text/javascript;base64,${Buffer.from(tdzRes.js).toString("base64")}`),
    /ReferenceError|Cannot access 'n' before initialization/,
  );

  // 2. After `const n = 4`: top-level call `style(toList([p(pad())]))` folds statically
  const initCode = `
    import { style } from ${lusxPath};
    import { p } from ${sPath};
    import { toList } from ${gleamPath};

    const n = 4;
    function pad() { return n; }
    export const after = style(toList([p(pad())]));
  `;
  const initRes = await bundleEntry(null, {}, initCode);
  assert.equal(initRes.warnings.length, 0);
  assert.match(initRes.css, /padding-top:\s*1rem/, "post-init getter folds statically to p(4)");
  assert.ok(!initRes.css.includes("var(--x-"), "post-init getter emits zero dynamic vars");
  const mod = await import(`data:text/javascript;base64,${Buffer.from(initRes.js).toString("base64")}`);
  assert.equal(mod.after.s.pt, "xpn4vrmr");
});

test("regression: watch-mode token module reload invalidates scan caches and emits updated CSS across rebuilds", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-watch-token-"));
  t.after(() => rm(dir, { recursive: true, force: true }));

  const tokensPath = join(dir, "tokens.mjs");
  const consumerPath = join(dir, "consumer.mjs");
  await writeFile(tokensPath, `
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    export const brand = blue_600;
  `);
  await writeFile(consumerPath, `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { bg } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { brand } from "./tokens.mjs";
    export const st = style(toList([bg(brand)]));
  `);

  const watched = new Set();
  const rawPlugin = lusxPlugin();
  const spyPlugin = {
    ...rawPlugin,
    async transform(code, id) {
      const origAddWatch = this.addWatchFile.bind(this);
      const ctx = Object.create(this, {
        addWatchFile: {
          value(dep) {
            watched.add(dep);
            return origAddWatch(dep);
          },
        },
      });
      return rawPlugin.transform.call(ctx, code, id);
    },
  };

  // Build 1: original blue_600 from tokens.mjs
  const b1 = await bundleEntry(consumerPath, {}, null, { plugin: spyPlugin });
  assert.match(b1.css, /background-color:\s*oklch\(54\.6% 0?\.245 262\.881\)/);
  assert.ok(watched.has(tokensPath), "consumer must watch imported tokens.mjs");

  // Mutate tokens.mjs and trigger watchChange -> must invalidate scan cache and emit updated CSS
  await writeFile(tokensPath, `
    import { hex } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    export const brand = hex("#123456");
  `);
  rawPlugin.watchChange(tokensPath);

  const b2 = await bundleEntry(consumerPath, {}, null, { plugin: spyPlugin });
  assert.match(b2.css, /background-color:\s*#123456/, "reloaded tokens.mjs emits updated CSS rule");
  assert.doesNotMatch(b2.css, /54\.6% 0?\.245 262\.881/, "stale scan cache CSS rule must not remain");
});

test("regression: recognizes Gleam list helpers under physical node_modules", async (t) => {
  const dir = await mkdtemp(join(tmpdir(), "lusx-phys-nm-"));
  t.after(() => rm(dir, { recursive: true, force: true }));
  await writeFile(join(dir, "package.json"), '{"type":"module"}');

  // Physically copy compiled Gleam output under node_modules/gleam-pkg (NO symlinks).
  const gleamJsRoot = resolve(TEST_DIR, "../build/dev/javascript");
  const pkgBase = join(dir, "node_modules/gleam-pkg");
  await cp(gleamJsRoot, pkgBase, { recursive: true });

  const consumerPath = join(pkgBase, "app/consumer.mjs");
  const { mkdir } = await import("node:fs/promises");
  await mkdir(dirname(consumerPath), { recursive: true });
  await writeFile(consumerPath, `
    import * as lx from "../lusx/lusx.mjs";
    import * as s from "../lusx/lusx/s.mjs";
    import { toList } from "../lusx/gleam.mjs";
    export const card = lx.style(toList([s.flex, s.p(4)]));
  `);

  const res = await bundleEntry(consumerPath);
  assert.deepEqual(res.warnings, []);
  assert.match(res.css, /display:\s*flex/);
  assert.match(res.css, /padding-top:\s*1rem/);
});

test("Lightning CSS processes emitted CSS by default, follows output.minify, and supports targets/lowering/prefixing/errorRecovery", async () => {
  const sampleCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { flex, select_none, text_sm, bg, md, p } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export const st = style(toList([flex, select_none, text_sm, bg(blue_600), md(toList([p(4)]))]));
  `;

  // 1. Default (output.minify omitted -> formatted Lightning CSS, no default targets)
  const formatted = await bundleEntry(null, {}, sampleCode);
  assert.equal(formatted.warnings.length, 0);
  assert.ok(formatted.css.includes("\n"), "formatted CSS expected when output.minify is omitted");
  assert.ok(formatted.css.includes("line-height: 1.42857;"), formatted.css);
  assert.ok(!formatted.css.includes("-webkit-user-select"), formatted.css);
  assert.equal(formatted.css.match(/@media\s*\(width\s*>=\s*48rem\)/g)?.length, 1, formatted.css);

  // 2. output.minify: true -> minified automatically, smaller than raw fold output
  const raw = await bundleEntry(null, { lightningcss: false }, sampleCode);
  const minified = await bundleEntry(null, {}, sampleCode, { output: { minify: true } });
  assert.equal(minified.css.includes("\n"), false, minified.css);
  assert.ok(Buffer.byteLength(minified.css) < Buffer.byteLength(raw.css), "minified Lightning CSS should shrink output");
  assert.equal(minified.capturedCss, minified.css);

  // 3. Explicit lightningcss.minify overrides output.minify
  const forcedMin = await bundleEntry(null, { lightningcss: { minify: true } }, sampleCode, { output: { minify: false } });
  assert.equal(forcedMin.css, minified.css);
  const forcedPretty = await bundleEntry(null, { lightningcss: { minify: false } }, sampleCode, { output: { minify: true } });
  assert.equal(forcedPretty.css, formatted.css);

  // 4. Targets: browser strings, named presets, and native Lightning CSS Targets objects
  const safariStr = await bundleEntry(null, { lightningcss: { minify: true, targets: ["chrome111", "safari16.4", "node22"] } }, sampleCode);
  const safariObj = await bundleEntry(null, {
    lightningcss: { minify: true, targets: { chrome: 111 << 16, safari: (16 << 16) | (4 << 8) } },
  }, sampleCode);
  assert.equal(safariStr.css, safariObj.css);
  assert.ok(safariStr.css.includes("-webkit-user-select:none;user-select:none"), safariStr.css);
  assert.ok(safariStr.css.includes("oklch(54.6% .245 262.881)"), safariStr.css);

  const legacy = await bundleEntry(null, { lightningcss: { minify: true, targets: "es2020" } }, sampleCode);
  assert.ok(!legacy.css.includes("oklch("), legacy.css);
  assert.ok(legacy.css.includes("@media (min-width:48rem)"), legacy.css);
  assert.ok(legacy.css.includes("-webkit-user-select:none;user-select:none"), legacy.css);

  // 5. Invalid CSS surfaces Lightning CSS error by default, or warns + recovers under errorRecovery: true
  const invalidMediaCode = `
    import { style } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { flex, media } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/s.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    export const st = style(toList([flex, media("(broken {", toList([flex]))]));
  `;
  await assert.rejects(
    bundleEntry(null, {}, invalidMediaCode),
    /\[lusx\] Lightning CSS failed to transform lusx\.css/,
  );
  const recovered = await bundleEntry(null, { lightningcss: { errorRecovery: true } }, invalidMediaCode);
  assert.ok(recovered.warnings.some((w) => /Lightning CSS:/.test(w.message)), "expected Lightning CSS warning under errorRecovery");
  assert.match(recovered.css, /display:\s*flex/);

  // 6. Eager validation of bad options / targets
  assert.throws(() => lusxPlugin({ lightningcss: { targets: "invalidbrowser1" } }), /Unsupported Lightning CSS target/);
  assert.throws(() => lusxPlugin({ lightningcss: "nope" }), /must be a boolean or an options object/);
});
