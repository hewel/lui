import assert from "node:assert/strict";
import { dirname, resolve } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import { rolldown } from "rolldown";
import { lusxPlugin } from "../plugin/rolldown.mjs";

const TEST_DIR = dirname(fileURLToPath(import.meta.url));
const BUILD_DIR = resolve(TEST_DIR, "../build/dev/javascript/lusx");
const CARD_FIXTURE = resolve(BUILD_DIR, "fixtures/card_fixture.mjs");
const NAMED_FIXTURE = resolve(BUILD_DIR, "fixtures/named_fixture.mjs");

async function bundleEntry(input, pluginOptions = {}, extraInputCode = null) {
  let capturedCss = "";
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

  const bundle = await rolldown({
    input: extraInputCode ? "\0virtual-entry.mjs" : input,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    plugins: [
      ...virtualPlugins,
      lusxPlugin({
        ...pluginOptions,
        onCss(css) {
          capturedCss = css;
        },
      }),
    ],
  });

  const { output } = await bundle.generate({ format: "esm" });
  await bundle.close();

  const jsChunk = output.find((o) => o.type === "chunk");
  const cssAsset = output.find((o) => o.type === "asset" && o.fileName === (pluginOptions.fileName ?? "lusx.css"));
  return {
    js: jsChunk ? jsChunk.code : "",
    css: cssAsset ? String(cssAsset.source) : "",
    capturedCss,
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

  const { js, css } = await bundleEntry(null, {}, entryCode);

  assert.ok(css.length > 0, "should emit non-empty lusx.css");
  // Cross-module tokens folded statically
  assert.match(css, /--ui-surface:#18181b/, "set_color(tokens.surface, zinc_900) emitted statically");
  assert.match(css, /background-color:var\(--ui-surface\)/, "c.var(tokens.surface) emitted statically");
  assert.match(css, /border-top-left-radius:var\(--ui-radius-card\)/, "rounded_var(tokens.radius_card) emitted statically");
  assert.match(css, /color:#2563eb/, "tokens.brand (c.blue_600) emitted statically");

  // Tree-shaking verification: compiler engine and declaration library stripped completely
  assert.doesNotMatch(js, /compileDeclList/, "lusx_engine.mjs must be tree-shaken out");
  assert.doesNotMatch(js, /compile_decls/, "lusx_uncompiled_ffi.mjs must be tree-shaken out");
  assert.doesNotMatch(js, /padding-top/, "lusx/s.mjs static declarations must be tree-shaken out");
  assert.doesNotMatch(js, /#2563eb/, "lusx/c.mjs static palette must be tree-shaken out");
  assert.match(js, /__c\(/, "static lusx.style folded to hoisted __c(...)");

  // Execute the compiled bundle and verify runtime override semantics!
  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const html = mod.run();
  assert.match(html, /class="[^"]+"/, "rendered HTML carries resolved atomic classes");
  // Verify `pt(0)` replaced `pt(6)` and `unset_pb` removed `pb(6)`
  const pt0Cls = css.match(/\.([a-z0-9]+)\{padding-top:0\}/)?.[1];
  const pt6Cls = css.match(/\.([a-z0-9]+)\{padding-top:1\.5rem\}/)?.[1];
  const pb6Cls = css.match(/\.([a-z0-9]+)\{padding-bottom:1\.5rem\}/)?.[1];
  const pr6Cls = css.match(/\.([a-z0-9]+)\{padding-right:1\.5rem\}/)?.[1];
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

  const { js, css } = await bundleEntry(null, {}, entryCode);

  assert.ok(css.includes("display:flex"), "inline flex rule emitted");
  assert.ok(css.includes("padding-left:1rem"), "inline px(4) rule emitted");
  assert.ok(css.includes("align-items:center"), "part_inline items_center rule emitted");

  // Zero lusx runtime (no __c, no merge_styles, no apply_styles) in bundle!
  assert.doesNotMatch(js, /merge_styles|apply_styles|__c\(|__d\(|compileDeclList/, "zero lusx runtime when only static inline/part_inline used");
  // Direct static class string passed to html.class / part.class
  assert.match(js, /"x[a-z0-9]{7}(?: x[a-z0-9]{7})+"/, "collapsed directly into a single static class string");
});

test("emits CSS rules in strictly deterministic cascade priority order (vars < longhands < LVFHA < attr < pseudo-elem < ascending @media)", async () => {
  const { css } = await bundleEntry(CARD_FIXTURE);

  const idxVar = css.indexOf("--ui-surface:#18181b");
  const idxLonghand = css.indexOf("{padding-top:1.5rem}");
  const idxHover = css.indexOf(":hover{background-color:#27272a}");
  const idxFocus = css.indexOf(":focus{border-color:#60a5fa}");
  const idxFocusVis = css.indexOf(":focus-visible{border-color:#3b82f6}");
  const idxActive = css.indexOf(":active{background-color:#52525b}");
  const idxDisabled = css.indexOf(":disabled{opacity:0.4}");
  const idxData = css.indexOf('[data-state="open"]');
  const idxAria = css.indexOf('[aria-expanded="true"]');
  const idxBefore = css.indexOf('::before{content:"*"}');
  const idxDark = css.indexOf("@media (prefers-color-scheme: dark)");
  const idxSm = css.indexOf("@media (min-width: 640px)");
  const idxMdBase = css.indexOf("@media (min-width: 768px){.x");
  const idxMdHover = css.indexOf(":hover{background-color:#3f3f46}}");
  const idxLg = css.indexOf("@media (min-width: 1024px)");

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

  const { js, css } = await bundleEntry(null, {}, entryCode);

  // Dynamic var CSS rules emitted
  const widthVarMatch = css.match(/\.([a-z0-9]+)\{width:var\((--x-[a-z0-9]+)\)\}/);
  const plVarMatch = css.match(/\.([a-z0-9]+)\{padding-left:var\((--x-[a-z0-9]+)\)\}/);
  const prVarMatch = css.match(/\.([a-z0-9]+)\{padding-right:var\((--x-[a-z0-9]+)\)\}/);
  const bgVarMatch = css.match(/\.([a-z0-9]+)\{background-color:var\((--x-[a-z0-9]+)\)\}/);
  const hoverBgVarMatch = css.match(/\.([a-z0-9]+):hover\{background-color:var\((--x-[a-z0-9]+)\)\}/);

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
  assert.ok(baseHtml.includes(`${bgVar}:#2563eb`), "dynamic bg CSS var emitted inline");
  assert.ok(baseHtml.includes(`${hoverBgVar}:color-mix(in oklab, #2563eb 85%, transparent)`), "dynamic :hover bg var emitted inline");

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
  assert.match(mediaCss, /@media \(prefers-color-scheme: dark\)\{\.x[a-z0-9]+\{background-color:#09090b\}\}/);

  const { css: classCss } = await bundleEntry(CARD_FIXTURE, { darkMode: "class" });
  assert.match(classCss, /\.dark \.x[a-z0-9]+\{background-color:#09090b\}/);
  assert.doesNotMatch(classCss, /prefers-color-scheme/);

  const { css: selCss } = await bundleEntry(CARD_FIXTURE, {
    darkMode: { selector: '[data-theme="dark"]' },
  });
  assert.match(selCss, /\[data-theme="dark"\] \.x[a-z0-9]+\{background-color:#09090b\}/);
});

test("supports named imports, nested direct lusx.inline, and dynamic theme var setters", async () => {
  const entryCode = `
    import { named_import_style, nested_direct_inline } from ${JSON.stringify(NAMED_FIXTURE)};
    import { blue_600 } from ${JSON.stringify(resolve(BUILD_DIR, "lusx/c.mjs"))};
    import { apply } from ${JSON.stringify(resolve(BUILD_DIR, "lusx.mjs"))};
    import { toList } from ${JSON.stringify(resolve(BUILD_DIR, "gleam.mjs"))};
    import { simple, stay } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui.mjs"))};
    import { render_to_html } from ${JSON.stringify(resolve(BUILD_DIR, "../lui/lui/html/server.mjs"))};
    export function run() {
      const comp = simple(
        "NamedFixture",
        () => stay(undefined),
        (m) => stay(m),
        () => apply(nested_direct_inline(), toList([named_import_style(blue_600)])),
      );
      return render_to_html(comp, undefined).html;
    }
  `;

  const { js, css } = await bundleEntry(null, {}, entryCode);

  assert.ok(css.includes("display:flex"), "named-import flex emitted");
  assert.ok(css.includes("padding-left:0.5rem"), "nested inline px(2) emitted");
  assert.match(css, /:hover\{background-color:var\(--x-[a-z0-9]+\)\}/, "named-import dynamic hover bg emitted");
  assert.doesNotMatch(js, /compileDeclList/, "lusx_engine tree-shaken even with named imports");

  const mod = await import(`data:text/javascript;base64,${Buffer.from(js).toString("base64")}`);
  const html = mod.run();
  assert.ok(html.includes("--ui-surface:#2563eb"), "dynamic set_color(tokens.surface, accent) sets --ui-surface inline");
  assert.match(html, /<span class="x[a-z0-9]+/, "nested direct lusx.inline collapsed cleanly on child span");
});
