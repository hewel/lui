import assert from "node:assert/strict";
import { EventEmitter, on } from "node:events";
import { mkdir, mkdtemp, rm, symlink, unlink, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import test from "node:test";
import { build, createServer } from "vite";
import { lusx } from "../dist/vite.js";

const PACKAGE_ROOT = resolve(import.meta.dirname, "..");
const CSS_ID = "virtual:lusx.css";
const BLUE = "oklch(62.3% 0.214 259.815)";
const RED = "oklch(63.7% 0.237 25.331)";
const normalizeCssValue = (value) => value.replace(/\b0(\.\d+)/g, "$1").trim();
const normalizeDecl = (decl) => {
  const idx = decl.indexOf(":");
  if (idx === -1) return decl.trim();
  return `${decl.slice(0, idx).trim()}:${normalizeCssValue(decl.slice(idx + 1).replace(/;\s*$/, ""))}`;
};
const tokens = (color) =>
  `import { colorVar } from "lusx-ts";\nimport * as c from "lusx-ts/c";\nexport const BRAND = c.${color};\nexport const ACCENT = colorVar("--accent");`;
const APP = `import { inlineProps, props, style, type Color } from "lusx-ts";
import * as s from "lusx-ts/s";
import { BRAND } from "./tokens.ts";
export const stat = inlineProps([s.bg(BRAND), s.hover([s.bg(BRAND)])]);
export const dynamic = (n: number, brand: Color) => props(style([s.p(n), s.bg(brand)]));
if (import.meta.hot) import.meta.hot.accept();`;
const LAZY = `import { props, style } from "lusx-ts";
import * as s from "lusx-ts/s";
import { colorVar } from "lusx-ts/var";
import { BRAND } from "./tokens.ts";
export const lazyProps = props(style([s.setColor(colorVar("lazy-accent"), BRAND), s.md([s.grid])]));
if (import.meta.hot) import.meta.hot.accept();`;
const SERVER_ONLY = `import { inlineProps } from "lusx-ts";
import * as s from "lusx-ts/s";
export const serverOnly = inlineProps([s.z(92)]);`;

async function fixture(t, files = {}) {
  const root = await mkdtemp(join(tmpdir(), "lusx-vite-"));
  t.after(() => rm(root, { recursive: true, force: true }));
  await mkdir(join(root, "node_modules"));
  await symlink(PACKAGE_ROOT, join(root, "node_modules/lusx-ts"), "junction");
  await Promise.all(
    Object.entries({
      "package.json": '{"type":"module","sideEffects":false}',
      "tokens.ts": tokens("blue500"),
      "App.ts": APP,
      ...files,
    }).map(([name, code]) => writeFile(join(root, name), code)),
  );
  return { root, configFile: false, logLevel: "silent" };
}

async function buildOutput(config, options = {}) {
  const result = await build({ ...config, build: { write: false, minify: false, ...options } });
  return [result].flat().flatMap(({ output }) => output);
}

function getAsset(output, pattern) {
  const matches = output.filter((item) => item.type === "asset" && pattern.test(item.fileName));
  assert.equal(
    matches.length,
    1,
    `expected one ${pattern} asset: ${output.map((item) => item.fileName).join(", ")}`,
  );
  return { file: matches[0].fileName, text: String(matches[0].source) };
}

function ruleClass(css, declaration) {
  const viteCss = css.match(/const __vite__css = ("(?:[^"\\]|\\.)*")/)?.[1];
  const source = viteCss ? JSON.parse(viteCss) : css;
  const target = normalizeDecl(declaration);
  for (const [, selectors, body] of source.matchAll(/([^{}@]+)\{([^{}]+)\}/g)) {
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

function stylesheetHref(html) {
  const links = [...html.matchAll(/<link\b[^>]*\brel="stylesheet"[^>]*\bhref="([^"]+)"[^>]*>/g)];
  assert.equal(links.length, 1, html);
  return links[0][1];
}

function assertCascade(css, color) {
  const normColor = normalizeCssValue(color);
  const expectedOrder = [
    `--lazy-accent: ${normColor}`,
    "padding-top: var(--x-",
    `:hover {\n  background-color: ${normColor}`,
    "@media (width >= 48rem)",
  ];
  let previous = -1;
  for (const rule of expectedOrder) {
    const current = css.indexOf(rule);
    assert.ok(current > previous, `missing or misordered rule ${rule}:\n${css}`);
    previous = current;
  }
}

test("Vite production emits sorted, content-hashed CSS across chunks and links it under a non-root base", async (t) => {
  const fixtureConfig = await fixture(t, {
    "index.html":
      '<!doctype html><html><head><title>Lusx</title></head><body><script type="module" src="/main.ts"></script></body></html>',
    "main.ts": `import "virtual:lusx.css";
import { stat, dynamic } from "./App.ts";
import { BRAND } from "./tokens.ts";
import { dead } from "./dead.ts";
document.body.className = stat.className!;
window.addEventListener("resize", () => Object.assign(document.body.style, dynamic(innerWidth, BRAND).style));
document.body.onclick = () => import("./lazy.ts").then(({ lazyProps }) => document.body.className = lazyProps.className!);
if (import.meta.env.DEV) console.log(dead);`,
    "lazy.ts": LAZY,
    "dead.ts": `import { inlineProps } from "lusx-ts";
import * as s from "lusx-ts/s";
export const dead = inlineProps([s.z(91)]);`,
    "ssr.ts": `import "virtual:lusx.css";
export { stat, dynamic } from "./App.ts";
export { serverOnly } from "./ServerOnly.ts";`,
    "ServerOnly.ts": SERVER_ONLY,
  });
  const config = { ...fixtureConfig, base: "/app/", plugins: [lusx()] };

  async function client(color) {
    const output = await buildOutput(config);
    const css = getAsset(output, /\.css$/);
    assert.match(css.file, /^assets\/lusx-[\w-]+\.css$/);
    assert.equal(stylesheetHref(getAsset(output, /^index\.html$/).text), `/app/${css.file}`);
    assertCascade(css.text, color);
    assert.match(css.text, /background-color:\s*var\(--x-[a-z0-9]+\)/);
    assert.doesNotMatch(css.text, /z-index:\s*9[12]\b/);
    const entry = output.find((chunk) => chunk.type === "chunk" && chunk.isEntry);
    const lazy = output.find((chunk) => chunk.type === "chunk" && chunk.isDynamicEntry);
    assert.ok(entry.dynamicImports.includes(lazy.fileName));
    assert.ok(Object.hasOwn(lazy.modules, join(config.root, "lazy.ts").replaceAll("\\", "/")));
    return css;
  }

  const first = await client(BLUE);
  assert.ok(!first.text.includes(normalizeCssValue(RED)));
  const ssr = await buildOutput(config, {
    ssr: true,
    rollupOptions: { input: join(config.root, "ssr.ts") },
  });
  assert.ok(!ssr.some((item) => item.type === "asset" && /\.(css|html)$/.test(item.fileName)));
  const serverEntry = ssr.find((item) => item.type === "chunk" && item.isEntry);
  assert.ok(serverEntry);
  const server = await import(
    `data:text/javascript;base64,${Buffer.from(serverEntry.code).toString("base64")}`
  );
  assert.ok(
    server.stat.className.split(" ").includes(ruleClass(first.text, `background-color:${BLUE}`)),
  );
  assert.match(server.serverOnly.className, /^x[a-z0-9]+$/);
  const dyn = server.dynamic(6, { css: RED });
  const vars = {};
  for (const prop of [
    "padding-top",
    "padding-right",
    "padding-bottom",
    "padding-left",
    "background-color",
  ]) {
    const name = first.text.match(new RegExp(`${prop}:\\s*var\\((--x-[a-z0-9]+)\\)`))?.[1];
    assert.ok(name, `missing dynamic rule for ${prop}`);
    vars[name] = prop === "background-color" ? RED : "1.5rem";
    assert.ok(dyn.className.split(" ").includes(ruleClass(first.text, `${prop}:var(${name})`)));
  }
  assert.deepEqual(dyn.style, vars);

  await writeFile(join(config.root, "tokens.ts"), tokens("red500"));
  const second = await client(RED);
  assert.notEqual(first.file, second.file);
  assert.ok(!second.text.includes(normalizeCssValue(BLUE)));
});

test("Vite library mode emits a standalone CSS asset when bundled", async (t) => {
  const config = await fixture(t, {
    "lib.ts": `import "virtual:lusx.css";\nexport { stat } from "./App.ts";`,
  });
  const output = await buildOutput(
    { ...config, plugins: [lusx()] },
    {
      lib: { entry: join(config.root, "lib.ts"), formats: ["es"], fileName: "components" },
    },
  );
  const css = getAsset(output, /\.css$/);
  assert.equal(css.file, "lusx.css");
  const entry = output.find((item) => item.type === "chunk" && item.isEntry);
  const lib = await import(
    `data:text/javascript;base64,${Buffer.from(entry.code).toString("base64")}`
  );
  assert.ok(
    lib.stat.className.split(" ").includes(ruleClass(css.text, `background-color:${BLUE}`)),
  );
});

test("Vite library mode extracts when lusx-ts is externalized and honors custom assetFileNames", async (t) => {
  const config = await fixture(t, {
    "lib.ts": `import "virtual:lusx.css";\nexport { stat, dynamic } from "./App.ts";`,
  });
  const output = await buildOutput(
    { ...config, plugins: [lusx()] },
    {
      lib: { entry: join(config.root, "lib.ts"), formats: ["es"], fileName: "components" },
      rollupOptions: {
        external: [/^lusx-ts(\/|$)/],
        output: { assetFileNames: "styles/[name]-[hash][extname]" },
      },
    },
  );
  const css = getAsset(output, /\.css$/);
  assert.match(
    css.file,
    /^styles\/lusx-[\w-]+\.css$/,
    `Expected hashed library CSS asset, got ${css.file}`,
  );
  assert.ok(
    css.text.includes(`background-color: ${normalizeCssValue(BLUE)}`),
    `Expected extracted CSS in externalized library build:\n${css.text}`,
  );
  const entry = output.find((item) => item.type === "chunk" && item.isEntry);
  assert.ok(entry);
  assert.doesNotMatch(
    entry.code,
    /from\s*["']lusx-ts(?:\/s)?["']/,
    `Externalized library should not import root "lusx-ts" or "lusx-ts/s":\n${entry.code}`,
  );
  assert.match(
    entry.code,
    /from\s*["']lusx-ts\/runtime["']/,
    `Expected externalized library to import "lusx-ts/runtime":\n${entry.code}`,
  );
  // Rewrite bare "lusx-ts/runtime" to the real dist/runtime.js to execute the built externalized library bundle.
  const runtimeUrl = new URL("../dist/runtime.js", import.meta.url).href;
  const runnable = entry.code.replaceAll('"lusx-ts/runtime"', JSON.stringify(runtimeUrl));
  const lib = await import(
    `data:text/javascript;base64,${Buffer.from(runnable).toString("base64")}`
  );
  assert.ok(
    lib.stat.className.split(" ").includes(ruleClass(css.text, `background-color:${BLUE}`)),
  );
});

test("Vite HTML injection skips script, style, comment, title, and attribute </head> markers", async (t) => {
  const html = [
    "<!doctype html><html><head>",
    "<!-- </head> -->",
    "<title></head></title>",
    '<meta name="marker" content="</head>">',
    '<script>const marker = "</head>";</script>',
    "<style>/* </head> */</style>",
    '</head><body><script type="module" src="/main.ts"></script></body></html>',
  ].join("\n");
  const fixtureConfig = await fixture(t, {
    "index.html": html,
    "main.ts": `import "virtual:lusx.css";\nimport { stat } from "./App.ts";\ndocument.body.className = stat.className!;`,
  });
  const output = await buildOutput({ ...fixtureConfig, base: "/sub/", plugins: [lusx()] });
  const css = getAsset(output, /\.css$/);
  const emittedHtml = getAsset(output, /^index\.html$/).text;
  const href = stylesheetHref(emittedHtml);
  assert.equal(href, `/sub/${css.file}`);
  assert.ok(
    emittedHtml.includes('<script>const marker = "</head>";</script>'),
    "Script content must remain intact",
  );
  assert.ok(
    emittedHtml.includes("<style>/* </head> */</style>"),
    "Style content must remain intact",
  );
  assert.ok(emittedHtml.includes("<title></head></title>"), "Title content must remain intact");
  assert.ok(
    emittedHtml.includes('<meta name="marker" content="</head>">'),
    "Meta attribute must remain intact",
  );
  assert.equal(
    emittedHtml.includes(`<!-- <link`),
    false,
    "Stylesheet link must not be injected inside HTML comment",
  );
  const commentCloseIndex = emittedHtml.indexOf("-->");
  const linkIndex = emittedHtml.indexOf(`href="${href}"`);
  const styleCloseIndex = emittedHtml.indexOf("</style>");
  const realHeadCloseIndex = emittedHtml.lastIndexOf("</head>");
  assert.ok(
    linkIndex > commentCloseIndex && linkIndex > styleCloseIndex && linkIndex < realHeadCloseIndex,
    `Expected stylesheet link after comment and </style> and before final </head>:\n${emittedHtml}`,
  );
});

test("Vite dev does not commit stale CSS when a token changes during an owner's first transform", async (t) => {
  const config = await fixture(t, {
    "pad.ts": "export const PAD = 4;",
    "App.ts": `import { inlineProps } from "lusx-ts";
import * as s from "lusx-ts/s";
import { BRAND } from "./tokens.ts";
import { PAD } from "./pad.ts";
export const stat = inlineProps([s.bg(BRAND), s.p(PAD)]);
if (import.meta.hot) import.meta.hot.accept();`,
  });

  // Deterministic barrier: pause App.ts's first transform AFTER it resolves/reads tokens.ts
  // (when it proceeds to resolve "./pad.ts"), mutate tokens.ts and fire hotUpdate, then release.
  let enteredBarrier;
  const barrierReached = new Promise((resolve) => {
    enteredBarrier = resolve;
  });
  let releaseBarrier;
  const barrierOpen = new Promise((resolve) => {
    releaseBarrier = resolve;
  });
  let pausedOnce = false;
  const barrierPlugin = {
    name: "test-first-read-barrier",
    enforce: "pre",
    async resolveId(source, importer) {
      if (!pausedOnce && source === "./pad.ts" && importer?.endsWith("App.ts")) {
        pausedOnce = true;
        enteredBarrier();
        await barrierOpen;
      }
      return null;
    },
  };

  let hotUpdateSeen;
  const hotUpdateDone = new Promise((resolve) => {
    hotUpdateSeen = resolve;
  });
  const observerPlugin = {
    name: "test-hot-update-observer",
    enforce: "post",
    hotUpdate({ file }) {
      if (this.environment?.name === "client" && file.endsWith("tokens.ts")) hotUpdateSeen();
    },
  };

  const server = await createServer({
    ...config,
    plugins: [barrierPlugin, lusx(), observerPlugin],
    server: { middlewareMode: true, ws: false, watch: null, preTransformRequests: false },
    optimizeDeps: { noDiscovery: true, include: [] },
  });
  try {
    const client = server.environments.client;
    await client.transformRequest(CSS_ID);
    const firstTransformPromise = client.transformRequest("/App.ts");
    await barrierReached;

    // Token changes on disk and Vite processes hotUpdate BEFORE App.ts finishes its first commit.
    await writeFile(join(config.root, "tokens.ts"), tokens("red500"));
    server.watcher.emit("change", join(config.root, "tokens.ts"));
    await Promise.race([
      hotUpdateDone,
      new Promise((_, reject) =>
        setTimeout(() => reject(new Error("Timed out waiting for hotUpdate")), 4000),
      ),
    ]);
    releaseBarrier();

    const appResult = await firstTransformPromise;
    assert.ok(appResult?.code);
    const cssResult = await client.transformRequest(CSS_ID);
    assert.ok(cssResult?.code);
    const redClass = ruleClass(cssResult.code, `background-color:${RED}`);
    assert.ok(
      appResult.code.includes(redClass),
      `Expected fresh RED class ${redClass} in App.ts:\n${appResult.code}`,
    );
    assert.equal(
      cssResult.code.includes(BLUE),
      false,
      `Stale BLUE rule leaked into virtual CSS:\n${cssResult.code}`,
    );
  } finally {
    releaseBarrier();
    await server.close();
  }
});

test("Vite dev refreshes early virtual CSS, invalidates remote token owners, and removes stale rules", async (t) => {
  const config = await fixture(t, { "Lazy.ts": LAZY, "ServerOnly.ts": SERVER_ONLY });
  const server = await createServer({
    ...config,
    plugins: [lusx()],
    server: { middlewareMode: true, ws: false, watch: null, preTransformRequests: false },
    optimizeDeps: { noDiscovery: true, include: [] },
  });
  try {
    const client = server.environments.client;
    const messages = new EventEmitter();
    const { send } = client.hot;
    t.mock.method(client.hot, "send", (payload) => {
      send.call(client.hot, payload);
      if (payload.type === "update") messages.emit("updates", payload.updates);
    });
    async function change(event, file, expectedPaths) {
      // Inject one event at Vite's watcher boundary, then wait for Vite's real HMR pipeline.
      const updates = on(messages, "updates", { signal: AbortSignal.timeout(4000) });
      server.watcher.emit(event, join(config.root, file));
      for await (const [batch] of updates) {
        if (expectedPaths.every((path) => batch.some((update) => update.acceptedPath === path)))
          return;
      }
    }
    async function transformed(url, environment = client) {
      const result = await environment.transformRequest(url);
      assert.ok(result, `no transformed response for ${url}`);
      return result.code;
    }

    const empty = await transformed(CSS_ID);
    assert.doesNotMatch(empty, /\.x[a-z0-9]+\{/);
    const app = await transformed("/App.ts");
    assert.doesNotMatch(app, /["']lusx-ts\/s["']|\/dist\/s\.js\b/);
    const appCss = await transformed(CSS_ID);
    const oldClass = ruleClass(appCss, `background-color:${BLUE}`);
    assert.ok(app.includes(oldClass));
    assert.doesNotMatch(appCss, /--lazy-accent:/);
    await transformed("/Lazy.ts");
    const both = await transformed(CSS_ID);
    assert.match(both, /--lazy-accent:oklch\(62\.3% 0\.214 259\.815\)/);
    assert.match(both, /display:grid/);
    assert.ok(both.includes(oldClass));

    // Walk the full transitive Vite dev ESM module graph and verify ZERO fallback/declaration/Gleam chunks are loaded.
    const visited = new Set();
    const queue = ["/App.ts", "/Lazy.ts", "/tokens.ts"];
    const graphIds = new Set();
    while (queue.length > 0) {
      const url = queue.shift();
      if (!url || visited.has(url)) continue;
      visited.add(url);
      await transformed(url);
      const mod =
        (await client.moduleGraph.getModuleByUrl(url)) ?? client.moduleGraph.getModuleById(url);
      if (!mod) continue;
      if (mod.id) graphIds.add(mod.id.replaceAll("\\", "/"));
      for (const dep of mod.importedModules) {
        if (dep.id) graphIds.add(dep.id.replaceAll("\\", "/"));
        if (dep.url && !visited.has(dep.url) && !dep.url.startsWith("/@vite/")) queue.push(dep.url);
      }
    }
    const allIds = [...graphIds];
    assert.ok(
      allIds.some((id) => id.endsWith("/dist/runtime.js")),
      `Expected dist/runtime.js in dev graph:\n${allIds.join("\n")}`,
    );
    assert.ok(
      allIds.some((id) => id.endsWith("/dist/var.js")),
      `Expected dist/var.js in dev graph:\n${allIds.join("\n")}`,
    );
    for (const forbidden of [
      /\/dist\/index\.js\b/,
      /\/dist\/_uncompiled\.js\b/,
      /\/dist\/s\.js\b/,
      /\/dist\/chunks\/s-/,
      /\/dist\/_compiler\.js\b/,
      /gleam/i,
    ]) {
      assert.equal(
        allIds.some((id) => forbidden.test(id)),
        false,
        `Transitive Vite dev graph leaked ${forbidden}:\n${allIds.join("\n")}`,
      );
    }

    const serverOnly = await transformed("/ServerOnly.ts", server.environments.ssr);
    assert.match(serverOnly, /className: ["']x[a-z0-9]+["']/);

    await writeFile(join(config.root, "tokens.ts"), tokens("red500"));
    await change("change", "tokens.ts", ["/App.ts", CSS_ID]);
    const updatedApp = await transformed("/App.ts");
    const updatedCss = await transformed(CSS_ID);
    const newClass = ruleClass(updatedCss, `background-color:${RED}`);
    assert.notEqual(newClass, oldClass);
    assert.ok(updatedApp.includes(newClass));
    assert.ok(!updatedApp.includes(oldClass));
    assert.ok(!updatedCss.includes(oldClass));
    assert.doesNotMatch(updatedCss, /z-index:92/);

    await writeFile(
      join(config.root, "Lazy.ts"),
      `export const lazyProps = {};\nif (import.meta.hot) import.meta.hot.accept();`,
    );
    await change("change", "Lazy.ts", ["/Lazy.ts"]);
    await transformed("/Lazy.ts");
    const withoutLazy = await transformed(CSS_ID);
    assert.doesNotMatch(withoutLazy, /--lazy-accent:|display:grid/);
    assert.ok(withoutLazy.includes(newClass));

    await unlink(join(config.root, "App.ts"));
    await change("unlink", "App.ts", [CSS_ID]);
    assert.equal(await transformed(CSS_ID), empty);
  } finally {
    await server.close();
  }
});

test("Vite build processes CSS with Lightning CSS, inherits Vite build/css config, supports overrides, and leaves dev untouched", async (t) => {
  const fixtureConfig = await fixture(t, {
    "index.html":
      '<!doctype html><html><head><title>Lightning</title></head><body><script type="module" src="/main.ts"></script></body></html>',
    "main.ts": `import "virtual:lusx.css";
import { inlineProps } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
export const box = inlineProps([
  s.flex,
  s.selectNone,
  s.textSm,
  s.bg(c.blue500),
  s.md([s.p(4)]),
]);
document.body.className = box.className!;`,
  });

  async function runViteBuild(extraConfig = {}, pluginOptions) {
    const result = await build({
      ...fixtureConfig,
      ...extraConfig,
      plugins: [lusx(pluginOptions)],
      build: { write: false, ...extraConfig.build },
    });
    const outputs = [result].flat().flatMap(({ output }) => output);
    return getAsset(outputs, /\.css$/);
  }

  // 1. Default Vite production build: minified, calc folded, @media merged, Vite 8 baseline targets (-webkit-user-select + oklch preserved).
  const prodDefault = await runViteBuild();
  assert.equal(
    prodDefault.text.includes("\n"),
    false,
    `Expected minified CSS:\n${prodDefault.text}`,
  );
  assert.ok(
    prodDefault.text.includes("-webkit-user-select:none;user-select:none"),
    prodDefault.text,
  );
  assert.ok(prodDefault.text.includes("line-height:1.42857"), prodDefault.text);
  assert.ok(prodDefault.text.includes("oklch(62.3% .214 259.815)"), prodDefault.text);
  assert.equal(
    prodDefault.text.match(/@media\s*\(width>=48rem\)/g)?.length,
    1,
    `Expected merged @media block:\n${prodDefault.text}`,
  );

  // 2. Inherits Vite build.cssMinify: false (formatted non-minified CSS).
  const unminified = await runViteBuild({ build: { cssMinify: false } });
  assert.ok(unminified.text.includes("\n"), "Expected formatted CSS when build.cssMinify is false");
  assert.ok(unminified.text.includes("-webkit-user-select: none;"), unminified.text);
  assert.ok(unminified.text.includes("line-height: 1.42857;"), unminified.text);

  // 3. Inherits Vite build.cssTarget (older browsers lower oklch and @media range syntax, changing content hash).
  const legacyTarget = await runViteBuild({ build: { cssTarget: ["chrome100", "safari15"] } });
  assert.notEqual(
    legacyTarget.file,
    prodDefault.file,
    "Expected distinct content-hashed filename for lowered CSS",
  );
  assert.ok(
    !legacyTarget.text.includes("oklch("),
    `Expected oklch lowered for chrome100/safari15:\n${legacyTarget.text}`,
  );
  assert.ok(legacyTarget.text.includes("@media (min-width:48rem)"), legacyTarget.text);
  assert.ok(
    legacyTarget.text.includes("-webkit-user-select:none;user-select:none"),
    legacyTarget.text,
  );

  // 4. Inherits build.cssTarget: false (no vendor prefixing or lowering).
  const noCssTarget = await runViteBuild({ build: { cssTarget: false } });
  assert.ok(!noCssTarget.text.includes("-webkit-user-select"), noCssTarget.text);
  assert.ok(noCssTarget.text.includes("user-select:none"), noCssTarget.text);

  // 5. Inherits css.lightningcss.targets when build.cssTarget is not explicitly set,
  //    while build.cssTarget takes precedence when both are explicitly set, and cssModules is never inherited.
  const viaViteLightning = await runViteBuild({
    css: {
      lightningcss: {
        targets: { chrome: 100 << 16, safari: 15 << 16 },
        cssModules: true,
      },
    },
  });
  assert.ok(
    !viaViteLightning.text.includes("oklch("),
    `Expected css.lightningcss.targets to lower oklch:\n${viaViteLightning.text}`,
  );
  assert.match(
    viaViteLightning.text,
    /\.xyqma3hy\{display:flex\}/,
    "cssModules must never rename lusx atomic hashes",
  );

  const cssTargetWins = await runViteBuild({
    css: { lightningcss: { targets: { chrome: 100 << 16, safari: 15 << 16 } } },
    build: { cssTarget: ["chrome111", "safari16.4"] },
  });
  assert.ok(cssTargetWins.text.includes("oklch(62.3% .214 259.815)"), cssTargetWins.text);

  // 6. Plugin options override Vite config (targets: false, minify: false) and lightningcss: false opts out cleanly.
  const pluginOverride = await runViteBuild(
    {},
    { lightningcss: { minify: false, targets: false } },
  );
  assert.ok(pluginOverride.text.includes("\n"));
  assert.ok(!pluginOverride.text.includes("-webkit-user-select"), pluginOverride.text);

  const optedOut = await runViteBuild({}, { lightningcss: false });
  assert.ok(optedOut.text.includes("line-height:calc(1.25 / 0.875)"), optedOut.text);
  assert.ok(optedOut.text.includes("@media (min-width: 48rem)"), optedOut.text);
  assert.ok(optedOut.text.includes("oklch(62.3% 0.214 259.815)"), optedOut.text);
  assert.ok(!optedOut.text.includes("-webkit-user-select"), optedOut.text);

  // 7. Vite dev (`serve`) leaves `virtual:lusx.css` untouched by plugin Lightning CSS (native Vite CSS pipeline only).
  const server = await createServer({
    ...fixtureConfig,
    plugins: [lusx({ lightningcss: { minify: true, targets: ["chrome100", "safari15"] } })],
    server: { middlewareMode: true, ws: false, watch: null, preTransformRequests: false },
    optimizeDeps: { noDiscovery: true, include: [] },
  });
  try {
    const client = server.environments.client;
    await client.transformRequest("/main.ts");
    const devCss = await client.transformRequest(CSS_ID);
    assert.ok(devCss?.code, "Expected virtual:lusx.css in dev");
    assert.ok(
      devCss.code.includes("oklch(62.3% 0.214 259.815)"),
      "Dev CSS must not be lowered by plugin Lightning CSS",
    );
    assert.ok(
      devCss.code.includes("calc(1.25 / 0.875)"),
      "Dev CSS must not be folded by plugin Lightning CSS",
    );
    assert.ok(
      !devCss.code.includes("-webkit-user-select"),
      "Dev CSS must not be prefixed by plugin Lightning CSS",
    );
  } finally {
    await server.close();
  }
});
