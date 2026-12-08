import assert from "node:assert/strict";
import fs from "node:fs/promises";
import { SourceMap, syncBuiltinESMExports } from "node:module";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import test from "node:test";
import { pathToFileURL } from "node:url";
import { rolldown } from "rolldown";
import { parseSync } from "rolldown/utils";
import { props, style } from "../dist/index.js";
import { block } from "../dist/s.js";
import { lusxPlugin } from "../dist/rolldown.js";
import { lusxPlugin as gleamLusxPlugin } from "../../lusx/plugin/rolldown.mjs";

const PACKAGE_ROOT = resolve(import.meta.dirname, "..");
const GLEAM_ROOT = resolve(PACKAGE_ROOT, "../lusx/build/dev/javascript/lusx");
const BLUE = "oklch(62.3% 0.214 259.815)";
const RED = "oklch(63.7% 0.237 25.331)";
const normalizeCssValue = (value) => value.replace(/\b0(\.\d+)/g, "$1").trim();
const normalizeDecl = (decl) => {
  const idx = decl.indexOf(":");
  if (idx === -1) return decl.trim();
  return `${decl.slice(0, idx).trim()}:${normalizeCssValue(decl.slice(idx + 1).replace(/;\s*$/, ""))}`;
};
const DSL = `import { style, props, attrs, inlineProps, inlineAttrs } from "lusx-ts";
import * as s from "lusx-ts/s";`;

async function fixture(t, files) {
  const root = await fs.mkdtemp(join(tmpdir(), "lusx-rolldown-"));
  t.after(() => fs.rm(root, { recursive: true, force: true }));
  await fs.mkdir(join(root, "node_modules"));
  await fs.symlink(PACKAGE_ROOT, join(root, "node_modules/lusx-ts"), "junction");
  await fs.writeFile(join(root, "package.json"), '{"type":"module"}');
  await Promise.all(
    Object.entries(files).map(([name, code]) => fs.writeFile(join(root, name), code)),
  );
  return root;
}

async function bundle(
  input,
  {
    onUnsupported,
    sourcemap = false,
    plugins = [],
    external,
    pluginFactory = lusxPlugin,
    minify,
    lightningcss,
  } = {},
) {
  const warnings = [];
  const transformedById = new Map();
  const build = await rolldown({
    input,
    external,
    transform: { jsx: "react" },
    onwarn(warning) {
      warnings.push(warning);
    },
    plugins: [
      ...plugins,
      pluginFactory({ onUnsupported, ...(lightningcss !== undefined ? { lightningcss } : {}) }),
      {
        name: "observe-lusx-transform",
        transform(code, id) {
          transformedById.set(id, code);
        },
      },
    ],
  });
  try {
    const { output } = await build.generate({
      dir: dirname(input),
      format: "esm",
      sourcemap,
      ...(minify !== undefined ? { minify } : {}),
    });
    const chunks = output.filter((item) => item.type === "chunk");
    const entry = chunks.find((chunk) => chunk.isEntry);
    const css = output.find((item) => item.type === "asset" && item.fileName === "lusx.css");
    return {
      chunks,
      entry,
      css: css ? String(css.source) : "",
      warnings,
      transformed: transformedById.get(input),
      transformedById,
    };
  } finally {
    await build.close();
  }
}

function execute(entry) {
  return import(`data:text/javascript;base64,${Buffer.from(entry.code).toString("base64")}`);
}

function ruleClass(css, declaration) {
  const target = normalizeDecl(declaration);
  for (const [, selectors, body] of css.matchAll(/([^{}@]+)\{([^{}]+)\}/g)) {
    const decls = body
      .split(";")
      .map((d) => d.trim())
      .filter(Boolean)
      .map(normalizeDecl);
    if (!decls.includes(target)) continue;
    for (const sel of selectors.split(",")) {
      const m = sel.trim().match(/^\.(x[a-z0-9]+)$/);
      if (m) return m[1];
    }
  }
  assert.fail(`missing CSS rule for ${declaration}:\n${css}`);
}

test("compiles TS, TSX and MTS consumers, including value wrappers and parameter-property shadowing", async (t) => {
  const root = await fixture(t, {
    "entry.mts": `export * from "./plain.ts";
export * from "./view.tsx";
import { inlineProps } from "lusx-ts";
import * as s from "lusx-ts/s";
export const mtsCard = inlineProps([s.grid]);`,
    "plain.ts": `${DSL}
import type { Color, Decl, Style } from "lusx-ts";
import * as c from "lusx-ts/c";
import { colorVar } from "lusx-ts/var";
const color = c.blue500;
export const typed: Style = style(([s.p(4), s.bg(color as Color)] as const) satisfies Decl[]);
export const typedProps = props(typed);
export const theme = inlineProps([s.setColor(colorVar("accent"), color)]);
export const width = (size: number | undefined) => inlineProps([s.wPx(size!)]);
class Shadow {
  result: ReturnType<typeof props>;
  constructor(public s: { p(n: number): Decl }) {
    this.result = props(style([s.p(4)]));
  }
}
export const shadowed = () => new Shadow({ p: () => s.block }).result;`,
    "view.tsx": `${DSL}
const React = { createElement: (_: string, props: object) => props };
export const tsxView = (size: number) => <div {...inlineProps([s.hPx(size)])} />;`,
  });
  const { entry, css, warnings } = await bundle(join(root, "entry.mts"), { onUnsupported: "warn" });
  assert.equal(warnings.length, 1, warnings.map((warning) => warning.message).join("\n"));
  assert.equal(warnings[0].plugin, "lusx");
  assert.match(warnings[0].message, /not a recognized lusx\/s utility/);
  assert.match(warnings[0].loc.file, /plain\.ts$/);
  const mod = await execute(entry);
  assert.deepEqual(mod.mtsCard, { className: ruleClass(css, "display:grid") });
  assert.ok(mod.typedProps.className.split(" ").includes(ruleClass(css, "padding-top:1rem")));
  assert.ok(
    mod.typedProps.className.split(" ").includes(ruleClass(css, `background-color:${BLUE}`)),
  );
  assert.deepEqual(mod.theme, { className: ruleClass(css, `--accent:${BLUE}`) });
  assert.deepEqual(mod.shadowed(), props(style([block])));
  for (const [result, prop, value] of [
    [mod.width(24), "width", "24px"],
    [mod.tsxView(15), "height", "15px"],
  ]) {
    const [name] = Object.keys(result.style);
    assert.deepEqual(result, {
      className: ruleClass(css, `${prop}:var(${name})`),
      style: { [name]: value },
    });
    assert.match(name, /^--x-/);
  }
});

test("inline arrow bodies return fresh objects and preserve overwritten dynamic side effects", async (t) => {
  const root = await fixture(t, {
    "entry.mjs": `${DSL}
export const get = () => inlineProps([s.flex, s.p(4)]);
export const emptyP = () => inlineProps([]);
export const overwritten = (sideEffect) => inlineAttrs([s.wPx(sideEffect()), s.wFull]);
export const dynamicProps = (size) => inlineProps([s.hPx(size)]);
export const dynamicAttrs = (size) => inlineAttrs([s.hPx(size)]);`,
  });
  const { entry, css } = await bundle(join(root, "entry.mjs"));
  const mod = await execute(entry);
  assert.deepEqual(mod.get(), {
    className: [
      "display:flex",
      "padding-top:1rem",
      "padding-right:1rem",
      "padding-bottom:1rem",
      "padding-left:1rem",
    ]
      .map((decl) => ruleClass(css, decl))
      .join(" "),
  });
  assert.deepEqual(mod.emptyP(), {});
  assert.notStrictEqual(mod.get(), mod.get());
  let calls = 0;
  assert.deepEqual(
    mod.overwritten(() => ++calls),
    { class: ruleClass(css, "width:100%") },
  );
  assert.equal(calls, 1);
  const error = new Error("overwritten operand failed");
  assert.throws(
    () =>
      mod.overwritten(() => {
        calls++;
        throw error;
      }),
    (thrown) => thrown === error,
  );
  assert.equal(calls, 2);
  assert.doesNotMatch(css, /width:\s*var\(/);
  const variable = css.match(/height:\s*var\((--x-[a-z0-9]+)\)/)?.[1];
  assert.ok(variable);
  const cls = ruleClass(css, `height:var(${variable})`);
  assert.deepEqual(mod.dynamicProps(17), { className: cls, style: { [variable]: "17px" } });
  assert.deepEqual(mod.dynamicAttrs(17), { class: cls, style: `${variable}:17px` });
});

test("inline projections match style projections in slot order without reordering evaluation", async (t) => {
  const root = await fixture(t, {
    "entry.mjs": `${DSL}
export const viaProps = (a, b, c) => props(style([s.wPx(a()), s.hPx(b()), s.wPx(c())]));
export const viaAttrs = (a, b, c) => attrs(style([s.wPx(a()), s.hPx(b()), s.wPx(c())]));
export const directProps = (a, b, c) => inlineProps([s.wPx(a()), s.hPx(b()), s.wPx(c())]);
export const directAttrs = (a, b, c) => inlineAttrs([s.wPx(a()), s.hPx(b()), s.wPx(c())]);`,
  });
  const { entry, css } = await bundle(join(root, "entry.mjs"));
  const mod = await execute(entry);
  function run(fn) {
    const order = [];
    const result = fn(
      ...["a", "b", "c"].map((name, index) => () => {
        order.push(name);
        return index + 10;
      }),
    );
    assert.deepEqual(order, ["a", "b", "c"], fn.name);
    return result;
  }
  const width = css.match(/width:\s*var\((--x-[a-z0-9]+)\)/)?.[1];
  const height = css.match(/height:\s*var\((--x-[a-z0-9]+)\)/)?.[1];
  assert.ok(width && height);
  const classes = [
    ruleClass(css, `width:var(${width})`),
    ruleClass(css, `height:var(${height})`),
  ].join(" ");
  const props = run(mod.viaProps);
  assert.deepEqual(props, { className: classes, style: { [width]: "12px", [height]: "11px" } });
  assert.deepEqual(run(mod.directProps), props);
  const attrs = run(mod.viaAttrs);
  assert.deepEqual(attrs, { class: classes, style: `${width}:12px;${height}:11px` });
  assert.deepEqual(run(mod.directAttrs), attrs);
});

test("folds imported TS constants, hoisted getters and initialized arrow getters", async (t) => {
  const root = await fixture(t, {
    "tokens.ts": `import * as c from "lusx-ts/c";
export const BRAND = c.blue500;
export const PAD = 4 as const;`,
    "entry.ts": `${DSL}
import * as c from "lusx-ts/c";
import { BRAND, PAD } from "./tokens.ts";
export const imported = props(style([s.bg(BRAND), s.p(PAD)]));
const getPad = () => 4;
export const getters = props(style([s.bg(getBg()), s.p(getPad())]));
function getBg() { return c.blue500; }`,
  });
  const { entry, css, warnings } = await bundle(join(root, "entry.ts"));
  assert.deepEqual(warnings, []);
  const mod = await execute(entry);
  assert.deepEqual(mod.getters, mod.imported);
  assert.ok(mod.imported.className.split(" ").includes(ruleClass(css, "padding-top:1rem")));
  assert.ok(mod.imported.className.split(" ").includes(ruleClass(css, `background-color:${BLUE}`)));
  assert.doesNotMatch(css, /var\(--x-/);
});

test("rejects unsafe declaration arrays, a TDZ getter and fractional integer utilities", async (t) => {
  const cases = [
    [
      "mutable array",
      "const ds = [s.flex]; ds[0] = s.grid; export const result = style(ds);",
      /statically known list/,
    ],
    [
      "TDZ getter",
      "export const result = style([s.p(get())]); const get = () => 4;",
      /get.*(initialization|TDZ)|(?:initialization|TDZ).*get/i,
    ],
    ["array hole", "export const result = style([s.flex, , s.p(4)]);", /holes or spreads/],
    [
      "array spread",
      "const other = [s.flex]; export const result = style([...other]);",
      /holes or spreads/,
    ],
    [
      "fractional integer",
      "export const result = style([s.p(1.5)]);",
      /integer|invalid s\.p|expected.*Int/i,
    ],
  ];
  for (const [label, body, diagnostic] of cases) {
    await t.test(label, async (t) => {
      const input = join(await fixture(t, { "entry.ts": `${DSL}\n${body}` }), "entry.ts");
      await assert.rejects(bundle(input), diagnostic);
      const { css, warnings } = await bundle(input, { onUnsupported: "warn" });
      assert.equal(warnings.length, 1);
      assert.equal(warnings[0].plugin, "lusx");
      assert.match(warnings[0].message, diagnostic);
      assert.equal(css, "");
    });
  }
});

test("does not reject getters in deferred function bodies or instance initializers", async (t) => {
  const root = await fixture(t, {
    "entry.ts": `${DSL}
export const run = () => props(style([s.wPx(get())]));
export class View {
  size = props(style([s.wPx(get())]));
}
const get = () => 24;`,
  });
  const { entry, css } = await bundle(join(root, "entry.ts"));
  const { run, View } = await execute(entry);
  const variable = css.match(/width:\s*var\((--x-[a-z0-9]+)\)/)?.[1];
  assert.ok(variable);
  const expected = {
    className: ruleClass(css, `width:var(${variable})`),
    style: { [variable]: "24px" },
  };
  assert.deepEqual(run(), expected);
  assert.deepEqual(new View().size, expected);
});

test("preserves the directive prologue and maps UTF-16 source columns through extraction", async (t) => {
  const source = `"use client";
${DSL}
export const result = /* 日本語 🚀 */ props(style([s.flex])); export const marker = "mapped after extraction";`;
  const input = join(await fixture(t, { "entry.mjs": source }), "entry.mjs");
  const { entry, css, transformed } = await bundle(input, { sourcemap: true });
  assert.match(transformed, /^"use client";/);
  assert.deepEqual((await execute(entry)).result, { className: ruleClass(css, "display:flex") });

  const token = '"mapped after extraction"';
  const generatedLines = entry.code.split("\n");
  const generatedLine = generatedLines.findIndex((line) => line.includes(token));
  assert.notEqual(generatedLine, -1);
  const map = new SourceMap(JSON.parse(entry.map.toString()));
  const origin = map.findEntry(generatedLine, generatedLines[generatedLine].indexOf(token));
  assert.equal(origin.originalSource, "entry.mjs");
  assert.equal(origin.originalLine, 3);
  assert.equal(origin.originalColumn, source.split("\n")[3].indexOf(token));
});

test("prunes unused DSL specifiers, redirects root barrel imports, and ships zero Gleam or compiler bytes", async (t) => {
  const root = await fixture(t, {
    "tokens.ts": `import { colorVar } from "lusx-ts";
import * as c from "lusx-ts/c";
export const BRAND = c.blue500;
export const ACCENT = colorVar("--accent");`,
    "helpers.ts": `import { attrs, merge, type Style } from "lusx-ts";
export const toAttrs = (a: Style, b: Style) => attrs(merge(a, b));`,
    "entry.mjs": `${DSL}
import * as c from "lusx-ts/c";
import { BRAND, ACCENT } from "./tokens.ts";
import { toAttrs } from "./helpers.ts";
export const stat = props(style([s.flex, s.color(c.var(ACCENT))]));
export const choose = (cond) => inlineProps([s.bg(cond ? BRAND : c.red500)]);
export const combined = toAttrs(style([s.flex]), style([s.grid]));
export const lazy = () => import("./lazy.mjs");`,
    "lazy.mjs": `${DSL}\nexport const lazyProps = inlineProps([s.grid]);`,
  });
  const input = join(root, "entry.mjs");
  const { chunks, entry, css, transformed, transformedById } = await bundle(input);
  const { program } = parseSync(input, transformed);
  const imports = program.body.filter((stmt) => stmt.type === "ImportDeclaration");
  assert.ok(!imports.some((stmt) => stmt.source.value === "lusx-ts/s"));
  assert.ok(
    !imports.some((stmt) => stmt.source.value === "lusx-ts"),
    `Expected root "lusx-ts" barrel to be redirected:\n${transformed}`,
  );
  const runtimeImport = imports.find(
    (stmt) =>
      stmt.source.value === "lusx-ts/runtime" &&
      stmt.specifiers.some((s) => s.type === "ImportSpecifier"),
  );
  assert.deepEqual(
    runtimeImport.specifiers.map((s) => s.imported.name),
    ["props"],
  );
  assert.ok(imports.some((stmt) => stmt.source.value === "lusx-ts/c"));
  assert.match(transformed, /cond\s*\?\s*BRAND\s*:\s*c\.red500/);

  // Modules without extraction sites (tokens.ts, helpers.ts) must also redirect root "lusx-ts" imports.
  const tokensTransformed = transformedById.get(join(root, "tokens.ts"));
  assert.ok(tokensTransformed, "Expected tokens.ts to be transformed to redirect colorVar");
  assert.match(tokensTransformed, /from\s+"lusx-ts\/var"/);
  assert.doesNotMatch(tokensTransformed, /from\s+"lusx-ts"/);
  const helpersTransformed = transformedById.get(join(root, "helpers.ts"));
  assert.ok(
    helpersTransformed,
    "Expected helpers.ts to be transformed to redirect runtime imports",
  );
  assert.match(helpersTransformed, /from\s+"lusx-ts\/runtime"/);
  assert.match(helpersTransformed, /import\s+type\s+\{\s*Style\s*\}\s+from\s+"lusx-ts"/);

  const modules = chunks.flatMap((chunk) => Object.entries(chunk.modules));
  const bytes = (pattern) =>
    modules
      .filter(([id]) => pattern.test(id.replaceAll("\\", "/")))
      .reduce((sum, [, mod]) => sum + mod.renderedLength, 0);
  assert.ok(chunks.some((chunk) => chunk.isDynamicEntry));
  assert.ok(bytes(/\/dist\/runtime\.js$/) > 0);
  for (const pattern of [
    /\/dist\/index\.js$/,
    /\/dist\/s\.js$/,
    /\/dist\/_uncompiled\.js$/,
    /\/dist\/_compiler\.js$/,
    /\/dist\/chunks\/s-/,
    /(^|\/)gleam(?:[./_]|$)/,
  ]) {
    assert.equal(bytes(pattern), 0, `${pattern} contributed rendered bytes`);
  }

  await Promise.all(chunks.map((chunk) => fs.writeFile(join(root, chunk.fileName), chunk.code)));
  const { stat, choose, combined, lazy } = await import(pathToFileURL(join(root, entry.fileName)));
  assert.deepEqual(stat, {
    className: [ruleClass(css, "display:flex"), ruleClass(css, "color:var(--accent)")].join(" "),
  });
  assert.deepEqual(combined, { class: ruleClass(css, "display:grid") });
  const variable = css.match(/background-color:\s*var\((--x-[a-z0-9]+)\)/)?.[1];
  assert.ok(variable);
  assert.deepEqual(choose(true), {
    className: ruleClass(css, `background-color:var(${variable})`),
    style: { [variable]: BLUE },
  });
  assert.deepEqual(choose(false).style, { [variable]: RED });
  assert.deepEqual((await lazy()).lazyProps, { className: ruleClass(css, "display:grid") });
});

test("remote const discovery reads the referenced token but not unrelated imports", async (t) => {
  const root = await fixture(t, {
    "entry.ts": `${DSL}
import { pad } from "./tokens.ts";
import { live } from "./unrelated.ts";
export const runtime = live;
export const result = inlineProps([s.p(pad)]);`,
    "tokens.ts": "export const pad = 4 as const;",
    "unrelated.ts": "export const live: string = 'runtime value';",
  });
  const reads = new Set();
  const { readFile } = fs;
  // Trace JS filesystem reads; Rolldown still loads both real modules through its native loader.
  const mock = t.mock.method(fs, "readFile", (path, ...args) => {
    reads.add(path);
    return readFile(path, ...args);
  });
  syncBuiltinESMExports();
  try {
    const { entry, css } = await bundle(join(root, "entry.ts"));
    assert.equal((await execute(entry)).runtime, "runtime value");
    assert.match(css, /padding-top:\s*1rem/);
    assert.ok(
      reads.has(join(root, "tokens.ts")),
      "positive control: compiler read the referenced token",
    );
    assert.ok(
      !reads.has(join(root, "unrelated.ts")),
      "compiler crawled an unrelated runtime module",
    );
  } finally {
    mock.mock.restore();
    syncBuiltinESMExports();
  }
});

test("Gleam and TypeScript consumers emit identical classes and CSS for the same utilities", async (t) => {
  const gleamImport = (path) => JSON.stringify(join(GLEAM_ROOT, path));
  const root = await fixture(t, {
    "ts.ts": `${DSL}
import * as c from "lusx-ts/c";
import { colorVar } from "lusx-ts/var";
export const render = (n: number) => props(style([s.flex, s.p(4), s.hover([s.bg(c.blue500)]),
  s.setColor(colorVar("accent"), c.red500), s.wPx(n)]));`,
    "gleam.mjs": `import * as lx from ${gleamImport("lusx.mjs")};
import * as s from ${gleamImport("lusx/s.mjs")};
import * as c from ${gleamImport("lusx/c.mjs")};
import { toList } from ${gleamImport("gleam.mjs")};
export const render = (n) => lx.to_class_string(toList([lx.style(toList([s.flex, s.p(4), s.hover(toList([s.bg(c.blue_500)])),
  s.set_color(lx.color_var("accent"), c.red_500), s.w_px(n)]))]));`,
  });
  const [ts, gleam] = await Promise.all([
    bundle(join(root, "ts.ts")),
    bundle(join(root, "gleam.mjs"), { pluginFactory: gleamLusxPlugin }),
  ]);
  assert.deepEqual(ts.warnings, []);
  assert.deepEqual(gleam.warnings, []);
  assert.match(ts.css, /:hover\s*\{\s*background-color:/);
  assert.match(ts.css, /width:\s*var\(--x-/);
  assert.equal(ts.css, gleam.css);
  assert.equal(
    (await execute(ts.entry)).render(12).className,
    (await execute(gleam.entry)).render(12),
  );
});

test("validates overwritten dynamic TS utilities in source order before running later side effects", async (t) => {
  const root = await fixture(t, {
    "entry.ts": `${DSL}
import * as c from "lusx-ts/c";
export const deadOnly = (n) => inlineAttrs([s.wPx(n), s.wFull]);
export const deadBeforeLive = (first, second) => inlineAttrs([s.wPx(first()), s.hPx(second()), s.wFull]);
export const reordered = (a, b, cFn) => inlineProps([s.wPx(a()), s.hPx(b()), s.wPx(cFn())]);
export const deadAlpha = (col: () => any, pct: () => number, after: () => number) => inlineAttrs([s.bg(c.alpha(col(), pct())), s.hPx(after()), s.bg(c.blue500)]);`,
  });
  const { entry, css } = await bundle(join(root, "entry.ts"));
  const mod = await execute(entry);

  // Overwritten dynamic utility still validates integer domain.
  assert.deepEqual(mod.deadOnly(12), { class: ruleClass(css, "width:100%") });
  assert.throws(() => mod.deadOnly(1.5), RangeError);
  assert.throws(() => mod.deadOnly(Number.NaN), RangeError);

  // Invalid overwritten step throws BEFORE later operands run.
  const trace1 = [];
  assert.throws(
    () =>
      mod.deadBeforeLive(
        () => {
          trace1.push("first");
          return 1.5;
        },
        () => {
          trace1.push("second");
          return 10;
        },
      ),
    RangeError,
  );
  assert.deepEqual(trace1, ["first"]);

  // Invalid earlier surviving step throws BEFORE later operands run in reordered IIFE.
  const trace2 = [];
  assert.throws(
    () =>
      mod.reordered(
        () => {
          trace2.push("a");
          return 10;
        },
        () => {
          trace2.push("b");
          return 2.5;
        },
        () => {
          trace2.push("c");
          return 20;
        },
      ),
    RangeError,
  );
  assert.deepEqual(trace2, ["a", "b"]);

  // Overwritten c.alpha validates alpha percentage before subsequent operands run.
  const trace3 = [];
  assert.throws(
    () =>
      mod.deadAlpha(
        () => {
          trace3.push("col");
          return { css: BLUE };
        },
        () => {
          trace3.push("pct");
          return 1.5;
        },
        () => {
          trace3.push("after");
          return 20;
        },
      ),
    RangeError,
  );
  assert.deepEqual(trace3, ["col", "pct"]);
});

test("does not fold unproven getters or constants across hoisted callers or cyclic ESM importers", async (t) => {
  await t.test("hoisted caller before arrow getter preserves TDZ ReferenceError", async (t) => {
    const root = await fixture(t, {
      "entry.ts": `${DSL}
export const result = render();
const get = () => 4;
function render() {
  return inlineProps([s.p(get())]);
}`,
    });
    const { entry, css } = await bundle(join(root, "entry.ts"));
    assert.doesNotMatch(css, /padding-top:\s*1rem/);
    assert.match(css, /padding-top:\s*var\(--x-/);
    await assert.rejects(execute(entry), ReferenceError);
  });

  await t.test("hoisted caller before const binding preserves TDZ ReferenceError", async (t) => {
    const root = await fixture(t, {
      "entry.ts": `${DSL}
export const result = render();
const PAD = 4;
function render() {
  return inlineProps([s.p(PAD)]);
}`,
    });
    const { entry, css } = await bundle(join(root, "entry.ts"));
    assert.doesNotMatch(css, /padding-top:\s*1rem/);
    await assert.rejects(execute(entry), ReferenceError);
  });

  await t.test(
    "cyclic importer reading remote const and getter preserves TDZ ReferenceError",
    async (t) => {
      const root = await fixture(t, {
        "a.ts": `${DSL}
import { PAD, getPad } from "./b.ts";
export const earlyConst = inlineProps([s.p(PAD)]);
export const earlyGetter = inlineProps([s.m(getPad())]);`,
        "b.ts": `import "./a.ts";
export const PAD = 4;
export const getPad = () => 6;`,
      });
      const { entry, css } = await bundle(join(root, "b.ts"));
      assert.doesNotMatch(css, /padding-top:\s*1rem/);
      assert.doesNotMatch(css, /margin-top:\s*1\.5rem/);
      assert.match(css, /padding-top:\s*var\(--x-/);
      await assert.rejects(execute(entry), ReferenceError);
    },
  );

  await t.test(
    "cyclic importer calling exported hoisted function preserves local TDZ ReferenceError",
    async (t) => {
      const root = await fixture(t, {
        "a.ts": `${DSL}
import "./b.ts";
const get = () => 4;
export function render() {
  return inlineProps([s.p(get())]);
}`,
        "b.ts": `import { render } from "./a.ts";
export const early = render();`,
      });
      const { entry, css } = await bundle(join(root, "a.ts"));
      assert.doesNotMatch(css, /padding-top:\s*1rem/);
      await assert.rejects(execute(entry), ReferenceError);
    },
  );
});

test("extracts runtime TypeScript namespaces with proper merged-namespace scoping and ignores ambient ones", async (t) => {
  const root = await fixture(t, {
    "entry.ts": `${DSL}
const PAD = 8;
declare namespace AmbientOnly {
  export const skipped: unknown;
}
namespace UI {
  export const PAD = 4;
  export const card = inlineProps([s.flex]);
  export const localPad = inlineProps([s.p(PAD)]);
}
namespace UI {
  // Merged namespace: must not statically fold outer const PAD (8).
  export const mergedPad = inlineProps([s.p(PAD)]);
}
namespace Nested.Deep {
  export const box = inlineProps([s.grid]);
}
export const results = { card: UI.card, localPad: UI.localPad, mergedPad: UI.mergedPad, box: Nested.Deep.box };`,
  });
  const { entry, css, warnings } = await bundle(join(root, "entry.ts"));
  assert.deepEqual(warnings, []);
  const { results } = await execute(entry);
  assert.deepEqual(results.card, { className: ruleClass(css, "display:flex") });
  assert.deepEqual(results.box, { className: ruleClass(css, "display:grid") });
  // Must NOT fold outer PAD = 8 (2rem) into either the namespace block or its merged continuation.
  assert.doesNotMatch(css, /padding-top:\s*2rem/);
  const localVarValues = Object.values(results.localPad.style);
  assert.equal(localVarValues.length, 4);
  for (const val of localVarValues) assert.equal(val, "1rem");
  assert.equal(Object.values(results.mergedPad.style).length, 4);
});

test("declines folding query-qualified remote constants so custom loader variants take effect", async (t) => {
  const root = await fixture(t, {
    "tokens.ts": "export const PAD = 8;",
    "entry.ts": `${DSL}
import { PAD } from "./tokens.ts?variant=compact";
export const result = inlineProps([s.p(PAD)]);`,
  });
  const queryLoader = {
    name: "query-variant-loader",
    resolveId(source, importer) {
      if (source === "./tokens.ts?variant=compact" && importer) {
        return `${join(dirname(importer), "tokens.ts")}?variant=compact`;
      }
      return null;
    },
    load(id) {
      if (id.endsWith("tokens.ts?variant=compact")) return "export const PAD = 2;";
      return null;
    },
  };
  const { entry, css } = await bundle(join(root, "entry.ts"), { plugins: [queryLoader] });
  // Disk tokens.ts has PAD = 8 (2rem); must NOT fold 2rem.
  assert.doesNotMatch(css, /padding-top:\s*2rem/);
  assert.match(css, /padding-top:\s*var\(--x-/);
  const { result } = await execute(entry);
  const varValues = Object.values(result.style);
  assert.equal(varValues.length, 4);
  for (const val of varValues) assert.equal(val, "0.5rem");
});

test("does not statically fold third-party constants from node_modules", async (t) => {
  const root = await fs.mkdtemp(join(tmpdir(), "lusx-phys-nm-"));
  t.after(() => fs.rm(root, { recursive: true, force: true }));
  await fs.writeFile(join(root, "package.json"), '{"type":"module"}');

  await fs.mkdir(join(root, "node_modules/third-party-tokens"), { recursive: true });
  await fs.symlink(PACKAGE_ROOT, join(root, "node_modules/lusx-ts"), "junction");
  await fs.writeFile(
    join(root, "node_modules/third-party-tokens/package.json"),
    '{"name":"third-party-tokens","type":"module","exports":"./index.js"}',
  );
  await fs.writeFile(
    join(root, "node_modules/third-party-tokens/index.js"),
    "export const PAD = 4;",
  );

  const tsEntry = join(root, "ts-entry.ts");
  await fs.writeFile(
    tsEntry,
    `${DSL}
import { PAD } from "third-party-tokens";
export const dyn = inlineProps([s.p(PAD)]);
`,
  );

  const tsRes = await bundle(tsEntry);
  assert.doesNotMatch(tsRes.css, /padding-top:\s*1rem/);
  assert.match(tsRes.css, /padding-top:\s*var\(--x-/);
});

test("Rolldown plugin processes CSS with Lightning CSS, follows output.minify, supports targets, and allows opting out", async (t) => {
  const root = await fixture(t, {
    "entry.ts": `${DSL}
import * as c from "lusx-ts/c";
export const box = inlineProps([
  s.flex,
  s.selectNone,
  s.textSm,
  s.bg(c.blue500),
  s.md([s.p(4)]),
]);`,
  });
  const entry = join(root, "entry.ts");

  // Default Rolldown build (`output.minify` omitted / "dce-only") -> formatted Lightning CSS, no default targets.
  const formatted = await bundle(entry);
  assert.ok(formatted.css.includes("\n"), "Expected formatted CSS when output.minify is omitted");
  assert.ok(formatted.css.includes("line-height: 1.42857;"), formatted.css);
  assert.ok(formatted.css.includes("user-select: none;"), formatted.css);
  assert.ok(!formatted.css.includes("-webkit-user-select"), formatted.css);
  assert.equal(formatted.css.match(/@media\s*\(width\s*>=\s*48rem\)/g)?.length, 1, formatted.css);

  // Rolldown `output.minify: true` -> minified Lightning CSS automatically.
  const minified = await bundle(entry, { minify: true });
  assert.equal(minified.css.includes("\n"), false, minified.css);
  assert.ok(minified.css.includes("line-height:1.42857"), minified.css);
  assert.equal(minified.css.match(/@media\s*\(width>=48rem\)/g)?.length, 1, minified.css);

  // Explicit `lightningcss.minify` overrides `output.minify`.
  const forcedMinify = await bundle(entry, { minify: false, lightningcss: { minify: true } });
  assert.equal(forcedMinify.css, minified.css);
  const forcedPretty = await bundle(entry, { minify: true, lightningcss: { minify: false } });
  assert.equal(forcedPretty.css, formatted.css);

  // Browser string targets and native Lightning CSS Targets objects produce identical output.
  const safariStr = await bundle(entry, {
    minify: true,
    lightningcss: { targets: ["chrome111", "safari16.4"] },
  });
  const safariObj = await bundle(entry, {
    minify: true,
    lightningcss: { targets: { chrome: 111 << 16, safari: (16 << 16) | (4 << 8) } },
  });
  assert.equal(safariStr.css, safariObj.css);
  assert.ok(safariStr.css.includes("-webkit-user-select:none;user-select:none"), safariStr.css);
  assert.ok(safariStr.css.includes("oklch(62.3% .214 259.815)"), safariStr.css);

  // Older targets lower oklch and media query range syntax.
  const legacy = await bundle(entry, {
    minify: true,
    lightningcss: { targets: ["chrome100", "safari15"] },
  });
  assert.ok(!legacy.css.includes("oklch("), legacy.css);
  assert.ok(legacy.css.includes("@media (min-width:48rem)"), legacy.css);

  // Opt-out via `lightningcss: false` returns raw compiler output.
  const raw = await bundle(entry, { minify: true, lightningcss: false });
  assert.ok(raw.css.includes("line-height:calc(1.25 / 0.875)"), raw.css);
  assert.ok(raw.css.includes("@media (min-width: 48rem)"), raw.css);
  assert.ok(raw.css.includes("oklch(62.3% 0.214 259.815)"), raw.css);

  // Invalid targets fail eagerly when constructing the plugin.
  assert.throws(
    () => lusxPlugin({ lightningcss: { targets: "notabrowser1" } }),
    /Unsupported Lightning CSS target/,
  );
  assert.throws(() => lusxPlugin({ lightningcss: 123 }), /must be a boolean or an options object/);
});
