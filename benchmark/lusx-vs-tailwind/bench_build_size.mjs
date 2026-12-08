#!/usr/bin/env node
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { EventEmitter, on } from "node:events";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { performance } from "node:perf_hooks";
import { parseArgs } from "node:util";
import zlib from "node:zlib";
import tailwindcss from "@tailwindcss/vite";
import { lusxPlugin as lusxTsRolldown } from "lusx-ts/rolldown";
import { lusx as lusxTsVite } from "lusx-ts/vite";
import { rolldown } from "rolldown";
import { build as viteBuild, createServer } from "vite";
import { lusxPlugin as lusxGleamRolldown } from "../../packages/lusx/plugin/rolldown.mjs";
import {
  generateLusxGleamFixture,
  generateLusxTsFixture,
  generateTailwindFixture,
} from "./fixtures.mjs";

const VITE8_BASELINE_TARGETS = ["chrome111", "edge111", "firefox114", "safari16.4", "ios16.4"];

export function measureBytes(input) {
  const buf = typeof input === "string" ? Buffer.from(input, "utf8") : Buffer.from(input);
  return {
    raw: buf.byteLength,
    gzip: zlib.gzipSync(buf, { level: 9 }).byteLength,
    brotli: zlib.brotliCompressSync(buf, {
      params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11 },
    }).byteLength,
  };
}

export function summarize(samples) {
  const sorted = [...samples].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  const median = sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  const mean = sorted.reduce((acc, v) => acc + v, 0) / sorted.length;
  return {
    median: Number(median.toFixed(2)),
    mean: Number(mean.toFixed(2)),
    min: Number(sorted[0].toFixed(2)),
    max: Number(sorted[sorted.length - 1].toFixed(2)),
    samples: samples.map((v) => Number(v.toFixed(2))),
  };
}

function collectOutputSizes(outputs) {
  let css = "";
  let js = "";
  let cssFiles = 0;
  let jsFiles = 0;
  for (const item of outputs) {
    if (item.type === "asset" && item.fileName.endsWith(".css")) {
      css += typeof item.source === "string" ? item.source : new TextDecoder().decode(item.source);
      cssFiles++;
    } else if (item.type === "chunk" && item.fileName.endsWith(".js")) {
      js += item.code;
      jsFiles++;
    }
  }
  assert.ok(css.length > 0, "expected non-empty CSS output");
  assert.ok(js.length > 0, "expected non-empty JS output");
  const cssSizes = measureBytes(css);
  const jsSizes = measureBytes(js);
  const totalBuf = Buffer.concat([Buffer.from(css, "utf8"), Buffer.from(js, "utf8")]);
  return {
    css: cssSizes,
    js: jsSizes,
    total: {
      raw: cssSizes.raw + jsSizes.raw,
      gzip: cssSizes.gzip + jsSizes.gzip,
      brotli: cssSizes.brotli + jsSizes.brotli,
      combinedGzip: zlib.gzipSync(totalBuf, { level: 9 }).byteLength,
    },
    cssFiles,
    jsFiles,
    cssSample: css,
  };
}

async function benchViteColdBuild(dir, createPlugins, rounds) {
  const runOnce = async () => {
    const start = performance.now();
    const res = await viteBuild({
      root: dir,
      configFile: false,
      logLevel: "silent",
      plugins: createPlugins(),
      build: { write: false },
    });
    const elapsed = performance.now() - start;
    const outputs = [res].flat().flatMap((r) => r.output);
    return { elapsed, outputs };
  };

  // Warmup
  const warm = await runOnce();
  const sizes = collectOutputSizes(warm.outputs);

  const times = [];
  for (let r = 0; r < rounds; r++) {
    const { elapsed } = await runOnce();
    times.push(elapsed);
  }
  return {
    buildMs: summarize(times),
    css: sizes.css,
    js: sizes.js,
    total: sizes.total,
  };
}

async function benchRolldownColdBuild(entry, createPlugin, rounds) {
  const runOnce = async () => {
    const start = performance.now();
    const b = await rolldown({
      input: entry,
      platform: "browser",
      treeshake: { moduleSideEffects: false },
      plugins: [createPlugin()],
      onwarn() {},
    });
    const { output } = await b.generate({ format: "esm", minify: true });
    await b.close();
    const elapsed = performance.now() - start;
    return { elapsed, output };
  };

  const warm = await runOnce();
  const sizes = collectOutputSizes(warm.output);

  const times = [];
  for (let r = 0; r < rounds; r++) {
    const { elapsed } = await runOnce();
    times.push(elapsed);
  }
  return {
    buildMs: summarize(times),
    css: sizes.css,
    js: sizes.js,
    total: sizes.total,
  };
}

async function benchGleamAndRolldown(dir, entry, rounds) {
  // Measure Gleam compilation (clean app target dir) + Rolldown bundling separately.
  const gleamTimes = [];
  const appBuildDir = path.join(dir, "build/dev/javascript/lusx_bench_app");

  // Warmup full gleam build (compiles gleam_stdlib + lui + lusx deps once).
  execFileSync("gleam", ["build", "--target", "javascript"], {
    cwd: dir,
    stdio: ["ignore", "pipe", "pipe"],
  });

  // Measure app-level gleam compile (cleaning only the app output) and Rolldown bundle.
  for (let r = 0; r < rounds; r++) {
    await fs.rm(appBuildDir, { recursive: true, force: true });
    const start = performance.now();
    execFileSync("gleam", ["build", "--target", "javascript"], {
      cwd: dir,
      stdio: ["ignore", "pipe", "pipe"],
    });
    gleamTimes.push(performance.now() - start);
  }

  const rd = await benchRolldownColdBuild(
    entry,
    () => lusxGleamRolldown({
      fileName: "lusx.css",
      lightningcss: { targets: VITE8_BASELINE_TARGETS },
    }),
    rounds,
  );

  return {
    gleamBuildMs: summarize(gleamTimes),
    rolldownMs: rd.buildMs,
    totalBuildMs: summarize(gleamTimes.map((g, i) => g + rd.buildMs.samples[i])),
    css: rd.css,
    js: rd.js,
    total: rd.total,
  };
}

async function benchViteHmr({ kind, dir, count, firstComponentFile, tokensFile, rounds }) {
  const isTw = kind === "tailwind";
  const cssUrl = isTw ? "/style.css" : "virtual:lusx.css";
  const server = await createServer({
    root: dir,
    configFile: false,
    logLevel: "silent",
    plugins: isTw ? [tailwindcss()] : [lusxTsVite()],
    server: { middlewareMode: true, ws: false, watch: null, preTransformRequests: false },
    optimizeDeps: { noDiscovery: true, include: [] },
  });

  try {
    const client = server.environments.client;
    const updatesEmitter = new EventEmitter();
    const origSend = client.hot.send.bind(client.hot);
    client.hot.send = (payload) => {
      origSend(payload);
      if (payload?.type === "update" || payload?.type === "full-reload") {
        updatesEmitter.emit("hot", payload);
      }
    };

    // Prime the dev module graph like a real loaded browser page.
    await client.transformRequest("/src/main.ts");
    await client.transformRequest(cssUrl);
    for (let i = 0; i < count; i++) {
      await client.transformRequest(`/src/components/Comp${i}.ts`);
    }
    await client.transformRequest("/src/tokens.ts");
    const initialCss = await client.transformRequest(cssUrl);
    assert.ok(initialCss?.code, `Expected initial dev CSS for ${kind}`);

    const origComp0 = await fs.readFile(firstComponentFile, "utf8");
    const origTokens = await fs.readFile(tokensFile, "utf8");

    const waitHotUpdate = async (triggerFn, expectedUrls, assertCssFn) => {
      const iter = on(updatesEmitter, "hot", { signal: AbortSignal.timeout(15000) });
      const start = performance.now();
      await triggerFn();
      const seen = new Set();
      let notifyMs = 0;
      for await (const [payload] of iter) {
        if (payload.type === "full-reload") {
          notifyMs = performance.now() - start;
          break;
        }
        for (const u of payload.updates ?? []) {
          seen.add(u.acceptedPath);
          seen.add(u.path);
        }
        if (expectedUrls.some((url) => seen.has(url))) {
          notifyMs = performance.now() - start;
          break;
        }
      }
      // Browser fetches all invalidated modules + updated CSS module.
      for (const url of expectedUrls) {
        await client.transformRequest(url);
      }
      const cssRes = await client.transformRequest(cssUrl);
      const totalMs = performance.now() - start;
      assertCssFn(cssRes?.code ?? "");
      return { notifyMs, totalMs };
    };

    // Scenario 1: Single component style edit (toggle a unique color on Comp0).
    const compSwapTargets = isTw
      ? ["bg-red-700", "bg-emerald-700"]
      : ["c.red700", "c.emerald700"];
    const compMarkers = isTw
      ? ["bg-red-700", "bg-emerald-700"]
      : ["oklch(50.5% 0.213 27.518)", "oklch(50.8% 0.118 165.612)"];

    const compNotify = [];
    const compTotal = [];
    // Warmup + measured rounds
    for (let r = -1; r < rounds; r++) {
      const nextIdx = (r + 1) % 2;
      const nextColor = compSwapTargets[nextIdx];
      const nextMarker = compMarkers[nextIdx];
      const mutated = isTw
        ? origComp0.replace(/bg-[a-z]+-\d+/, nextColor)
        : origComp0.replace(/s\.bg\(c\.[a-z]+\d+\)/, `s.bg(${nextColor})`);
      const timing = await waitHotUpdate(
        async () => {
          await fs.writeFile(firstComponentFile, mutated);
          server.watcher.emit("change", firstComponentFile);
        },
        ["/src/components/Comp0.ts", cssUrl],
        (code) => assert.ok(code.includes(nextMarker), `HMR component CSS missing ${nextMarker}`),
      );
      if (r >= 0) {
        compNotify.push(timing.notifyMs);
        compTotal.push(timing.totalMs);
      }
    }
    await fs.writeFile(firstComponentFile, origComp0);

    // Scenario 2: Shared token edit imported by ALL `count` components.
    const tokColors = isTw
      ? ["bg-amber-600", "bg-red-600"]
      : ["c.amber600", "c.red600"];
    const tokMarkers = isTw
      ? ["bg-amber-600", "bg-red-600"]
      : ["oklch(66.6% 0.179 58.318)", "oklch(57.7% 0.245 27.325)"];

    const tokNotify = [];
    const tokTotal = [];
    const allCompUrls = Array.from({ length: count }, (_, i) => `/src/components/Comp${i}.ts`);
    for (let r = -1; r < rounds; r++) {
      const nextIdx = (r + 1) % 2;
      const nextColor = tokColors[nextIdx];
      const nextMarker = tokMarkers[nextIdx];
      const mutated = isTw
        ? origTokens.replace("bg-blue-600", nextColor)
        : origTokens.replace("c.blue600", nextColor);
      // In Tailwind, editing tokens.ts only invalidates tokens.ts + style.css.
      // In lusx-ts, compile-time folding invalidates all N importing components + virtual:lusx.css.
      const refetchUrls = isTw ? ["/src/tokens.ts", cssUrl] : [...allCompUrls, cssUrl];
      const timing = await waitHotUpdate(
        async () => {
          await fs.writeFile(tokensFile, mutated);
          server.watcher.emit("change", tokensFile);
        },
        refetchUrls,
        (code) => assert.ok(code.includes(nextMarker), `HMR token CSS missing ${nextMarker}`),
      );
      if (r >= 0) {
        tokNotify.push(timing.notifyMs);
        tokTotal.push(timing.totalMs);
      }
    }
    await fs.writeFile(tokensFile, origTokens);

    return {
      componentEdit: {
        notifyMs: summarize(compNotify),
        totalMs: summarize(compTotal),
      },
      sharedTokenEdit: {
        notifyMs: summarize(tokNotify),
        totalMs: summarize(tokTotal),
      },
    };
  } finally {
    await server.close();
  }
}

export async function runBuildAndSizeBench({ scales = [10, 100, 500], rounds = 5 } = {}) {
  const workRoot = await fs.mkdtemp(path.join(os.tmpdir(), "lusx-tw4-bench-"));
  try {
    const results = {
      scales,
      rounds,
      coldBuilds: {},
      hmr: {},
    };

    for (const count of scales) {
      results.coldBuilds[count] = {};
      for (const mode of ["static", "overridable"]) {
        const twNoPreDir = path.join(workRoot, `tw-nopre-${mode}-${count}`);
        const twPreDir = path.join(workRoot, `tw-pre-${mode}-${count}`);
        const lusxTsDir = path.join(workRoot, `lusx-ts-${mode}-${count}`);
        const lusxGleamDir = path.join(workRoot, `lusx-gleam-${mode}-${count}`);

        await generateTailwindFixture(twNoPreDir, { count, mode, preflight: false });
        await generateTailwindFixture(twPreDir, { count, mode, preflight: true });
        const tsFix = await generateLusxTsFixture(lusxTsDir, { count, mode });
        const gleamFix = await generateLusxGleamFixture(lusxGleamDir, { count, mode });

        const twNoPre = await benchViteColdBuild(twNoPreDir, () => [tailwindcss()], rounds);
        const twPre = await benchViteColdBuild(twPreDir, () => [tailwindcss()], rounds);
        const lusxVite = await benchViteColdBuild(lusxTsDir, () => [lusxTsVite()], rounds);
        const lusxRd = await benchRolldownColdBuild(
          tsFix.rolldownEntry,
          () => lusxTsRolldown({
            fileName: "lusx.css",
            lightningcss: { targets: VITE8_BASELINE_TARGETS },
          }),
          rounds,
        );
        const lusxGleam = await benchGleamAndRolldown(lusxGleamDir, gleamFix.entry, rounds);

        // Sanity: lusx-ts Vite CSS and lusx-ts Rolldown CSS (same baseline targets) must match byte-for-byte.
        assert.equal(
          lusxVite.css.raw,
          lusxRd.css.raw,
          `Expected lusx-ts Vite (${lusxVite.css.raw}B) and Rolldown (${lusxRd.css.raw}B) CSS to match for ${mode}/${count}`,
        );
        // Gleam lusx CSS must also match TS lusx CSS byte-for-byte!
        assert.equal(
          lusxGleam.css.raw,
          lusxVite.css.raw,
          `Expected Gleam lusx (${lusxGleam.css.raw}B) and TS lusx (${lusxVite.css.raw}B) CSS to match for ${mode}/${count}`,
        );

        results.coldBuilds[count][mode] = {
          "tailwind-v4 (no preflight)": twNoPre,
          "tailwind-v4 (+ preflight)": twPre,
          "lusx-ts (vite)": lusxVite,
          "lusx-ts (rolldown)": lusxRd,
          "lusx-gleam (rolldown)": lusxGleam,
        };
      }

      // HMR benchmark on the overridable workload (realistic component app).
      const hmrTwDir = path.join(workRoot, `hmr-tw-${count}`);
      const hmrLusxDir = path.join(workRoot, `hmr-lusx-${count}`);
      const twFix = await generateTailwindFixture(hmrTwDir, { count, mode: "overridable", preflight: false });
      const tsFix = await generateLusxTsFixture(hmrLusxDir, { count, mode: "overridable" });

      results.hmr[count] = {
        "tailwind-v4 (vite)": await benchViteHmr({
          kind: "tailwind",
          dir: hmrTwDir,
          count,
          firstComponentFile: twFix.firstComponentFile,
          tokensFile: twFix.tokensFile,
          rounds,
        }),
        "lusx-ts (vite)": await benchViteHmr({
          kind: "lusx",
          dir: hmrLusxDir,
          count,
          firstComponentFile: tsFix.firstComponentFile,
          tokensFile: tsFix.tokensFile,
          rounds,
        }),
      };
    }

    return results;
  } finally {
    await fs.rm(workRoot, { recursive: true, force: true });
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { values } = parseArgs({
    options: {
      scales: { type: "string", default: "10,100,500" },
      rounds: { type: "string", default: "5" },
    },
  });
  const scales = values.scales.split(",").map((s) => Number.parseInt(s.trim(), 10));
  const rounds = Number.parseInt(values.rounds, 10);
  const res = await runBuildAndSizeBench({ scales, rounds });
  console.log(JSON.stringify(res, null, 2));
}
