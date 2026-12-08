import fs from "node:fs";
import fsp from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";

const pkgRoot = path.resolve(import.meta.dirname, "..");
const distDir = path.join(pkgRoot, "dist");
const pkg = JSON.parse(fs.readFileSync(path.join(pkgRoot, "package.json"), "utf8"));

const errors = [];
function assert(cond, msg) {
  if (!cond) errors.push(msg);
}

function isInsideDist(absPath) {
  const rel = path.relative(distDir, absPath);
  return rel !== "" && !rel.startsWith("..") && !path.isAbsolute(rel);
}

function parseSpecifiers(filePath) {
  const src = fs.readFileSync(filePath, "utf8");
  const specifiers = [];
  const patterns = [
    /(?:^|\n)\s*import\s+(?:[^"';\n]+\s+from\s+)?["']([^"']+)["']/g,
    /(?:^|\n)\s*export\s+(?:\*(?:\s+as\s+[A-Za-z0-9_$]+)?|\{[^}]*\})\s+from\s+["']([^"']+)["']/g,
    /\bimport\s*\(\s*["']([^"']+)["']\s*\)/g,
  ];
  for (const re of patterns) {
    for (const m of src.matchAll(re)) {
      specifiers.push(m[1]);
    }
  }
  return specifiers;
}

function getClosure(entryRel) {
  const entryAbs = path.resolve(pkgRoot, entryRel);
  const seen = new Set();
  const specifiers = new Set();
  const stack = [entryAbs];
  while (stack.length > 0) {
    const cur = stack.pop();
    if (seen.has(cur)) continue;
    if (!fs.existsSync(cur)) {
      assert(false, `Missing file in closure of ${entryRel}: ${cur}`);
      continue;
    }
    seen.add(cur);
    for (const spec of parseSpecifiers(cur)) {
      specifiers.add(spec);
      if (spec.startsWith(".")) {
        const next = path.resolve(path.dirname(cur), spec);
        assert(
          isInsideDist(next),
          `Closure of ${entryRel} escapes dist/ via "${spec}" in ${path.relative(pkgRoot, cur)}`,
        );
        if (!seen.has(next)) stack.push(next);
      }
    }
  }
  const files = [...seen]
    .map((f) => path.relative(distDir, f))
    .sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
  const text = files.map((f) => fs.readFileSync(path.join(distDir, f), "utf8")).join("\n");
  return {
    files,
    specifiers: [...specifiers].sort((a, b) => (a < b ? -1 : a > b ? 1 : 0)),
    text,
  };
}

function listJsFiles(dir) {
  if (!fs.existsSync(dir)) return [];
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...listJsFiles(abs));
    } else if (entry.name.endsWith(".js") || entry.name.endsWith(".mjs")) {
      out.push(abs);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// 1. Verify every package.json export (`.js` + `.d.ts`) and private entries exist
// ---------------------------------------------------------------------------
const exportedDtsFiles = new Set();
for (const [subpath, target] of Object.entries(pkg.exports ?? {})) {
  if (typeof target === "string") {
    const abs = path.resolve(pkgRoot, target);
    assert(
      isInsideDist(abs) && fs.existsSync(abs),
      `Missing dist export for "${subpath}": ${target}`,
    );
    continue;
  }
  if (!target || typeof target !== "object") {
    assert(false, `Invalid export target for "${subpath}"`);
    continue;
  }
  for (const cond of ["import", "types"]) {
    const rel = target[cond];
    assert(
      typeof rel === "string" && rel.length > 0,
      `Missing "${cond}" condition for export "${subpath}"`,
    );
    if (typeof rel === "string") {
      const abs = path.resolve(pkgRoot, rel);
      assert(
        isInsideDist(abs) && fs.existsSync(abs),
        `Missing emitted ${cond} file for "${subpath}": ${rel}`,
      );
      if (cond === "types" && fs.existsSync(abs)) {
        exportedDtsFiles.add(abs);
      }
    }
  }
}

for (const internalFile of ["types.d.ts", "_uncompiled.js", "_compiler.js"]) {
  const abs = path.join(distDir, internalFile);
  assert(fs.existsSync(abs), `Missing required dist file: dist/${internalFile}`);
  if (internalFile.endsWith(".d.ts") && fs.existsSync(abs)) {
    exportedDtsFiles.add(abs);
  }
}

// Verify all relative imports inside emitted `.d.ts` files resolve within `dist/`
// and contain no lingering parent-directory (`../`) paths.
for (const dtsPath of exportedDtsFiles) {
  const src = fs.readFileSync(dtsPath, "utf8");
  for (const m of src.matchAll(/\bfrom\s+["'](\.[^"']+)["']/g)) {
    const spec = m[1];
    assert(
      !spec.startsWith(".."),
      `Unnormalized parent import "${spec}" in dist/${path.relative(distDir, dtsPath)}`,
    );
    const resolved = path.resolve(path.dirname(dtsPath), spec);
    assert(
      isInsideDist(resolved) && fs.existsSync(resolved),
      `Broken relative import "${spec}" in dist/${path.relative(distDir, dtsPath)}`,
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Verify physical native-ESM closure isolation
// ---------------------------------------------------------------------------
const ZERO_GLEAM_FORBIDDEN = [
  /_uncompiled/i,
  /_compiler/i,
  /gleam/i,
  /(?:^|\/)lui(?:\/|$)/i,
  /^rolldown(?:\/|$)/i,
  /^vite(?:\/|$)/i,
  /^magic-string$/i,
  /^lightningcss(?:\/|$)/i,
  /^node:/i,
];

const ZERO_GLEAM_CODE_MARKERS = [
  /\bclass CustomType\b/,
  /\bfunction foldDecls\b/,
  /\bfunction planModule\b/,
  /from\s+["']node:/,
  /from\s+["'](?:rolldown|vite|magic-string|lightningcss)(?:\/|["'])/,
];

for (const rel of ["./dist/runtime.js", "./dist/c.js", "./dist/var.js"]) {
  const closure = getClosure(rel);
  for (const file of closure.files) {
    for (const re of ZERO_GLEAM_FORBIDDEN) {
      assert(
        !re.test(file),
        `Closure isolation leak in ${rel}: forbidden file "${file}" matched ${re}`,
      );
    }
  }
  for (const spec of closure.specifiers) {
    for (const re of ZERO_GLEAM_FORBIDDEN) {
      assert(
        !re.test(spec),
        `Closure isolation leak in ${rel}: forbidden import "${spec}" matched ${re}`,
      );
    }
  }
  for (const re of ZERO_GLEAM_CODE_MARKERS) {
    assert(
      !re.test(closure.text),
      `Closure isolation leak in ${rel}: forbidden code matched ${re}`,
    );
  }
}

const BROWSER_INDEX_FORBIDDEN = [
  /_compiler/i,
  /gleam/i,
  /(?:^|\/)lui(?:\/|$)/i,
  /^rolldown(?:\/|$)/i,
  /^vite(?:\/|$)/i,
  /^magic-string$/i,
  /^lightningcss(?:\/|$)/i,
  /^node:/i,
];

const BROWSER_INDEX_CODE_MARKERS = [
  /\bclass CustomType\b/,
  /\bfunction planModule\b/,
  /from\s+["']node:/,
  /from\s+["'](?:rolldown|vite|magic-string|lightningcss)(?:\/|["'])/,
];

for (const rel of ["./dist/index.js", "./dist/s.js"]) {
  const closure = getClosure(rel);
  for (const file of closure.files) {
    for (const re of BROWSER_INDEX_FORBIDDEN) {
      assert(
        !re.test(file),
        `Closure isolation leak in ${rel}: forbidden file "${file}" matched ${re}`,
      );
    }
  }
  for (const spec of closure.specifiers) {
    for (const re of BROWSER_INDEX_FORBIDDEN) {
      assert(
        !re.test(spec),
        `Closure isolation leak in ${rel}: forbidden import "${spec}" matched ${re}`,
      );
    }
  }
  for (const re of BROWSER_INDEX_CODE_MARKERS) {
    assert(
      !re.test(closure.text),
      `Closure isolation leak in ${rel}: forbidden code matched ${re}`,
    );
  }
}

// Verify plugin and compiler closures stay isolated and self-contained.
const ROLLDOWN_ALLOWED_EXTERNALS = [/^rolldown(?:\/utils)?$/, /^lightningcss$/, /^node:/];
const VITE_ALLOWED_EXTERNALS = [/^vite$/, /^magic-string$/, /^lightningcss$/, /^node:/];

for (const { rel, allowedExternals, forbidden } of [
  {
    rel: "./dist/rolldown.js",
    allowedExternals: ROLLDOWN_ALLOWED_EXTERNALS,
    forbidden: [/^vite(?:\/|$)/, /^magic-string$/],
  },
  {
    rel: "./dist/vite.js",
    allowedExternals: VITE_ALLOWED_EXTERNALS,
    forbidden: [/^rolldown(?:\/|$)/],
  },
  {
    rel: "./dist/_compiler.js",
    allowedExternals: [],
    forbidden: [
      /^node:/,
      /^rolldown(?:\/|$)/,
      /^vite(?:\/|$)/,
      /^magic-string$/,
      /^lightningcss(?:\/|$)/,
    ],
  },
]) {
  const closure = getClosure(rel);
  for (const spec of closure.specifiers) {
    if (spec.startsWith(".")) continue;
    for (const re of forbidden) {
      assert(
        !re.test(spec),
        `Closure isolation leak in ${rel}: forbidden import "${spec}" matched ${re}`,
      );
    }
    assert(
      allowedExternals.some((re) => re.test(spec)),
      `Unexpected external import "${spec}" in ${rel}`,
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Verify ZERO `build/dev/javascript` leaks across ALL emitted dist/*.js files
// ---------------------------------------------------------------------------
for (const abs of listJsFiles(distDir)) {
  const text = fs.readFileSync(abs, "utf8");
  assert(
    !text.includes("build/dev/javascript"),
    `Found leaked "build/dev/javascript" reference in dist/${path.relative(distDir, abs)}`,
  );
  assert(
    !/\bclass CustomType\b/.test(text),
    `Found leaked Gleam runtime class in dist/${path.relative(distDir, abs)}`,
  );
  for (const spec of parseSpecifiers(abs)) {
    assert(
      !spec.includes("build/dev/javascript"),
      `Found static import to "build/dev/javascript" in dist/${path.relative(distDir, abs)}: ${spec}`,
    );
    if (spec.startsWith(".")) {
      const target = path.resolve(path.dirname(abs), spec);
      assert(
        isInsideDist(target),
        `Static import "${spec}" in dist/${path.relative(distDir, abs)} escapes dist/`,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// 4. Live dynamic `import()` smoke tests
// ---------------------------------------------------------------------------
const lusx = await import(pathToFileURL(path.join(distDir, "index.js")).href);
const s = await import(pathToFileURL(path.join(distDir, "s.js")).href);
const c = await import(pathToFileURL(path.join(distDir, "c.js")).href);
const v = await import(pathToFileURL(path.join(distDir, "var.js")).href);
const rt = await import(pathToFileURL(path.join(distDir, "runtime.js")).href);
const compiler = await import(pathToFileURL(path.join(distDir, "_compiler.js")).href);
const rolldownEntry = await import(pathToFileURL(path.join(distDir, "rolldown.js")).href);
const viteEntry = await import(pathToFileURL(path.join(distDir, "vite.js")).href);

// 4a. Shared physical IR chunk (`instanceof` across dist/s.js and dist/_uncompiled.js)
const cardStyle = lusx.style([s.flex, s.p(4), s.hover([s.bg(c.blue500)])]);
const cardClasses = lusx.toClassString(cardStyle);
assert(
  typeof cardClasses === "string" && cardClasses.split(/\s+/).filter(Boolean).length >= 3,
  `Expected non-empty multi-class string from uncompiled style([s.flex, s.p(4), s.hover([s.bg(c.blue500)])]), got ${JSON.stringify(cardClasses)}`,
);

// 4b. `merge` tombstone preservation & cancellation
const baseStyle = lusx.style([s.flex, s.p(4), s.bg(c.blue500)]);
const clearBg = lusx.style([s.unsetBg]);
assert(lusx.slotClass(baseStyle, "bg").length > 0, "Expected non-empty bg slot class on baseStyle");
const preservedTombstone = lusx.merge(clearBg);
const clearedStyle = lusx.merge(baseStyle, preservedTombstone);
assert(
  lusx.slotClass(clearedStyle, "bg") === "",
  `Expected unsetBg tombstone preserved through merge() to clear bg slot, got ${JSON.stringify(lusx.slotClass(clearedStyle, "bg"))}`,
);
assert(
  lusx.slotClass(clearedStyle, "display").length > 0,
  "Expected unrelated display slot to survive unsetBg tombstone",
);

// 4c. `props` omitting absent keys + plain object `style` when dynamic vars exist
const emptyProps = lusx.props(lusx.empty, false, null, undefined);
assert(
  Object.keys(emptyProps).length === 0,
  `Expected props(empty, false, null, undefined) to return {}, got ${JSON.stringify(emptyProps)}`,
);
const staticProps = lusx.props(lusx.style([s.flex]));
assert(
  typeof staticProps.className === "string" &&
    staticProps.className.length > 0 &&
    !("style" in staticProps) &&
    !("all" in staticProps),
  `Expected static props to contain only className, got ${JSON.stringify(staticProps)}`,
);
const dynStyle = rt.__d({}, [
  ["w", "x-w", "--x-w", rt.__fmt_px(42)],
  ["h", "x-h", "--x-h", rt.__fmt_rem(2)],
]);
const dynProps = lusx.props(dynStyle);
assert(
  dynProps.className === "x-w x-h" &&
    dynProps.style &&
    Object.getPrototypeOf(dynProps.style) === Object.prototype &&
    dynProps.style["--x-w"] === "42px" &&
    dynProps.style["--x-h"] === "2rem" &&
    !("all" in dynProps.style),
  `Unexpected dynamic props output: ${JSON.stringify(dynProps)}`,
);

// 4d. `attrs` returning CSS string `style` + omitting absent keys
const emptyAttrs = lusx.attrs(lusx.empty);
assert(
  Object.keys(emptyAttrs).length === 0,
  `Expected attrs(empty) to return {}, got ${JSON.stringify(emptyAttrs)}`,
);
const staticAttrs = lusx.attrs(lusx.style([s.flex]));
assert(
  typeof staticAttrs.class === "string" &&
    staticAttrs.class.length > 0 &&
    !("style" in staticAttrs),
  `Expected static attrs to contain only class, got ${JSON.stringify(staticAttrs)}`,
);
const dynAttrs = lusx.attrs(dynStyle);
assert(
  dynAttrs.class === "x-w x-h" && dynAttrs.style === "--x-w:42px;--x-h:2rem",
  `Unexpected dynamic attrs output: ${JSON.stringify(dynAttrs)}`,
);

// 4e. `__inlineProps`, `__inlineAttrs`, `inlineProps`, `inlineAttrs`
const inlineP = rt.__inlineProps("a b", [[["--x-pl", "--x-pr"], "1rem"]]);
assert(
  inlineP.className === "a b" &&
    inlineP.style?.["--x-pl"] === "1rem" &&
    inlineP.style?.["--x-pr"] === "1rem",
  `Unexpected __inlineProps output: ${JSON.stringify(inlineP)}`,
);
const inlineA = rt.__inlineAttrs("a b", [[["--x-pl", "--x-pr"], "1rem"]]);
assert(
  inlineA.class === "a b" && inlineA.style === "--x-pl:1rem;--x-pr:1rem",
  `Unexpected __inlineAttrs output: ${JSON.stringify(inlineA)}`,
);
const uncompiledInlineProps = lusx.inlineProps([s.flex]);
const uncompiledInlineAttrs = lusx.inlineAttrs([s.flex]);
assert(
  uncompiledInlineProps.className === staticProps.className &&
    uncompiledInlineAttrs.class === staticAttrs.class,
  "Uncompiled inlineProps/inlineAttrs did not match props/attrs",
);

// 4f. `c.var(colorVar("--accent"))` and var normalization
const accentToken = v.colorVar("--accent");
const normalizedToken = v.colorVar("accent");
const accentColor = c.var(accentToken);
assert(
  accentToken.name === "--accent" &&
    normalizedToken.name === "--accent" &&
    c.toCss(accentColor) === "var(--accent)" &&
    v.colorVarName(accentToken) === "--accent" &&
    v.lenVarName(v.lenVar("radius")) === "--radius",
  `Unexpected colorVar/c.var behavior: ${JSON.stringify({ accentToken, normalizedToken, css: c.toCss(accentColor) })}`,
);

// 4g. `_compiler` exposing pure TS `{ planner, catalog, fold, hash, fmt }` and canonical maps
assert(
  typeof compiler.planner?.planModule === "function" &&
    typeof compiler.planner?.renderCss === "function",
  "dist/_compiler.js missing planner functions",
);
assert(
  typeof compiler.catalog?.lookupStatic === "function" &&
    typeof compiler.catalog?.lookupParamUtil === "function",
  "dist/_compiler.js missing catalog functions",
);
assert(
  typeof compiler.fold?.foldDecls === "function" && typeof compiler.hash?.hashClass === "function",
  "dist/_compiler.js missing fold/hash functions",
);
assert(
  !("gleam" in compiler) && !("option" in compiler),
  "dist/_compiler.js must not export Gleam runtime helpers",
);
assert(
  compiler.JS_S_TO_CANONICAL?.flex === "flex" &&
    compiler.JS_C_TO_CANONICAL?.blue500 === "blue_500" &&
    compiler.JS_VAR_TO_CANONICAL?.colorVar === "color_var",
  "dist/_compiler.js missing canonical name lookup tables",
);

// 4h. `dist/rolldown.js` and `dist/vite.js` exports + end-to-end JS/TS extraction smoke tests
assert(
  typeof rolldownEntry.lusxPlugin === "function",
  "dist/rolldown.js missing lusxPlugin export",
);
assert(
  typeof viteEntry.lusx === "function" &&
    viteEntry.lusxVite === viteEntry.lusx &&
    viteEntry.default === viteEntry.lusx,
  "dist/vite.js missing matching lusx / lusxVite / default exports",
);

const rdPluginProbe = rolldownEntry.lusxPlugin();
assert(
  rdPluginProbe?.name === "lusx" &&
    typeof rdPluginProbe.transform === "function" &&
    typeof rdPluginProbe.generateBundle === "function",
  "dist/rolldown.js lusxPlugin() returned unexpected plugin shape",
);

const vitePluginsProbe = viteEntry.lusx();
assert(
  Array.isArray(vitePluginsProbe) &&
    vitePluginsProbe.length === 2 &&
    vitePluginsProbe[0]?.name === "lusx:pre" &&
    vitePluginsProbe[1]?.name === "lusx:post",
  "dist/vite.js lusx() returned unexpected plugin pair",
);

{
  const { rolldown } = await import("rolldown");
  const { build: viteBuild } = await import("vite");
  const tmpDir = await fsp.mkdtemp(path.join(os.tmpdir(), "lusx-verify-dist-"));
  try {
    await fsp.mkdir(path.join(tmpDir, "node_modules"), { recursive: true });
    await fsp.symlink(pkgRoot, path.join(tmpDir, "node_modules", "lusx-ts"), "dir");
    await fsp.writeFile(path.join(tmpDir, "package.json"), JSON.stringify({ type: "module" }));
    await fsp.writeFile(
      path.join(tmpDir, "entry.ts"),
      `import { style, props, inlineProps, inlineAttrs, colorVar } from "lusx-ts";
import * as s from "lusx-ts/s";
import * as c from "lusx-ts/c";
const accent = colorVar("accent");
export const box = style([s.flex, s.bg(c.blue500), s.color(c.var(accent)), s.hover([s.bg(c.emerald500)])]);
export function render(pad: number) {
  return {
    box: props(box),
    ip: inlineProps([s.flex, s.pPx(pad)]),
    ia: inlineAttrs([s.flex, s.pPx(pad)]),
  };
}
`,
    );

    const forbiddenDslIds = ["/dist/s.js", "/dist/c.js", "/dist/_uncompiled.js", "/dist/chunks/"];
    const hasForbiddenRendered = (chunks) => {
      for (const chunk of chunks) {
        if (chunk.type !== "chunk") continue;
        for (const [id, mod] of Object.entries(chunk.modules)) {
          const norm = id.replace(/\\/g, "/");
          if (mod.renderedLength > 0 && forbiddenDslIds.some((frag) => norm.includes(frag))) {
            return `${norm} (${mod.renderedLength}B)`;
          }
        }
      }
      return null;
    };

    // Rolldown E2E via dist/rolldown.js (default formatted + minified output)
    let rdCss = "";
    const rdBundle = await rolldown({
      input: path.join(tmpDir, "entry.ts"),
      plugins: [
        rolldownEntry.lusxPlugin({
          onCss: (css) => {
            rdCss = css;
          },
        }),
      ],
    });
    const rdOut = await rdBundle.generate({ format: "esm" });
    const rdFormattedCss = rdCss;
    await rdBundle.generate({ format: "esm", minify: true });
    const rdMinCss = rdCss;
    await rdBundle.close();

    assert(
      /display:\s*flex/.test(rdFormattedCss) && rdFormattedCss.includes("var(--accent)"),
      "dist/rolldown.js failed to emit expected formatted Lightning CSS output",
    );
    assert(
      rdMinCss.includes("display:flex") &&
        rdMinCss.includes("var(--accent)") &&
        !rdMinCss.includes("\n"),
      "dist/rolldown.js failed to emit expected minified Lightning CSS output",
    );
    assert(
      rdOut.output.some((o) => o.type === "asset" && o.fileName === "lusx.css"),
      "dist/rolldown.js did not emit lusx.css asset",
    );
    const rdLeak = hasForbiddenRendered(rdOut.output);
    assert(!rdLeak, `dist/rolldown.js failed to tree-shake DSL module: ${rdLeak}`);

    const rdChunk = rdOut.output.find((o) => o.type === "chunk");
    const rdOutFile = path.join(tmpDir, "rd-out.mjs");
    await fsp.writeFile(rdOutFile, rdChunk.code);
    const rdExec = await import(pathToFileURL(rdOutFile).href);
    const rdRes = rdExec.render(12);
    assert(
      typeof rdRes.box?.className === "string" &&
        rdRes.box.className.split(/\s+/).length >= 4 &&
        Object.values(rdRes.ip?.style ?? {}).every((val) => val === "12px") &&
        typeof rdRes.ia?.style === "string" &&
        rdRes.ia.style.includes(":12px"),
      `Unexpected dist/rolldown.js runtime execution output: ${JSON.stringify(rdRes)}`,
    );

    // Vite E2E via dist/vite.js
    await fsp.writeFile(
      path.join(tmpDir, "index.html"),
      `<!doctype html><html><head><title>verify</title></head><body><script type="module" src="/app.ts"></script></body></html>`,
    );
    await fsp.writeFile(
      path.join(tmpDir, "app.ts"),
      `import "virtual:lusx.css";\nimport { render } from "./entry.ts";\nexport default render(12);\n`,
    );
    let viteCss = "";
    const viteRes = await viteBuild({
      root: tmpDir,
      logLevel: "silent",
      plugins: [
        viteEntry.lusx({
          onCss: (css) => {
            viteCss = css;
          },
        }),
      ],
      build: { write: false },
    });
    const viteOutputs = (Array.isArray(viteRes) ? viteRes : [viteRes]).flatMap((r) => r.output);
    assert(
      viteCss === rdMinCss && viteCss.length > 0,
      "dist/vite.js minified CSS output did not match dist/rolldown.js minified CSS output",
    );
    const htmlAsset = viteOutputs.find((o) => o.fileName === "index.html");
    assert(
      typeof htmlAsset?.source === "string" && htmlAsset.source.includes('<link rel="stylesheet"'),
      "dist/vite.js did not inject stylesheet link into index.html",
    );
    const viteLeak = hasForbiddenRendered(viteOutputs);
    assert(!viteLeak, `dist/vite.js failed to tree-shake DSL module: ${viteLeak}`);

    // Direct relative-import fallback (no node_modules/lusx) via dist/rolldown.js
    const relDir = await fsp.mkdtemp(path.join(os.tmpdir(), "lusx-verify-rel-"));
    try {
      const toRel = (file) => path.relative(relDir, path.join(distDir, file)).replace(/\\/g, "/");
      await fsp.writeFile(
        path.join(relDir, "direct.mjs"),
        `import { style } from ${JSON.stringify(toRel("index.js"))};\nimport * as s from ${JSON.stringify(toRel("s.js"))};\nexport const x = style([s.flex]);\n`,
      );
      let relCss = "";
      const relBundle = await rolldown({
        input: path.join(relDir, "direct.mjs"),
        plugins: [
          rolldownEntry.lusxPlugin({
            onCss: (css) => {
              relCss = css;
            },
          }),
        ],
      });
      const relOut = await relBundle.generate({ format: "esm" });
      await relBundle.close();
      assert(
        /display:\s*flex/.test(relCss) && !hasForbiddenRendered(relOut.output),
        "dist/rolldown.js failed relative-import runtime fallback without node_modules/lusx-ts",
      );
    } finally {
      await fsp.rm(relDir, { recursive: true, force: true });
    }
  } finally {
    await fsp.rm(tmpDir, { recursive: true, force: true });
  }
}

if (errors.length > 0) {
  console.error("lusx dist verification FAILED:");
  for (const err of errors) console.error("  -", err);
  process.exit(1);
}

console.log(
  `Verified all ${Object.keys(pkg.exports ?? {}).length} lusx-ts package.json exports, closure isolation, zero build/dev/javascript leaks, and live runtime + compiler + rolldown/vite plugin smoke tests.`,
);
