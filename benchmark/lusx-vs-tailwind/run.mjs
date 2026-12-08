#!/usr/bin/env node
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import fsp from "node:fs/promises";
import { createRequire } from "node:module";
import os from "node:os";
import path from "node:path";
import { parseArgs } from "node:util";
import { runBrowserBench } from "./bench_browser.mjs";
import { runBuildAndSizeBench } from "./bench_build_size.mjs";
import { runRuntimeBench } from "./bench_runtime.mjs";
import { generateCharts } from "./generate_charts.mjs";

const BENCH_DIR = import.meta.dirname;
const REPO_ROOT = path.resolve(BENCH_DIR, "../..");
const DEFAULT_JSON_OUT = path.join(REPO_ROOT, "benchmark/results/lusx_vs_tailwind.json");
const DEFAULT_MD_OUT = path.join(REPO_ROOT, "benchmark/results/lusx_vs_tailwind.md");

function pkgVersion(name) {
  const pkgPath = path.join(BENCH_DIR, "node_modules", name, "package.json");
  if (fs.existsSync(pkgPath)) {
    return JSON.parse(fs.readFileSync(pkgPath, "utf8")).version;
  }
  for (const base of [
    path.join(BENCH_DIR, "package.json"),
    path.join(REPO_ROOT, "packages/lusx-ts/package.json"),
  ]) {
    try {
      let dir = path.dirname(createRequire(base).resolve(name));
      for (let i = 0; i < 6; i++) {
        const candidate = path.join(dir, "package.json");
        if (fs.existsSync(candidate)) {
          const pkg = JSON.parse(fs.readFileSync(candidate, "utf8"));
          if (pkg.name === name) return pkg.version;
        }
        const parent = path.dirname(dir);
        if (parent === dir) break;
        dir = parent;
      }
    } catch {
      // try next
    }
  }
  return "unknown";
}

function safeCmd(cmd, args) {
  try {
    return execFileSync(cmd, args, { cwd: REPO_ROOT, encoding: "utf8" }).trim();
  } catch {
    return "unknown";
  }
}

function fmtBytes(n) {
  if (n < 1024) return `${n} B`;
  return `${(n / 1024).toFixed(2)} kB`;
}

function fmtMs(ms) {
  return `${ms.toFixed(2)} ms`;
}

function fmtRatio(a, b) {
  if (!b) return "-";
  const ratio = a / b;
  return `${ratio.toFixed(2)}x`;
}

function fmtDeltaPct(val, base) {
  if (!base) return "-";
  const pct = ((val - base) / base) * 100;
  return `${pct >= 0 ? "+" : ""}${pct.toFixed(1)}%`;
}

function fmtOps(ops) {
  if (ops >= 1e6) return `${(ops / 1e6).toFixed(2)}M ops/s`;
  if (ops >= 1e3) return `${(ops / 1e3).toFixed(1)}k ops/s`;
  return `${ops.toFixed(0)} ops/s`;
}

function renderMarkdown(report) {
  const { meta, buildAndSize, runtime, browser } = report;
  const lines = [];
  lines.push("# Benchmark: `lusx` / `lusx-ts` vs Tailwind CSS v4.3.5");
  lines.push("");
  lines.push(`- **Timestamp:** ${meta.timestamp}`);
  lines.push(`- **Git Commit:** \`${meta.gitCommit}\``);
  lines.push(`- **Hardware / OS:** ${meta.cpu} (${meta.cpuCores} cores), ${meta.platform} ${meta.arch}`);
  lines.push(`- **Toolchains:** Node ${meta.node}, Gleam ${meta.gleam}`);
  lines.push(
    `- **Packages:** \`tailwindcss@${meta.versions.tailwindcss}\`, \`@tailwindcss/vite@${meta.versions.tailwindVite}\`, \`tailwind-merge@${meta.versions.tailwindMerge}\`, \`clsx@${meta.versions.clsx}\`, \`vite@${meta.versions.vite}\`, \`rolldown@${meta.versions.rolldown}\`, \`lightningcss@${meta.versions.lightningcss}\``,
  );
  lines.push(
    "- **Interactive Report:** [`lusx_vs_tailwind.html`](./lusx_vs_tailwind.html)",
  );
  lines.push("");
  lines.push("![Benchmark Overview](./charts/00_summary_overview.svg)");
  lines.push("");
  lines.push("## Fairness & Methodology");
  lines.push("");
  lines.push(
    "1. **Version parity:** Tailwind CSS is pinned to `4.3.5`, matching the exact upstream theme snapshot (`packages/lusx/spec/upstream/tailwind-v4-theme.css`) used by `lusx`. Both Tailwind Vite and `lusx-ts` Vite run on Vite 8.4.1 with Lightning CSS minification and Vite 8 default targets (`chrome111`, `edge111`, `firefox114`, `safari16.4`, `ios16.4`).",
  );
  lines.push(
    "2. **Preflight isolation:** `lusx` emits atomic utility CSS only (no CSS reset). Tailwind CSS is benchmarked both **without Preflight** (`tailwindcss/theme.css` + `tailwindcss/utilities.css`, strict apples-to-apples) and **with Preflight** (`@import \"tailwindcss\"`, out-of-the-box default).",
  );
  lines.push(
    "3. **Two real-world workload modes:** `static` compares pure static styling (plain class strings vs `lusx-ts` `inlineProps` / Gleam `lusx.inline`, zero JS style runtime); `overridable` compares deterministic style overrides + dynamic width (`tailwind-merge` + inline `style` vs `lusx` `style`/`props`/`apply`).",
  );
  lines.push(
    "4. **Gleam JS caveat:** `lusx-gleam (rolldown)` builds full Gleam `lui/html` `view.Node` trees (so its JS bundle includes `gleam_stdlib` + `lui/html` nodes, whereas TS variants return plain `{ className, style }` objects). CSS bytes are strictly apples-to-apples and verified byte-for-byte identical across `lusx-ts (vite)`, `lusx-ts (rolldown)`, and `lusx-gleam (rolldown)`.",
  );
  lines.push(
    "5. **Computed-style parity gate:** Before browser timing, Playwright Chromium asserts identical `getComputedStyle` across `tailwind-v4 + twMerge`, `lusx-ts (vite)`, and `lusx-gleam (rolldown)` in base, dense-overridden (`px-2 py-1 pt-0 md:px-2 md:py-1 md:pt-0 rounded-md`), and `.dark` states.",
  );
  lines.push("");

  // 1. Artifact Sizes
  lines.push("## 1. Production Artifact Size (CSS + JS + Total)");
  lines.push("");
  lines.push("![Production Artifact Size](./charts/01_artifact_size.svg)");
  lines.push("");
  for (const mode of ["static", "overridable"]) {
    lines.push(`### Mode: \`${mode}\`${mode === "overridable" ? " (deterministic overrides + dynamic width)" : " (zero runtime merge)"}`);
    lines.push("");
    for (const scale of buildAndSize.scales) {
      const group = buildAndSize.coldBuilds[scale][mode];
      const baseTw = group["tailwind-v4 (no preflight)"];
      lines.push(`#### ${scale} Components`);
      lines.push("");
      lines.push("| Contender | CSS Raw | CSS Gzip | CSS Br | JS Raw | JS Gzip | Total Raw | Total Gzip | Total Br | vs TW4 (no preflight) Total Gzip |");
      lines.push("| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |");
      for (const [label, data] of Object.entries(group)) {
        lines.push(
          `| ${label} | ${fmtBytes(data.css.raw)} | ${fmtBytes(data.css.gzip)} | ${fmtBytes(data.css.brotli)} | ${fmtBytes(data.js.raw)} | ${fmtBytes(data.js.gzip)} | ${fmtBytes(data.total.raw)} | ${fmtBytes(data.total.gzip)} | ${fmtBytes(data.total.brotli)} | ${label === "tailwind-v4 (no preflight)" ? "baseline" : fmtDeltaPct(data.total.gzip, baseTw.total.gzip)} |`,
        );
      }
      lines.push("");
    }
  }

  // 2. Cold Build & Dev HMR
  lines.push(`## 2. Build & Dev HMR Performance (Median of ${buildAndSize.rounds} Rounds)`);
  lines.push("");
  lines.push("![Build and HMR Performance](./charts/02_build_and_hmr.svg)");
  lines.push("");
  lines.push("### Cold Production Build Time");
  lines.push("");
  lines.push("| Scale | Mode | TW4 (no preflight) | TW4 (+ preflight) | `lusx-ts` (Vite) | `lusx-ts` (Rolldown) | `lusx-gleam` (`gleam` + Rolldown) |");
  lines.push("| ---: | :--- | ---: | ---: | ---: | ---: | ---: |");
  for (const scale of buildAndSize.scales) {
    for (const mode of ["static", "overridable"]) {
      const g = buildAndSize.coldBuilds[scale][mode];
      const gleam = g["lusx-gleam (rolldown)"];
      lines.push(
        `| ${scale} | \`${mode}\` | ${fmtMs(g["tailwind-v4 (no preflight)"].buildMs.median)} | ${fmtMs(g["tailwind-v4 (+ preflight)"].buildMs.median)} | ${fmtMs(g["lusx-ts (vite)"].buildMs.median)} | ${fmtMs(g["lusx-ts (rolldown)"].buildMs.median)} | ${fmtMs(gleam.totalBuildMs.median)} (${fmtMs(gleam.gleamBuildMs.median)} + ${fmtMs(gleam.rolldownMs.median)}) |`,
      );
    }
  }
  lines.push("");

  lines.push("### Vite 8 Dev HMR Latency (`overridable` Mode)");
  lines.push("");
  lines.push("| Scale | Scenario | Tailwind v4 Notify | Tailwind v4 Full Transform | `lusx-ts` Notify | `lusx-ts` Full Transform | Ratio (`lusx-ts` / TW4) |");
  lines.push("| ---: | :--- | ---: | ---: | ---: | ---: | ---: |");
  for (const scale of buildAndSize.scales) {
    const h = buildAndSize.hmr[scale];
    const twComp = h["tailwind-v4 (vite)"].componentEdit;
    const lxComp = h["lusx-ts (vite)"].componentEdit;
    const twTok = h["tailwind-v4 (vite)"].sharedTokenEdit;
    const lxTok = h["lusx-ts (vite)"].sharedTokenEdit;
    lines.push(
      `| ${scale} | Edit 1 component style | ${fmtMs(twComp.notifyMs.median)} | ${fmtMs(twComp.totalMs.median)} | ${fmtMs(lxComp.notifyMs.median)} | ${fmtMs(lxComp.totalMs.median)} | ${fmtRatio(lxComp.totalMs.median, twComp.totalMs.median)} |`,
    );
    lines.push(
      `| ${scale} | Edit shared folded token (fan-out=${scale}) | ${fmtMs(twTok.notifyMs.median)} | ${fmtMs(twTok.totalMs.median)} | ${fmtMs(lxTok.notifyMs.median)} | ${fmtMs(lxTok.totalMs.median)} | ${fmtRatio(lxTok.totalMs.median, twTok.totalMs.median)} |`,
    );
  }
  lines.push("");
  lines.push(
    "> **Note on shared-token HMR:** In `lusx-ts`, editing a compile-time-folded `tokens.ts` constant invalidates and re-extracts all `N` importing components so their static atomic hashes stay exact. Switching shared theme tokens to CSS custom properties (`colorVar(\"--brand\")` + `s.setColor(...)`) eliminates fan-out re-extraction altogether.",
  );
  lines.push("");

  // 3. Runtime Style Composition
  lines.push(`## 3. Runtime Style Composition Performance (Node ${meta.node}, Median of ${runtime.rounds} Rounds)`);
  lines.push("");
  lines.push("![Runtime Style Composition](./charts/03_runtime_composition.svg)");
  lines.push("");
  lines.push("| Scenario | Implementation | ns / op | Throughput | Deterministic Override? |");
  lines.push("| :--- | :--- | ---: | ---: | :---: |");
  for (const [key, sc] of Object.entries(runtime.scenarios)) {
    for (const [impl, stats] of Object.entries(sc)) {
      if (impl === "description") continue;
      const deterministic = impl.includes("clsx") ? "No" : "Yes";
      lines.push(`| \`${key}\` | ${impl} | ${stats.nsPerOp.median.toFixed(1)} ns | ${fmtOps(stats.opsPerSec.median)} | ${deterministic} |`);
    }
  }
  lines.push("");

  // 4. Browser Rendering & Style Recalc
  lines.push(`## 4. Browser Rendering & Style Recalc (Playwright Chromium, ${browser.rows} Cards / ${browser.rows * 2} Styled Nodes, Median of ${browser.rounds} Rotating Rounds)`);
  lines.push("");
  lines.push("![Browser Rendering and Style Recalc](./charts/04_browser_rendering.svg)");
  lines.push("");
  lines.push(`- **Computed-style parity verified:** \`${browser.computedStyleParityVerified}\` (base, dense override, and \`.dark\` states match bit-for-bit across \`tailwind-v4 + twMerge\`, \`lusx-ts (vite)\`, and \`lusx-gleam (rolldown)\`).`);
  lines.push("");
  lines.push("| Variant | Mount 1k | Override + Resize 1k | Dark Mode Toggle | Clear 1k | JS Heap | DOM `class` Bytes | CSS Style Rules |");
  lines.push("| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |");
  for (const [label, r] of Object.entries(browser.results)) {
    lines.push(
      `| ${label} | ${fmtMs(r.mount1kMs.median)} | ${fmtMs(r.override1kMs.median)} | ${fmtMs(r.darkToggleMs.median)} | ${fmtMs(r.clear1kMs.median)} | ${r.heapUsedMiB.median.toFixed(2)} MiB | ${fmtBytes(r.dom.classBytes)} | ${r.dom.rules} |`,
    );
  }
  lines.push("");
  return lines.join("\n");
}

const { values } = parseArgs({
  options: {
    scales: { type: "string", default: "10,100,500" },
    rounds: { type: "string", default: "5" },
    "runtime-rounds": { type: "string", default: "7" },
    "runtime-iterations": { type: "string", default: "50000" },
    "browser-rows": { type: "string", default: "1000" },
    "browser-rounds": { type: "string", default: "5" },
    out: { type: "string", default: DEFAULT_JSON_OUT },
    "md-out": { type: "string", default: DEFAULT_MD_OUT },
    chromium: { type: "string" },
  },
});

const scales = values.scales.split(",").map((s) => Number.parseInt(s.trim(), 10));
const rounds = Number.parseInt(values.rounds, 10);
const runtimeRounds = Number.parseInt(values["runtime-rounds"], 10);
const runtimeIterations = Number.parseInt(values["runtime-iterations"], 10);
const browserRows = Number.parseInt(values["browser-rows"], 10);
const browserRounds = Number.parseInt(values["browser-rounds"], 10);

console.error(`[bench] Running build, HMR & artifact size benchmarks (scales=${scales.join(",")}, rounds=${rounds})...`);
const buildAndSize = await runBuildAndSizeBench({ scales, rounds });

console.error(`[bench] Running runtime style composition benchmarks (rounds=${runtimeRounds}, iterations=${runtimeIterations})...`);
const runtime = await runRuntimeBench({ rounds: runtimeRounds, iterations: runtimeIterations });

console.error(`[bench] Running Chromium browser benchmarks (rows=${browserRows}, rounds=${browserRounds})...`);
const browser = await runBrowserBench({ rows: browserRows, rounds: browserRounds, chromiumPath: values.chromium });

const cpus = os.cpus();
const report = {
  benchmark: "lusx-vs-tailwind",
  meta: {
    timestamp: new Date().toISOString(),
    gitCommit: safeCmd("git", ["rev-parse", "--short", "HEAD"]),
    node: process.version,
    gleam: safeCmd("gleam", ["--version"]).replace(/^gleam\s+/i, ""),
    platform: os.platform(),
    arch: os.arch(),
    cpu: cpus[0]?.model ?? "unknown",
    cpuCores: cpus.length,
    versions: {
      tailwindcss: pkgVersion("tailwindcss"),
      tailwindVite: pkgVersion("@tailwindcss/vite"),
      tailwindMerge: pkgVersion("tailwind-merge"),
      clsx: pkgVersion("clsx"),
      vite: pkgVersion("vite"),
      rolldown: pkgVersion("rolldown"),
      lightningcss: pkgVersion("lightningcss"),
    },
  },
  buildAndSize,
  runtime,
  browser,
};

await fsp.mkdir(path.dirname(values.out), { recursive: true });
await fsp.writeFile(values.out, JSON.stringify(report, null, 2) + "\n");

const markdown = renderMarkdown(report);
await fsp.mkdir(path.dirname(values["md-out"]), { recursive: true });
await fsp.writeFile(values["md-out"], markdown);

const chartFiles = await generateCharts({
  jsonPath: values.out,
  chartsDir: path.join(path.dirname(values.out), "charts"),
  htmlOut: values.out.endsWith(".json")
    ? `${values.out.slice(0, -5)}.html`
    : `${values.out}.html`,
});

console.log(markdown);
console.error(`[bench] Wrote JSON to ${values.out}`);
console.error(`[bench] Wrote Markdown to ${values["md-out"]}`);
console.error(`[bench] Wrote ${chartFiles.length} chart/report files`);
