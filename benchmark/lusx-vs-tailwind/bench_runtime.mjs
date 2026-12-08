#!/usr/bin/env node
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { performance } from "node:perf_hooks";
import { pathToFileURL } from "node:url";
import { parseArgs } from "node:util";
import { clsx } from "clsx";
import { lusxPlugin } from "lusx-ts/rolldown";
import { rolldown } from "rolldown";
import { createTailwindMerge, getDefaultConfig, twMerge } from "tailwind-merge";
import { componentSpec } from "./fixtures.mjs";

const BENCH_DIR = import.meta.dirname;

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

function buildTwStrings(count) {
  const bases = [];
  const overrides = [];
  for (let i = 0; i < count; i++) {
    const spec = componentSpec(i);
    bases.push(
      [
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
      ].join(" "),
    );
    overrides.push(
      `px-2 py-1 pt-0 rounded-md bg-${spec.hoverBg} text-${spec.darkText} md:p-${spec.pad}`,
    );
  }
  return { bases, overrides };
}

async function compileLusxRuntimeModule(count) {
  const tmpDir = await fs.mkdtemp(path.join(os.tmpdir(), "lusx-rt-bench-"));
  await fs.symlink(path.join(BENCH_DIR, "node_modules"), path.join(tmpDir, "node_modules"), "dir");
  await fs.writeFile(path.join(tmpDir, "package.json"), '{"type":"module"}\n');

  const baseLines = [];
  const overrideLines = [];
  for (let i = 0; i < count; i++) {
    const spec = componentSpec(i);
    baseLines.push(
      `  style([${[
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
        `s.dark([s.bg(${colorToTs(spec.darkBg)})])`,
      ].join(", ")}]),`,
    );
    overrideLines.push(
      `  style([s.px(2), s.py(1), s.pt(0), s.roundedMd, s.bg(${colorToTs(spec.hoverBg)}), s.color(${colorToTs(spec.darkText)}), s.md([s.p(${spec.pad})])]),`,
    );
  }

  const entryPath = path.join(tmpDir, "entry.ts");
  await fs.writeFile(
    entryPath,
    `import { props, style, type Style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";

export const bases: Style[] = [
${baseLines.join("\n")}
];

export const overrides: Style[] = [
${overrideLines.join("\n")}
];

export const unsetPad = style([s.unsetP, s.unsetBg, s.px(2), s.bg(c.emerald600)]);

export function composeOverride(i: number) {
  return props(bases[i], overrides[i]);
}

export function composeDynamic(i: number, w: number) {
  return props(bases[i], overrides[i], style([s.wPx(w)]));
}

export function composeUnset(i: number) {
  return props(bases[i], unsetPad);
}
`,
  );

  const b = await rolldown({
    input: entryPath,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    plugins: [lusxPlugin({ emitCss: false })],
    onwarn() {},
  });
  const { output } = await b.generate({ format: "esm", minify: true });
  await b.close();
  const chunk = output.find((o) => o.type === "chunk");
  const outFile = path.join(tmpDir, "compiled.mjs");
  await fs.writeFile(outFile, chunk.code);
  const mod = await import(pathToFileURL(outFile).href);
  return { mod, cleanup: () => fs.rm(tmpDir, { recursive: true, force: true }) };
}

function runMicrobench(fn, iterations, rounds) {
  // Warmup
  let sink = 0;
  for (let i = 0; i < Math.min(iterations, 5000); i++) {
    sink ^= fn(i);
  }

  const nsPerOp = [];
  const opsPerSec = [];
  for (let r = 0; r < rounds; r++) {
    const start = performance.now();
    for (let i = 0; i < iterations; i++) {
      sink ^= fn(i);
    }
    const elapsedMs = performance.now() - start;
    nsPerOp.push((elapsedMs * 1e6) / iterations);
    opsPerSec.push((iterations * 1000) / elapsedMs);
  }
  if (sink === 0x7fffffff) console.log(sink);
  return {
    nsPerOp: summarize(nsPerOp),
    opsPerSec: summarize(opsPerSec),
  };
}

export async function runRuntimeBench({ rounds = 7, iterations = 50_000 } = {}) {
  const VARIANT_COUNT = 1000; // Exceeds tailwind-merge's default 500-entry LRU cache for cold-cache test.
  const WARM_COUNT = 20; // Fits well inside tailwind-merge's 500-entry LRU cache.
  const tw = buildTwStrings(VARIANT_COUNT);
  const { mod: lusx, cleanup } = await compileLusxRuntimeModule(VARIANT_COUNT);

  try {
    // Sanity / correctness verification before timing.
    const spec0 = componentSpec(0);
    const twMerged0 = twMerge(tw.bases[0], tw.overrides[0]);
    assert.ok(
      twMerged0.includes(`bg-${spec0.hoverBg}`) && !twMerged0.includes(`bg-${spec0.bg}`),
      `twMerge conflict resolution check: ${twMerged0}`,
    );
    const clsx0 = clsx(tw.bases[0], tw.overrides[0]);
    assert.ok(
      clsx0.includes(`bg-${spec0.hoverBg}`) && clsx0.includes(`bg-${spec0.bg}`),
      "clsx baseline does not deduplicate conflicting classes",
    );
    const lusx0 = lusx.composeOverride(0);
    assert.ok(typeof lusx0.className === "string" && lusx0.className.split(" ").length >= 16);
    const lusxDyn0 = lusx.composeDynamic(0, 180);
    assert.ok(Object.values(lusxDyn0.style ?? {}).includes("180px"));

    // Separate fresh twMerge instance for cold-cache benchmark (still with default 500 LRU cache,
    // which naturally thrashes when rotating 1,000 distinct combinations).
    const twMergeCold = createTailwindMerge(getDefaultConfig);
    const twMergeWarm = createTailwindMerge(getDefaultConfig);

    // Pre-warm the 20 warm combinations in twMergeWarm.
    for (let i = 0; i < WARM_COUNT; i++) {
      twMergeWarm(tw.bases[i], tw.overrides[i]);
    }

    const scenarios = {
      overrideWarmCache: {
        description: "Deterministic style override across 20 repeated component variants (fits inside tailwind-merge 500-entry LRU cache)",
        "lusx-ts props(base, override)": runMicrobench(
          (i) => lusx.composeOverride(i % WARM_COUNT).className.length,
          iterations,
          rounds,
        ),
        "tailwind-merge (warm LRU cache)": runMicrobench(
          (i) => twMergeWarm(tw.bases[i % WARM_COUNT], tw.overrides[i % WARM_COUNT]).length,
          iterations,
          rounds,
        ),
        "clsx (no conflict resolution)": runMicrobench(
          (i) => clsx(tw.bases[i % WARM_COUNT], tw.overrides[i % WARM_COUNT]).length,
          iterations,
          rounds,
        ),
      },
      overrideColdCache: {
        description: "Deterministic style override across 1,000 rotating component variants (exceeds tailwind-merge 500-entry LRU cache)",
        "lusx-ts props(base, override)": runMicrobench(
          (i) => lusx.composeOverride(i % VARIANT_COUNT).className.length,
          iterations,
          rounds,
        ),
        "tailwind-merge (cold LRU cache)": runMicrobench(
          (i) => twMergeCold(tw.bases[i % VARIANT_COUNT], tw.overrides[i % VARIANT_COUNT]).length,
          Math.min(iterations, 20_000),
          rounds,
        ),
        "clsx (no conflict resolution)": runMicrobench(
          (i) => clsx(tw.bases[i % VARIANT_COUNT], tw.overrides[i % VARIANT_COUNT]).length,
          iterations,
          rounds,
        ),
      },
      dynamicAndOverrideWarm: {
        description: "Override + dynamic runtime widthPx (lusx var(--x-*) vs twMerge + inline style object, 20 warm variants)",
        "lusx-ts props(base, override, style([s.wPx(w)]))": runMicrobench(
          (i) => {
            const p = lusx.composeDynamic(i % WARM_COUNT, 100 + (i & 63));
            return p.className.length + Object.keys(p.style).length;
          },
          iterations,
          rounds,
        ),
        "tailwind-merge (warm) + inline style": runMicrobench(
          (i) => {
            const idx = i % WARM_COUNT;
            const p = {
              className: twMergeWarm(tw.bases[idx], tw.overrides[idx]),
              style: { width: `${100 + (i & 63)}px` },
            };
            return p.className.length + p.style.width.length;
          },
          iterations,
          rounds,
        ),
        "clsx + inline style (no conflict resolution)": runMicrobench(
          (i) => {
            const idx = i % WARM_COUNT;
            const p = {
              className: clsx(tw.bases[idx], tw.overrides[idx]),
              style: { width: `${100 + (i & 63)}px` },
            };
            return p.className.length + p.style.width.length;
          },
          iterations,
          rounds,
        ),
      },
      dynamicAndOverrideCold: {
        description: "Override + dynamic runtime widthPx across 1,000 rotating variants (cold LRU cache)",
        "lusx-ts props(base, override, style([s.wPx(w)]))": runMicrobench(
          (i) => {
            const p = lusx.composeDynamic(i % VARIANT_COUNT, 100 + (i & 63));
            return p.className.length + Object.keys(p.style).length;
          },
          iterations,
          rounds,
        ),
        "tailwind-merge (cold) + inline style": runMicrobench(
          (i) => {
            const idx = i % VARIANT_COUNT;
            const p = {
              className: twMergeCold(tw.bases[idx], tw.overrides[idx]),
              style: { width: `${100 + (i & 63)}px` },
            };
            return p.className.length + p.style.width.length;
          },
          Math.min(iterations, 20_000),
          rounds,
        ),
      },
      unsetTombstone: {
        description: "Slot unset/replacement (lusx s.unsetP + s.unsetBg + new values vs tailwind-merge replacement)",
        "lusx-ts props(base, unsetStyle)": runMicrobench(
          (i) => lusx.composeUnset(i % WARM_COUNT).className.length,
          iterations,
          rounds,
        ),
      },
    };

    return { rounds, iterations, variantCount: VARIANT_COUNT, warmCount: WARM_COUNT, scenarios };
  } finally {
    await cleanup();
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { values } = parseArgs({
    options: {
      rounds: { type: "string", default: "7" },
      iterations: { type: "string", default: "50000" },
    },
  });
  const res = await runRuntimeBench({
    rounds: Number.parseInt(values.rounds, 10),
    iterations: Number.parseInt(values.iterations, 10),
  });
  console.log(JSON.stringify(res, null, 2));
}
