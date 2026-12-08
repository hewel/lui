#!/usr/bin/env node
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import fsp from "node:fs/promises";
import http from "node:http";
import { createRequire } from "node:module";
import os from "node:os";
import path from "node:path";
import { parseArgs } from "node:util";
import tailwindcss from "@tailwindcss/vite";
import { lusx as lusxTsVite } from "lusx-ts/vite";
import { rolldown } from "rolldown";
import { build as viteBuild } from "vite";
import { lusxPlugin as lusxGleamRolldown } from "../../packages/lusx/plugin/rolldown.mjs";
import { componentSpec } from "./fixtures.mjs";

const BENCH_DIR = import.meta.dirname;
const REPO_ROOT = path.resolve(BENCH_DIR, "../..");
const LUSX_PKG_DIR = path.join(REPO_ROOT, "packages/lusx");
const VITE8_BASELINE_TARGETS = ["chrome111", "edge111", "firefox114", "safari16.4", "ios16.4"];

const DEFAULT_CHROMIUM =
  "/home/hewel/.cache/ms-playwright/chromium-1234/chrome-linux64/chrome";

function loadPlaywright() {
  const candidates = [
    path.join(BENCH_DIR, "package.json"),
    path.resolve(REPO_ROOT, "../ui/package.json"),
  ];
  for (const pkgJson of candidates) {
    if (!fs.existsSync(pkgJson)) continue;
    const req = createRequire(pkgJson);
    for (const name of ["playwright", "playwright-core"]) {
      try {
        return req(name);
      } catch {
        // try next
      }
    }
  }
  throw new Error("Playwright not found in benchmark/lusx-vs-tailwind or ../ui");
}

function summarize(samples) {
  const sorted = [...samples].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  const median = sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  return {
    median: Number(median.toFixed(2)),
    min: Number(sorted[0].toFixed(2)),
    max: Number(sorted[sorted.length - 1].toFixed(2)),
    samples: samples.map((v) => Number(v.toFixed(2))),
  };
}

function colorToTs(twColor) {
  if (twColor === "white" || twColor === "black") return `c.${twColor}`;
  const [name, shade] = twColor.split("-");
  return `c.${name}${shade}`;
}

function colorToGleam(twColor) {
  if (twColor === "white" || twColor === "black") return `c.${twColor}`;
  return `c.${twColor.replace("-", "_")}`;
}

const SPEC_COUNT = 50;

function makeTwSpecClasses(spec) {
  return [
    ...spec.layout.tw,
    "relative",
    "overflow-hidden",
    `gap-${spec.gap}`,
    `p-${spec.pad}`,
    `md:p-${spec.mdPad}`,
    spec.radius.tw,
    spec.borderWidth.tw,
    `border-${spec.border}`,
    `bg-${spec.bg}`,
    `text-${spec.text}`,
    spec.textSize.tw,
    spec.weight.tw,
    spec.shadow.tw,
    "select-none",
    `hover:bg-${spec.hoverBg}`,
    `dark:bg-${spec.darkBg}`,
    `dark:text-${spec.darkText}`,
  ].join(" ");
}

function makeTsSpecDecls(spec) {
  return [
    ...spec.layout.ts,
    "s.relative",
    "s.overflowHidden",
    `s.gap(${spec.gap})`,
    `s.p(${spec.pad})`,
    `s.md([s.p(${spec.mdPad})])`,
    `s.${spec.radius.ts}`,
    spec.borderWidth.ts,
    `s.borderColor(${colorToTs(spec.border)})`,
    `s.bg(${colorToTs(spec.bg)})`,
    `s.color(${colorToTs(spec.text)})`,
    `s.${spec.textSize.ts}`,
    `s.${spec.weight.ts}`,
    `s.${spec.shadow.ts}`,
    "s.selectNone",
    `s.hover([s.bg(${colorToTs(spec.hoverBg)})])`,
    `s.dark([s.bg(${colorToTs(spec.darkBg)}), s.color(${colorToTs(spec.darkText)})])`,
  ].join(", ");
}

function makeGleamSpecDecls(spec) {
  return [
    ...spec.layout.gleam,
    "s.relative",
    "s.overflow_hidden",
    `s.gap(${spec.gap})`,
    `s.p(${spec.pad})`,
    `s.md([s.p(${spec.mdPad})])`,
    `s.${spec.radius.gleam}`,
    spec.borderWidth.gleam,
    `s.border_color(${colorToGleam(spec.border)})`,
    `s.bg(${colorToGleam(spec.bg)})`,
    `s.color(${colorToGleam(spec.text)})`,
    `s.${spec.textSize.gleam}`,
    `s.${spec.weight.gleam}`,
    `s.${spec.shadow.gleam}`,
    "s.select_none",
    `s.hover([s.bg(${colorToGleam(spec.hoverBg)})])`,
    `s.dark([s.bg(${colorToGleam(spec.darkBg)}), s.color(${colorToGleam(spec.darkText)})])`,
  ].join(", ");
}

// Shared DOM harness helper embedded in all browser apps so every variant mounts/updates
// the exact same DOM structure and exposes identical window.__benchDriver methods.
const DOM_HARNESS_JS = `
function applyInlineStyles(el, prevStyle, nextStyle) {
  if (prevStyle) {
    for (const key in prevStyle) {
      if (!nextStyle || !(key in nextStyle)) {
        if (key.startsWith("--")) el.style.removeProperty(key);
        else el.style[key] = "";
      }
    }
  }
  if (nextStyle) {
    for (const key in nextStyle) {
      if (key.startsWith("--")) el.style.setProperty(key, nextStyle[key]);
      else el.style[key] = nextStyle[key];
    }
  }
}

const root = document.getElementById("app");
let cards = [];
let prevCardStyles = [];

function mountCards(count, dense, baseWidth) {
  root.textContent = "";
  cards = new Array(count);
  prevCardStyles = new Array(count);
  const frag = document.createDocumentFragment();
  for (let i = 0; i < count; i++) {
    const res = renderItem(i % ${SPEC_COUNT}, dense, baseWidth + (i % 40));
    const card = document.createElement("div");
    card.className = res.card.className || "";
    applyInlineStyles(card, null, res.card.style);
    const badge = document.createElement("span");
    badge.className = res.badge.className || "";
    badge.textContent = "Card " + i;
    card.appendChild(badge);
    frag.appendChild(card);
    cards[i] = card;
    prevCardStyles[i] = res.card.style || null;
  }
  root.appendChild(frag);
}

function updateCards(dense, baseWidth) {
  for (let i = 0; i < cards.length; i++) {
    const res = renderItem(i % ${SPEC_COUNT}, dense, baseWidth + (i % 40));
    const card = cards[i];
    card.className = res.card.className || "";
    applyInlineStyles(card, prevCardStyles[i], res.card.style);
    prevCardStyles[i] = res.card.style || null;
  }
}

function clearCards() {
  root.textContent = "";
  cards = [];
  prevCardStyles = [];
}

function inspectFirstCard() {
  const el = root.firstElementChild;
  if (!el) return null;
  const cs = getComputedStyle(el);
  return {
    display: cs.display,
    paddingTop: cs.paddingTop,
    paddingRight: cs.paddingRight,
    paddingBottom: cs.paddingBottom,
    paddingLeft: cs.paddingLeft,
    borderTopLeftRadius: cs.borderTopLeftRadius,
    backgroundColor: cs.backgroundColor,
    color: cs.color,
    width: cs.width,
    userSelect: cs.userSelect || cs.webkitUserSelect,
  };
}

function countStyleRules(ruleList) {
  let count = 0;
  for (let i = 0; i < ruleList.length; i++) {
    const r = ruleList[i];
    if (r.cssRules && r.cssRules.length > 0) count += countStyleRules(r.cssRules);
    else count++;
  }
  return count;
}

function domMetrics() {
  let classBytes = 0;
  let nodes = 0;
  const all = root.querySelectorAll("*");
  for (let i = 0; i < all.length; i++) {
    nodes++;
    classBytes += all[i].className.length;
  }
  let rules = 0;
  for (const sheet of document.styleSheets) {
    try { rules += countStyleRules(sheet.cssRules); } catch {}
  }
  return { nodes, classBytes, rules };
}

window.__benchDriver = {
  mount: mountCards,
  update: updateCards,
  clear: clearCards,
  setDark: (on) => document.documentElement.classList.toggle("dark", on),
  inspectFirstCard,
  domMetrics,
};
`;

async function buildTailwindBrowserApp(workRoot, name, useMerge) {
  const dir = path.join(workRoot, name);
  const srcDir = path.join(dir, "src");
  await fsp.mkdir(srcDir, { recursive: true });
  await fsp.symlink(path.join(BENCH_DIR, "node_modules"), path.join(dir, "node_modules"), "dir");

  const specs = Array.from({ length: SPEC_COUNT }, (_, i) => makeTwSpecClasses(componentSpec(i)));
  await fsp.writeFile(path.join(dir, "package.json"), '{"type":"module","sideEffects":false}\n');
  await fsp.writeFile(
    path.join(dir, "index.html"),
    '<!doctype html><html><head><title>TW4 Browser</title></head><body><div id="app"></div><script type="module" src="/src/main.ts"></script></body></html>\n',
  );
  await fsp.writeFile(
    path.join(dir, "style.css"),
    `@layer theme, base, components, utilities;
@import "tailwindcss/theme.css" layer(theme);
@import "tailwindcss/utilities.css" layer(utilities) source("./src");
@custom-variant dark (&:where(.dark, .dark *));
`,
  );
  const mergeImport = useMerge
    ? 'import { twMerge as combine } from "tailwind-merge";'
    : 'import { clsx as combine } from "clsx";';
  await fsp.writeFile(
    path.join(srcDir, "main.ts"),
    `import "../style.css";
${mergeImport}
const BASES = ${JSON.stringify(specs)};
const COMPACT = "px-2 py-1 pt-0 md:px-2 md:py-1 md:pt-0 rounded-md";
const BADGE = "inline-flex items-center px-3 py-1 rounded-full text-xs font-semibold text-white bg-blue-600 hover:bg-blue-700";

function renderItem(idx: number, dense: boolean, widthPx: number) {
  return {
    card: {
      className: combine(BASES[idx], dense && COMPACT),
      style: { width: \`\${widthPx}px\` },
    },
    badge: { className: BADGE },
  };
}
${DOM_HARNESS_JS}
`,
  );

  const outDir = path.join(workRoot, `dist-${name}`);
  await viteBuild({
    root: dir,
    base: "./",
    configFile: false,
    logLevel: "silent",
    plugins: [tailwindcss()],
    build: { outDir, emptyOutDir: true },
  });
  return outDir;
}

async function buildLusxTsBrowserApp(workRoot, name) {
  const dir = path.join(workRoot, name);
  const srcDir = path.join(dir, "src");
  await fsp.mkdir(srcDir, { recursive: true });
  await fsp.symlink(path.join(BENCH_DIR, "node_modules"), path.join(dir, "node_modules"), "dir");

  const baseDecls = Array.from({ length: SPEC_COUNT }, (_, i) => `  style([${makeTsSpecDecls(componentSpec(i))}]),`);
  await fsp.writeFile(path.join(dir, "package.json"), '{"type":"module","sideEffects":false}\n');
  await fsp.writeFile(
    path.join(dir, "index.html"),
    '<!doctype html><html><head><title>Lusx TS Browser</title></head><body><div id="app"></div><script type="module" src="/src/main.ts"></script></body></html>\n',
  );
  await fsp.writeFile(
    path.join(srcDir, "main.ts"),
    `import "virtual:lusx.css";
import { inlineProps, props, style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";

const BASES = [
${baseDecls.join("\n")}
];
const COMPACT = style([s.px(2), s.py(1), s.pt(0), s.md([s.px(2), s.py(1), s.pt(0)]), s.roundedMd]);
const BADGE = inlineProps([s.inlineFlex, s.itemsCenter, s.px(3), s.py(1), s.roundedFull, s.textXs, s.fontSemibold, s.color(c.white), s.bg(c.blue600), s.hover([s.bg(c.blue700)])]);

function renderItem(idx: number, dense: boolean, widthPx: number) {
  return {
    card: props(BASES[idx], dense && COMPACT, style([s.wPx(widthPx)])),
    badge: BADGE,
  };
}
${DOM_HARNESS_JS}
`,
  );

  const outDir = path.join(workRoot, `dist-${name}`);
  await viteBuild({
    root: dir,
    base: "./",
    configFile: false,
    logLevel: "silent",
    plugins: [lusxTsVite({ darkMode: "class" })],
    build: { outDir, emptyOutDir: true },
  });
  return outDir;
}

async function buildLusxGleamBrowserApp(workRoot, name) {
  const dir = path.join(workRoot, name);
  const srcDir = path.join(dir, "src");
  await fsp.mkdir(srcDir, { recursive: true });

  const relLui = path.relative(dir, REPO_ROOT).replaceAll("\\", "/");
  const relLusx = path.relative(dir, LUSX_PKG_DIR).replaceAll("\\", "/");
  await fsp.writeFile(
    path.join(dir, "gleam.toml"),
    `name = "lusx_browser_bench"
version = "0.1.0"
target = "javascript"

[dependencies]
gleam_stdlib = ">= 0.51.0 and < 2.0.0"
lui = { path = "${relLui}" }
lusx = { path = "${relLusx}" }
`,
  );
  const manifestTemplate = await fsp.readFile(path.join(REPO_ROOT, "examples/lusx/manifest.toml"), "utf8");
  await fsp.writeFile(
    path.join(dir, "manifest.toml"),
    manifestTemplate
      .replaceAll('path = "../../packages/lusx"', `path = "${relLusx}"`)
      .replaceAll('path = "../.."', `path = "${relLui}"`),
  );

  const cases = Array.from({ length: SPEC_COUNT }, (_, i) =>
    `    ${i} -> lusx.style([${makeGleamSpecDecls(componentSpec(i))}])`,
  );
  await fsp.writeFile(
    path.join(srcDir, "lusx_browser_bench.gleam"),
    `import lusx
import lusx/c
import lusx/s

pub fn base_style(idx: Int) -> lusx.Style {
  case idx {
${cases.join("\n")}
    _ -> lusx.empty
  }
}

pub fn compact_style() -> lusx.Style {
  lusx.style([s.px(2), s.py(1), s.pt(0), s.md([s.px(2), s.py(1), s.pt(0)]), s.rounded_md])
}

pub fn badge_class() -> String {
  lusx.to_class_string([
    lusx.style([s.inline_flex, s.items_center, s.px(3), s.py(1), s.rounded_full, s.text_xs, s.font_semibold, s.color(c.white), s.bg(c.blue_600), s.hover([s.bg(c.blue_700)])]),
  ])
}

pub fn card_style(idx: Int, dense: Bool, width_px: Int) -> lusx.Style {
  lusx.merge([
    base_style(idx),
    lusx.when(dense, compact_style()),
    lusx.style([s.w_px(width_px)]),
  ])
}
`,
  );

  execFileSync("gleam", ["build", "--target", "javascript"], {
    cwd: dir,
    stdio: ["ignore", "pipe", "pipe"],
  });

  const entryMjs = path.join(dir, "entry.mjs");
  await fsp.writeFile(
    entryMjs,
    `import { card_style, badge_class } from "./build/dev/javascript/lusx_browser_bench/lusx_browser_bench.mjs";
const BADGE_CLASS = badge_class();

function styleToProps(st) {
  let className = "";
  let style;
  const slots = st.s;
  for (const k in slots) {
    const entry = slots[k];
    if (entry === null) continue;
    if (typeof entry === "string") {
      className = className ? className + " " + entry : entry;
    } else {
      className = className ? className + " " + entry[0] : entry[0];
      if (!style) style = {};
      style[entry[1]] = entry[2];
    }
  }
  return style ? { className, style } : { className };
}

function renderItem(idx, dense, widthPx) {
  return {
    card: styleToProps(card_style(idx, dense, widthPx)),
    badge: { className: BADGE_CLASS },
  };
}
${DOM_HARNESS_JS}
`,
  );

  const outDir = path.join(workRoot, `dist-${name}`);
  await fsp.mkdir(outDir, { recursive: true });
  const b = await rolldown({
    input: entryMjs,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    plugins: [
      lusxGleamRolldown({
        fileName: "lusx.css",
        darkMode: "class",
        lightningcss: { targets: VITE8_BASELINE_TARGETS },
      }),
    ],
    onwarn() {},
  });
  await b.write({ dir: outDir, entryFileNames: "app.js", format: "esm", minify: true });
  await b.close();

  await fsp.writeFile(
    path.join(outDir, "index.html"),
    '<!doctype html><html><head><title>Lusx Gleam Browser</title><link rel="stylesheet" href="./lusx.css"></head><body><div id="app"></div><script type="module" src="./app.js"></script></body></html>\n',
  );
  return outDir;
}

function startStaticServer(dirsByPrefix) {
  const mime = {
    ".html": "text/html; charset=utf-8",
    ".js": "text/javascript; charset=utf-8",
    ".css": "text/css; charset=utf-8",
  };
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const urlPath = (req.url ?? "/").split("?")[0];
      const [, prefix, ...rest] = urlPath.split("/");
      const baseDir = dirsByPrefix[prefix];
      if (!baseDir) {
        res.statusCode = 404;
        res.end("Not found");
        return;
      }
      const rel = rest.join("/") || "index.html";
      const filePath = path.join(baseDir, rel);
      if (!fs.existsSync(filePath)) {
        res.statusCode = 404;
        res.end("Not found");
        return;
      }
      res.setHeader("Content-Type", mime[path.extname(filePath)] ?? "application/octet-stream");
      fs.createReadStream(filePath).pipe(res);
    });
    server.listen(0, "127.0.0.1", () => {
      const { port } = server.address();
      resolve({ server, baseUrl: `http://127.0.0.1:${port}` });
    });
  });
}

async function measureOp(page, fn) {
  return page.evaluate(
    (code) =>
      new Promise((resolve) => {
        const start = performance.now();
        (0, eval)(code);
        requestAnimationFrame(() => {
          requestAnimationFrame(() => {
            resolve(performance.now() - start);
          });
        });
      }),
    fn,
  );
}

export async function runBrowserBench({ rows = 1000, rounds = 5, chromiumPath } = {}) {
  const { chromium } = loadPlaywright();
  const executablePath = chromiumPath ?? (fs.existsSync(DEFAULT_CHROMIUM) ? DEFAULT_CHROMIUM : undefined);

  const workRoot = await fsp.mkdtemp(path.join(os.tmpdir(), "lusx-tw4-browser-"));
  let server;
  let browser;
  try {
    const dirs = {
      "tw-merge": await buildTailwindBrowserApp(workRoot, "tw-merge", true),
      "tw-clsx": await buildTailwindBrowserApp(workRoot, "tw-clsx", false),
      "lusx-ts": await buildLusxTsBrowserApp(workRoot, "lusx-ts"),
      "lusx-gleam": await buildLusxGleamBrowserApp(workRoot, "lusx-gleam"),
    };

    const srv = await startStaticServer(dirs);
    server = srv.server;
    const baseUrl = srv.baseUrl;

    browser = await chromium.launch({
      executablePath,
      headless: true,
      args: ["--js-flags=--expose-gc", "--disable-dev-shm-usage"],
    });

    const variants = [
      { key: "tailwind-v4 + twMerge", prefix: "tw-merge", checkOverrideParity: true },
      { key: "tailwind-v4 + clsx (no dedup)", prefix: "tw-clsx", checkOverrideParity: false },
      { key: "lusx-ts (vite)", prefix: "lusx-ts", checkOverrideParity: true },
      { key: "lusx-gleam (rolldown)", prefix: "lusx-gleam", checkOverrideParity: true },
    ];

    // 1. Computed-style parity verification across all deterministic-override contenders.
    const paritySnapshots = {};
    for (const v of variants) {
      const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
      await page.goto(`${baseUrl}/${v.prefix}/index.html`, { waitUntil: "networkidle" });
      await page.evaluate(() => window.__benchDriver.mount(1, false, 120));
      const baseStyle = await page.evaluate(() => window.__benchDriver.inspectFirstCard());
      await page.evaluate(() => window.__benchDriver.update(true, 160));
      const denseStyle = await page.evaluate(() => window.__benchDriver.inspectFirstCard());
      await page.evaluate(() => window.__benchDriver.setDark(true));
      const darkStyle = await page.evaluate(() => window.__benchDriver.inspectFirstCard());
      await page.close();
      paritySnapshots[v.key] = { base: baseStyle, dense: denseStyle, dark: darkStyle };
    }

    const ref = paritySnapshots["tailwind-v4 + twMerge"];
    for (const v of variants) {
      if (!v.checkOverrideParity) continue;
      const snap = paritySnapshots[v.key];
      for (const state of ["base", "dense", "dark"]) {
        for (const prop of [
          "display",
          "paddingTop",
          "paddingRight",
          "paddingBottom",
          "paddingLeft",
          "borderTopLeftRadius",
          "backgroundColor",
          "color",
          "width",
          "userSelect",
        ]) {
          assert.equal(
            snap[state][prop],
            ref[state][prop],
            `Computed-style parity mismatch for ${v.key} [${state}.${prop}]: got ${snap[state][prop]}, expected ${ref[state][prop]}`,
          );
        }
      }
      // Verify dense override actually applied `pt-0 px-2 py-1 rounded-md` (0px top, 8px left/right, 4px bottom, 6px radius).
      assert.equal(snap.dense.paddingTop, "0px", `${v.key} dense pt-0`);
      assert.equal(snap.dense.paddingLeft, "8px", `${v.key} dense px-2`);
      assert.equal(snap.dense.paddingBottom, "4px", `${v.key} dense py-1`);
      assert.equal(snap.dense.borderTopLeftRadius, "6px", `${v.key} dense rounded-md`);
      assert.notEqual(snap.dark.backgroundColor, snap.dense.backgroundColor, `${v.key} dark mode changed bg`);
    }

    // 2. Rotating multi-round timing + DOM & heap metrics.
    const samples = Object.fromEntries(
      variants.map((v) => [
        v.key,
        { mount1k: [], override1k: [], darkToggle: [], clear1k: [], heapMiB: [], dom: null },
      ]),
    );

    for (let r = 0; r < rounds; r++) {
      // Rotate execution order across rounds to eliminate thermal/order bias.
      const rotated = [...variants.slice(r % variants.length), ...variants.slice(0, r % variants.length)];
      for (const v of rotated) {
        const page = await browser.newPage({ viewport: { width: 1280, height: 800 } });
        const cdp = await page.context().newCDPSession(page);
        await page.goto(`${baseUrl}/${v.prefix}/index.html`, { waitUntil: "networkidle" });

        // Warmup cycle
        await measureOp(page, `window.__benchDriver.mount(${rows}, false, 120)`);
        await measureOp(page, `window.__benchDriver.update(true, 160)`);
        await measureOp(page, `window.__benchDriver.setDark(true)`);
        await measureOp(page, `window.__benchDriver.setDark(false)`);
        await measureOp(page, `window.__benchDriver.clear()`);

        // Force GC before measured cycle
        for (let g = 0; g < 3; g++) await cdp.send("HeapProfiler.collectGarbage");

        const mountMs = await measureOp(page, `window.__benchDriver.mount(${rows}, false, 120)`);
        const dom = await page.evaluate(() => window.__benchDriver.domMetrics());
        for (let g = 0; g < 3; g++) await cdp.send("HeapProfiler.collectGarbage");
        const heap = await cdp.send("Runtime.getHeapUsage");

        const overrideMs = await measureOp(page, `window.__benchDriver.update(true, 180)`);
        const darkMs = await measureOp(page, `window.__benchDriver.setDark(true)`);
        const clearMs = await measureOp(page, `window.__benchDriver.clear()`);

        const bucket = samples[v.key];
        bucket.mount1k.push(mountMs);
        bucket.override1k.push(overrideMs);
        bucket.darkToggle.push(darkMs);
        bucket.clear1k.push(clearMs);
        bucket.heapMiB.push(heap.usedSize / (1024 * 1024));
        bucket.dom = dom;

        await cdp.detach();
        await page.close();
      }
    }

    const summary = {};
    for (const v of variants) {
      const b = samples[v.key];
      summary[v.key] = {
        mount1kMs: summarize(b.mount1k),
        override1kMs: summarize(b.override1k),
        darkToggleMs: summarize(b.darkToggle),
        clear1kMs: summarize(b.clear1k),
        heapUsedMiB: summarize(b.heapMiB),
        dom: b.dom,
      };
    }

    return {
      rows,
      rounds,
      specCount: SPEC_COUNT,
      computedStyleParityVerified: true,
      paritySample: ref,
      results: summary,
    };
  } finally {
    await browser?.close();
    if (server) await new Promise((resolve) => server.close(resolve));
    await fsp.rm(workRoot, { recursive: true, force: true });
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { values } = parseArgs({
    options: {
      rows: { type: "string", default: "1000" },
      rounds: { type: "string", default: "5" },
      chromium: { type: "string" },
    },
  });
  const res = await runBrowserBench({
    rows: Number.parseInt(values.rows, 10),
    rounds: Number.parseInt(values.rounds, 10),
    chromiumPath: values.chromium,
  });
  console.log(JSON.stringify(res, null, 2));
}
