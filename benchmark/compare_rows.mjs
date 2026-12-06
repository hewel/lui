#!/usr/bin/env node
import { execFileSync } from "node:child_process"
import * as fs from "node:fs"
import { createRequire } from "node:module"
import * as path from "node:path"
import { parseArgs } from "node:util"
import * as zlib from "node:zlib"

const LUI_ROOT = path.resolve(import.meta.dirname, "..")
const DEFAULT_UI_ROOT = path.resolve(
  process.env.EFFECT_UI_ROOT ??
    process.env.UI_REPO ??
    path.resolve(LUI_ROOT, "../ui")
)
const DEFAULT_CHROMIUM =
  "/home/hewel/.cache/ms-playwright/chromium-1234/chrome-linux64/chrome"
const DEFAULT_OUT = path.join(LUI_ROOT, "benchmark/results/rows.json")
const OUT_DIR = path.join(LUI_ROOT, "benchmark/out")
const BUILD_CONDITIONS = ["production"]

const ALL_VARIANTS = [
  "plain",
  "lazy",
  "component",
  "titled",
  "lui-plain",
  "lui-lazy",
  "lui-component",
  "lui-titled",
  "react-plain",
  "react-component",
  "react-memo",
]

const MEMORY_CHECKPOINTS = ["ready", "1k", "replace", "cycle", "10k"]

const { values: args } = parseArgs({
  options: {
    rounds: { type: "string", default: "5" },
    out: { type: "string", default: DEFAULT_OUT },
    "ui-repo": { type: "string", default: DEFAULT_UI_ROOT },
    "skip-build": { type: "boolean", default: false },
    variants: { type: "string", default: ALL_VARIANTS.join(",") },
    ops: { type: "string" },
    "time-only": { type: "boolean", default: false },
    "memory-only": { type: "boolean", default: false },
    "ssr-only": { type: "boolean", default: false },
    chromium: { type: "string" },
  },
})

const UI_ROOT = path.resolve(args["ui-repo"])
const UI_PKG_ROOT = path.join(UI_ROOT, "packages/ui")
const UI_PKG_NODE_MODULES = path.join(UI_PKG_ROOT, "node_modules")

const uiPkgRequire = createRequire(path.join(UI_PKG_ROOT, "package.json"))
const uiRootRequire = createRequire(path.join(UI_ROOT, "package.json"))
const { build } = uiPkgRequire("esbuild")
const { chromium } = uiRootRequire("playwright")

const rounds = Number(args.rounds)
if (!Number.isInteger(rounds) || rounds < 1) {
  throw new Error("--rounds must be a positive integer, got: " + args.rounds)
}

const variants = args.variants
  .split(",")
  .map((s) => s.trim())
  .filter(Boolean)

for (const v of variants) {
  if (!ALL_VARIANTS.includes(v)) {
    throw new Error(
      "Unknown variant: " + v + ". Valid variants: " + ALL_VARIANTS.join(", ")
    )
  }
}

const isReact = (variant) => variant.startsWith("react-")
const isLui = (variant) => variant.startsWith("lui-")

const only = args["memory-only"]
  ? "memory"
  : args["time-only"]
    ? "time"
    : args["ssr-only"]
      ? "ssr"
      : undefined

const runTime = only === undefined || only === "time"
const runMemory = only === undefined || only === "memory"
const runSsr = only === undefined || only === "ssr"

// 1. Build Gleam JS output unless --skip-build
if (!args["skip-build"] && variants.some(isLui)) {
  execFileSync("gleam", ["build", "--target", "javascript"], {
    cwd: LUI_ROOT,
    stdio: "inherit",
  })
}

// 2. Bundle @effect/ui, React 19, and lui with identical esbuild flags
fs.mkdirSync(OUT_DIR, { recursive: true })

const bundles = {
  effect: {
    name: "effect",
    entry: path.join(UI_PKG_ROOT, "benchmark/rows/entry.ts"),
    out: path.join(OUT_DIR, "rows-effect.bundle.js"),
    nodePaths: [],
  },
  lui: {
    name: "lui",
    entry: path.join(LUI_ROOT, "benchmark/rows/entry.mjs"),
    out: path.join(OUT_DIR, "rows-lui.bundle.js"),
    nodePaths: [],
  },
  react: {
    name: "react",
    entry: path.join(UI_PKG_ROOT, "benchmark/rows/react.mjs"),
    out: path.join(OUT_DIR, "rows-react.bundle.js"),
    nodePaths: [UI_PKG_NODE_MODULES],
  },
}

const bundleOf = (variant) =>
  isLui(variant) ? bundles.lui : isReact(variant) ? bundles.react : bundles.effect

const harnessPath = path.join(UI_PKG_ROOT, "benchmark/rows/harness.ts")
const harnessRedirectPlugin = {
  name: "effect-ui-rows-harness-redirect",
  setup(esbuildPlugin) {
    esbuildPlugin.onResolve({ filter: /benchmark\/rows\/harness\.ts$/ }, () => ({
      path: harnessPath,
    }))
  },
}

const builtBundles = {}
for (const bundle of new Set(variants.map(bundleOf))) {
  await build({
    entryPoints: [bundle.entry],
    bundle: true,
    minify: true,
    format: "iife",
    platform: "browser",
    target: "es2023",
    define: { "process.env.NODE_ENV": '"production"' },
    conditions: BUILD_CONDITIONS,
    nodePaths: bundle.nodePaths,
    plugins: [harnessRedirectPlugin],
    outfile: bundle.out,
    logLevel: "error",
  })
  const raw = fs.readFileSync(bundle.out)
  builtBundles[bundle.name] = {
    path: bundle.out,
    bytes: raw.length,
    gzipBytes: zlib.gzipSync(raw, { level: 9 }).length,
  }
}

// 3. Gather runtime versions & launch Chromium
const safeExec = (cmd, cmdArgs) => {
  try {
    return execFileSync(cmd, cmdArgs, {
      stdio: ["ignore", "pipe", "ignore"],
    })
      .toString()
      .trim()
  } catch {
    return undefined
  }
}

const pkgVersion = (pkg) => {
  try {
    return JSON.parse(
      fs.readFileSync(path.join(UI_PKG_NODE_MODULES, pkg, "package.json"), "utf8")
    ).version
  } catch {
    return undefined
  }
}

const executablePath =
  args.chromium ??
  process.env.CHROMIUM ??
  (fs.existsSync(DEFAULT_CHROMIUM) ? DEFAULT_CHROMIUM : undefined)

const browser = await chromium.launch({
  executablePath,
  headless: true,
  args: ["--js-flags=--expose-gc"],
})

const median = (values) => {
  const sorted = [...values].sort((a, b) => a - b)
  return sorted[Math.floor(sorted.length / 2)]
}

const summarize = (values) => {
  const sorted = [...values].sort((a, b) => a - b)
  return {
    median: sorted[Math.floor(sorted.length / 2)],
    min: sorted[0],
    max: sorted[sorted.length - 1],
    samples: values,
  }
}

const geomean = (values) => {
  const positive = values.filter((v) => v > 0)
  if (positive.length === 0) return 0
  const sumLog = positive.reduce((acc, v) => acc + Math.log(v), 0)
  return Math.exp(sumLog / positive.length)
}

const withPage = async (variant, context, fn) => {
  const page = await browser.newPage()
  const pageErrors = []
  const label = context ? `${variant} (${context})` : variant
  page.on("pageerror", (error) => {
    pageErrors.push(error.message)
    console.error(`page error [${label}]:`, error.message)
  })
  const assertNoPageErrors = () => {
    if (pageErrors.length > 0) {
      throw new Error(
        `Uncaught pageerror in ${label}: ${pageErrors.join("; ")}`
      )
    }
  }
  let result
  try {
    await page.setContent("<!doctype html><html><body></body></html>")
    await page.addScriptTag({ path: bundleOf(variant).out })
    assertNoPageErrors()
    result = await fn(page)
  } finally {
    await page.close()
  }
  assertNoPageErrors()
  return result
}

let ops = []
const rawTiming = {}
const rawMemory = {}
const rawSsrFirst = {}
const rawSsrWarm = {}

try {
  // 4. Timing benchmark (9 ops in rotating round order)
  if (runTime) {
    const allOps = await withPage(variants[0], "probe", (probe) =>
      probe.evaluate(() => window.opNames)
    )
    ops = args.ops
      ? args.ops
          .split(",")
          .map((s) => s.trim())
          .filter(Boolean)
      : allOps

    for (const v of variants) {
      rawTiming[v] = Object.fromEntries(ops.map((op) => [op, []]))
    }

    for (let round = 0; round < rounds; round++) {
      for (let i = 0; i < variants.length; i++) {
        const variant = variants[(i + round) % variants.length]
        for (const op of ops) {
          const big = op === "create10k"
          const ms = await withPage(
            variant,
            `timing round ${round + 1} ${op}`,
            (page) =>
              page.evaluate(
                ([v, o, w, r]) => window.bench(v, o, w, r),
                [variant, op, big ? 1 : 2, big ? 3 : 9]
              )
          )
          rawTiming[variant][op].push(ms)
        }
      }
    }
  }

  // 5. CDP heap memory checkpoints (5 checkpoints in rotating round order)
  if (runMemory) {
    for (const v of variants) {
      rawMemory[v] = Object.fromEntries(MEMORY_CHECKPOINTS.map((k) => [k, []]))
    }

    for (let round = 0; round < rounds; round++) {
      for (let i = 0; i < variants.length; i++) {
        const variant = variants[(i + round) % variants.length]
        await withPage(variant, `memory round ${round + 1}`, async (page) => {
          const cdp = await page.context().newCDPSession(page)
          const heap = async (key) => {
            for (let j = 0; j < 3; j++) {
              await cdp.send("HeapProfiler.collectGarbage")
            }
            const { usedSize } = await cdp.send("Runtime.getHeapUsage")
            rawMemory[variant][key].push(usedSize / 1024 / 1024)
          }
          await page.evaluate((v) => window.memory.mount(v), variant)
          await heap("ready")
          await page.evaluate(() => window.memory.run(1000))
          await heap("1k")
          await page.evaluate(() => window.memory.replace(1000, 5))
          await heap("replace")
          await page.evaluate(() => window.memory.cycle(1000, 5))
          await heap("cycle")
          await page.evaluate(() => window.memory.run(10000))
          await heap("10k")
          await page.evaluate(() => window.memory.close())
        })
      }
    }
  }

  // 6. SSR render, first-hydrate, and warm hydrate (for @effect/ui and lui)
  const ssrVariants = variants.filter((v) => !isReact(v))
  if (runSsr && ssrVariants.length > 0) {
    for (const v of ssrVariants) {
      rawSsrFirst[v] = []
      rawSsrWarm[v] = { render: [], hydrate: [] }
    }

    for (let round = 0; round < rounds; round++) {
      for (let i = 0; i < ssrVariants.length; i++) {
        const variant = ssrVariants[(i + round) % ssrVariants.length]
        await withPage(variant, `ssr round ${round + 1}`, async (page) => {
          const fixture = await page.evaluate(
            (v) => window.renderTable(v),
            variant
          )
          const firstHydrateMs = await withPage(
            variant,
            `ssr first-hydrate round ${round + 1}`,
            (client) =>
              client.evaluate(([v, f]) => window.hydrateTable(v, f), [
                variant,
                fixture,
              ])
          )
          rawSsrFirst[variant].push(firstHydrateMs)

          const runs = []
          for (let j = 0; j < 11; j++) {
            runs.push(await page.evaluate((v) => window.ssr(v), variant))
          }
          rawSsrWarm[variant].render.push(
            median(runs.slice(2).map((run) => run.render))
          )
          rawSsrWarm[variant].hydrate.push(
            median(runs.slice(2).map((run) => run.hydrate))
          )
        })
      }
    }
  }
} finally {
  await browser.close()
}

// 7. Build structured JSON report
const ssrVariants = variants.filter((v) => !isReact(v))

const timingSummary = runTime
  ? {
      ops,
      variants: Object.fromEntries(
        variants.map((v) => {
          const byOp = Object.fromEntries(
            ops.map((op) => [op, summarize(rawTiming[v][op])])
          )
          return [
            v,
            {
              ...byOp,
              geomeanMs: geomean(ops.map((op) => byOp[op].median)),
            },
          ]
        })
      ),
    }
  : null

const perRowBytes = (compVar, plainVar) => {
  if (!rawMemory[compVar] || !rawMemory[plainVar]) return null
  return Math.round(
    ((median(rawMemory[compVar]["10k"]) - median(rawMemory[plainVar]["10k"])) *
      1024 *
      1024) /
      10000
  )
}

const memorySummary = runMemory
  ? {
      checkpoints: MEMORY_CHECKPOINTS,
      variants: Object.fromEntries(
        variants.map((v) => [
          v,
          Object.fromEntries(
            MEMORY_CHECKPOINTS.map((k) => [k, summarize(rawMemory[v][k])])
          ),
        ])
      ),
      perRowComponentBytesAt10k: {
        effect: perRowBytes("component", "plain"),
        lui: perRowBytes("lui-component", "lui-plain"),
        reactComponent: perRowBytes("react-component", "react-plain"),
        reactMemo: perRowBytes("react-memo", "react-plain"),
      },
    }
  : null

const ssrSummary =
  runSsr && ssrVariants.length > 0
    ? {
        variants: Object.fromEntries(
          ssrVariants.map((v) => [
            v,
            {
              render: summarize(rawSsrWarm[v].render),
              firstHydrate: summarize(rawSsrFirst[v]),
              hydrate: summarize(rawSsrWarm[v].hydrate),
            },
          ])
        ),
      }
    : null

const gitCommits = {
  lui: safeExec("git", ["-C", LUI_ROOT, "rev-parse", "HEAD"]),
  effectUi: safeExec("git", ["-C", UI_ROOT, "rev-parse", "HEAD"]),
}

const report = {
  meta: {
    timestamp: new Date().toISOString(),
    rounds,
    node: process.version,
    chromium: browser.version(),
    executablePath: executablePath ?? "playwright",
    gleam: safeExec("gleam", ["--version"]),
    react: pkgVersion("react"),
    reactDom: pkgVersion("react-dom"),
    git: gitCommits,
    build: {
      bundler: "esbuild",
      minify: true,
      format: "iife",
      platform: "browser",
      target: "es2023",
      define: { "process.env.NODE_ENV": '"production"' },
      conditions: BUILD_CONDITIONS,
      gzipLevel: 9,
    },
    variants,
    bundles: builtBundles,
  },
  timing: timingSummary,
  memory: memorySummary,
  ssr: ssrSummary,
}

const outPath = path.resolve(args.out)
fs.mkdirSync(path.dirname(outPath), { recursive: true })
fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + "\n")

// 8. Print crisp Markdown tables
const fmt = (n) => n.toFixed(2)
const fmtRange = (s) => `${fmt(s.median)} (${fmt(s.min)}-${fmt(s.max)})`
const fmtRatio = (num, den) => (den > 0 ? `${(num / den).toFixed(2)}x` : "n/a")

const mdTable = (headers, rows, alignRightFrom = 1) => {
  const widths = headers.map((h, col) =>
    Math.max(h.length, ...rows.map((r) => String(r[col]).length))
  )
  const pad = (val, col) => {
    const s = String(val)
    return col >= alignRightFrom
      ? s.padStart(widths[col])
      : s.padEnd(widths[col])
  }
  const sep = widths.map((w, col) =>
    col >= alignRightFrom ? "-".repeat(Math.max(2, w - 1)) + ":" : "-".repeat(w)
  )
  return [
    "| " + headers.map((h, i) => pad(h, i)).join(" | ") + " |",
    "| " + sep.join(" | ") + " |",
    ...rows.map((r) => "| " + r.map((v, i) => pad(v, i)).join(" | ") + " |"),
  ].join("\n")
}

console.log(`# Rows Benchmark Comparison (${rounds} rounds, median)`)
console.log("")
console.log(
  `- Chromium: \`${report.meta.chromium}\` (\`${report.meta.executablePath}\`)`
)
console.log(`- Node: \`${report.meta.node}\``)
if (report.meta.gleam) console.log(`- Gleam: \`${report.meta.gleam}\``)
console.log(
  `- Git: \`lui\` \`${gitCommits.lui?.slice(0, 12) ?? "unknown"}\` | \`@effect/ui\` \`${gitCommits.effectUi?.slice(0, 12) ?? "unknown"}\` | conditions: \`${BUILD_CONDITIONS.join(",")}\``
)
if (report.meta.react) {
  console.log(
    `- React: \`${report.meta.react}\` / react-dom \`${report.meta.reactDom}\` (production)`
  )
}
console.log(`- JSON written to: \`${outPath}\``)
console.log("")

console.log("## Bundle Sizes (minified IIFE, production)")
console.log("")
console.log(
  mdTable(
    ["Bundle", "Minified (KiB)", "Gzipped (KiB)", "Bytes"],
    Object.entries(builtBundles).map(([name, info]) => [
      name,
      (info.bytes / 1024).toFixed(2),
      (info.gzipBytes / 1024).toFixed(2),
      String(info.bytes),
    ])
  )
)
console.log("")

if (timingSummary) {
  console.log("## Timing (median ms, lower is faster)")
  console.log("")
  const timeRows = ops.map((op) => [
    op,
    ...variants.map((v) => fmt(timingSummary.variants[v][op].median)),
  ])
  timeRows.push([
    "geomean",
    ...variants.map((v) => fmt(timingSummary.variants[v].geomeanMs)),
  ])
  console.log(mdTable(["Op", ...variants], timeRows))
  console.log("")

  const pairs = [
    ["lui-plain / plain", "lui-plain", "plain"],
    ["lui-lazy / lazy", "lui-lazy", "lazy"],
    ["lui-component / component", "lui-component", "component"],
    ["lui-titled / titled", "lui-titled", "titled"],
    ["lui-plain / react-plain", "lui-plain", "react-plain"],
    ["lui-component / react-memo", "lui-component", "react-memo"],
  ].filter(
    ([, a, b]) =>
      timingSummary.variants[a] !== undefined &&
      timingSummary.variants[b] !== undefined
  )

  if (pairs.length > 0) {
    console.log("## Timing Ratios (< 1.00x means lui is faster)")
    console.log("")
    const ratioRows = ops.map((op) => [
      op,
      ...pairs.map(([, a, b]) =>
        fmtRatio(
          timingSummary.variants[a][op].median,
          timingSummary.variants[b][op].median
        )
      ),
    ])
    ratioRows.push([
      "geomean",
      ...pairs.map(([, a, b]) =>
        fmtRatio(
          timingSummary.variants[a].geomeanMs,
          timingSummary.variants[b].geomeanMs
        )
      ),
    ])
    console.log(
      mdTable(["Op", ...pairs.map(([label]) => label)], ratioRows)
    )
    console.log("")
  }
}

if (memorySummary) {
  console.log("## Heap Memory (median MiB after 3x GC, lower is smaller)")
  console.log("")
  const memRows = MEMORY_CHECKPOINTS.map((cp) => [
    cp,
    ...variants.map((v) => fmt(memorySummary.variants[v][cp].median)),
  ])
  console.log(mdTable(["Checkpoint", ...variants], memRows))
  console.log("")

  const overheadRows = [
    ["@effect/ui (component - plain)", memorySummary.perRowComponentBytesAt10k.effect],
    ["lui (lui-component - lui-plain)", memorySummary.perRowComponentBytesAt10k.lui],
    [
      "React (react-component - react-plain)",
      memorySummary.perRowComponentBytesAt10k.reactComponent,
    ],
    [
      "React (react-memo - react-plain)",
      memorySummary.perRowComponentBytesAt10k.reactMemo,
    ],
  ].filter(([, bytes]) => bytes !== null)

  if (overheadRows.length > 0) {
    console.log("## Per-Row Component Memory Overhead at 10k Rows")
    console.log("")
    console.log(
      mdTable(
        ["Comparison", "Bytes / Row"],
        overheadRows.map(([label, bytes]) => [label, String(bytes)])
      )
    )
    console.log("")
  }
}

if (ssrSummary) {
  console.log("## SSR & Hydration (1k rows, median (min-max) ms)")
  console.log("")
  console.log(
    mdTable(
      ["Variant", "render (ms)", "first-hydrate (ms)", "warm hydrate (ms)"],
      ssrVariants.map((v) => [
        v,
        fmtRange(ssrSummary.variants[v].render),
        fmtRange(ssrSummary.variants[v].firstHydrate),
        fmtRange(ssrSummary.variants[v].hydrate),
      ])
    )
  )
  console.log("")

  const ssrPairs = [
    ["lui-plain / plain", "lui-plain", "plain"],
    ["lui-lazy / lazy", "lui-lazy", "lazy"],
    ["lui-component / component", "lui-component", "component"],
    ["lui-titled / titled", "lui-titled", "titled"],
  ].filter(
    ([, a, b]) =>
      ssrSummary.variants[a] !== undefined &&
      ssrSummary.variants[b] !== undefined
  )

  if (ssrPairs.length > 0) {
    console.log("## SSR Ratios (< 1.00x means lui is faster)")
    console.log("")
    console.log(
      mdTable(
        ["Comparison", "render", "first-hydrate", "warm hydrate"],
        ssrPairs.map(([label, a, b]) => [
          label,
          fmtRatio(
            ssrSummary.variants[a].render.median,
            ssrSummary.variants[b].render.median
          ),
          fmtRatio(
            ssrSummary.variants[a].firstHydrate.median,
            ssrSummary.variants[b].firstHydrate.median
          ),
          fmtRatio(
            ssrSummary.variants[a].hydrate.median,
            ssrSummary.variants[b].hydrate.median
          ),
        ])
      )
    )
    console.log("")
  }
}
