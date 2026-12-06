// Unified side-by-side headless-rows benchmark runner: @effect/ui vs lui (Gleam).
//
// Usage:
//   node benchmark/compare_headless.mjs [rows=1000] [rounds=5] [--out <json_path>]
//
// Optional environment overrides:
//   VARIANTS=plain,lui-plain,...   Comma-separated subset of the 16 variants
//   CHROMIUM=/path/to/chrome       Explicit Chromium executable path

import { execFileSync } from "node:child_process"
import * as fs from "node:fs"
import { createRequire } from "node:module"
import * as os from "node:os"
import * as path from "node:path"
import * as zlib from "node:zlib"

const LUI_ROOT = path.resolve(import.meta.dirname, "..")
const EFFECT_UI_ROOT = path.resolve(
  process.env.EFFECT_UI_ROOT ??
    process.env.UI_REPO ??
    path.resolve(LUI_ROOT, "../ui")
)
const EFFECT_UI_ENTRY = path.join(
  EFFECT_UI_ROOT,
  "packages/ui/benchmark/headless-rows/entry.ts"
)
const LUI_ENTRY = path.join(LUI_ROOT, "benchmark/headless-rows/entry.mjs")
const LUI_COMPILED_BENCH = path.join(
  LUI_ROOT,
  "build/dev/javascript/lui/lui/bench/headless_rows_bench.mjs"
)
const DEFAULT_OUT = path.join(LUI_ROOT, "benchmark/results/headless.json")
const DEFAULT_CHROMIUM =
  "/home/hewel/.cache/ms-playwright/chromium-1234/chrome-linux64/chrome"

const uiPkgRequire = createRequire(
  path.join(EFFECT_UI_ROOT, "packages/ui/package.json")
)
const uiRootRequire = createRequire(path.join(EFFECT_UI_ROOT, "package.json"))

const loadUiDep = (pkg) => {
  try {
    return uiPkgRequire(pkg)
  } catch {
    return uiRootRequire(pkg)
  }
}

const { build } = loadUiDep("esbuild")
const { chromium } = loadUiDep("playwright")

// -- CLI argument parsing ------------------------------------------------------------------------

const parseArgs = (argv) => {
  const positionals = []
  let outPath = DEFAULT_OUT

  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i]
    if (arg === "--out") {
      if (i + 1 >= argv.length) {
        throw new Error("--out requires a file path argument")
      }
      outPath = path.resolve(argv[++i])
    } else if (arg.startsWith("--out=")) {
      outPath = path.resolve(arg.slice("--out=".length))
    } else if (arg.startsWith("-")) {
      throw new Error("Unknown flag: " + arg)
    } else {
      positionals.push(arg)
    }
  }

  const rows = positionals[0] !== undefined ? Number(positionals[0]) : 1000
  const rounds = positionals[1] !== undefined ? Number(positionals[1]) : 5
  if (!Number.isInteger(rows) || rows <= 0) {
    throw new Error("Invalid rows count: " + positionals[0])
  }
  if (!Number.isInteger(rounds) || rounds <= 0) {
    throw new Error("Invalid rounds count: " + positionals[1])
  }
  return { rows, rounds, outPath }
}

const { rows, rounds, outPath } = parseArgs(process.argv.slice(2))

// -- Variant definitions -------------------------------------------------------------------------

const BASE_VARIANTS = [
  "plain",
  "normal",
  "headless",
  "wrapped",
  "owner-headless",
  "owner-wrapped",
  "owner-boundary",
  "owner-readers"
]

const METRICS = [
  "mount",
  "hydrate",
  "toggle",
  "reverse",
  "click",
  "touch",
  "open"
]

const ALL_SPECS = [
  ...BASE_VARIANTS.map((base) => ({
    name: base,
    base,
    framework: "@effect/ui",
    bundle: "effect"
  })),
  ...BASE_VARIANTS.map((base) => ({
    name: "lui-" + base,
    base,
    framework: "lui",
    bundle: "lui"
  }))
]

const specByName = new Map(ALL_SPECS.map((s) => [s.name, s]))

const selectedSpecs = process.env.VARIANTS
  ? process.env.VARIANTS.split(",")
      .map((s) => s.trim())
      .filter(Boolean)
      .map((name) => {
        const spec = specByName.get(name)
        if (!spec) throw new Error("Unknown variant in VARIANTS: " + name)
        return spec
      })
  : ALL_SPECS

// -- Bundle both frameworks with identical esbuild settings --------------------------------------

if (!fs.existsSync(LUI_COMPILED_BENCH)) {
  throw new Error(
    "Missing compiled Gleam benchmark module at " +
      LUI_COMPILED_BENCH +
      ". Run `gleam build` in " +
      LUI_ROOT +
      " first."
  )
}

const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "lui-headless-compare-"))
const effectBundlePath = path.join(tmpDir, "effect-ui.headless-rows.bundle.js")
const luiBundlePath = path.join(tmpDir, "lui.headless-rows.bundle.js")

const BUILD_CONDITIONS = ["production"]

const commonEsbuildOptions = {
  bundle: true,
  minify: true,
  format: "iife",
  platform: "browser",
  target: "es2023",
  define: { "process.env.NODE_ENV": "\"production\"" },
  conditions: BUILD_CONDITIONS,
  logLevel: "error"
}

const getGitSha = (cwd) => {
  try {
    return execFileSync("git", ["-C", cwd, "rev-parse", "HEAD"], {
      stdio: ["ignore", "pipe", "ignore"],
      encoding: "utf8"
    }).trim()
  } catch {
    return null
  }
}

const gitCommits = {
  lui: getGitSha(LUI_ROOT),
  effectUi: getGitSha(EFFECT_UI_ROOT)
}

const bundleSizeInfo = (filePath, entry) => {
  const buf = fs.readFileSync(filePath)
  const gz = zlib.gzipSync(buf, { level: 9 })
  return {
    entry,
    bytes: buf.length,
    gzipBytes: gz.length
  }
}

const summarizeValues = (values) => {
  const sorted = [...values].sort((a, b) => a - b)
  return {
    median: sorted[Math.floor(sorted.length / 2)],
    min: sorted[0],
    max: sorted[sorted.length - 1]
  }
}

const fmtMs = (stat) =>
  stat ? `${stat.median.toFixed(2)} (${stat.min.toFixed(2)}-${stat.max.toFixed(2)})` : "—"

const fmtKb = (bytes) => (bytes / 1024).toFixed(1) + " KB"

try {
  await build({
    ...commonEsbuildOptions,
    entryPoints: [EFFECT_UI_ENTRY],
    absWorkingDir: EFFECT_UI_ROOT,
    outfile: effectBundlePath
  })

  await build({
    ...commonEsbuildOptions,
    entryPoints: [LUI_ENTRY],
    absWorkingDir: LUI_ROOT,
    outfile: luiBundlePath
  })

  const bundles = {
    "@effect/ui": bundleSizeInfo(effectBundlePath, EFFECT_UI_ENTRY),
    lui: bundleSizeInfo(luiBundlePath, LUI_ENTRY)
  }

  // -- Run rotating rounds in Chromium -----------------------------------------------------------

  const executablePath =
    process.env.CHROMIUM ??
    (fs.existsSync(DEFAULT_CHROMIUM) ? DEFAULT_CHROMIUM : undefined)

  const browser = await chromium.launch({ executablePath, headless: true })
  const chromiumVersion = browser.version()

  console.log(
    `chromium ${chromiumVersion} (${executablePath ?? "playwright"}), node ${process.version}`
  )
  console.log(
    `git: lui ${gitCommits.lui?.slice(0, 12) ?? "unknown"} | @effect/ui ${gitCommits.effectUi?.slice(0, 12) ?? "unknown"} | conditions: ${BUILD_CONDITIONS.join(",")}`
  )
  console.log(
    `bundles: @effect/ui ${fmtKb(bundles["@effect/ui"].bytes)} (${fmtKb(bundles["@effect/ui"].gzipBytes)} gzip) | ` +
      `lui ${fmtKb(bundles.lui.bytes)} (${fmtKb(bundles.lui.gzipBytes)} gzip)`
  )
  console.log(
    `running ${selectedSpecs.length} variants x ${rounds} rounds (${rows} rows, warmup 5 + measured 21)...`
  )

  const rawRounds = Object.fromEntries(selectedSpecs.map((s) => [s.name, []]))

  try {
    for (let round = 0; round < rounds; round++) {
      for (let i = 0; i < selectedSpecs.length; i++) {
        const spec = selectedSpecs[(i + round) % selectedSpecs.length]
        const page = await browser.newPage()
        const pageErrors = []
        page.on("pageerror", (error) => {
          pageErrors.push(error.message)
          console.error(`page error [${spec.name} round ${round + 1}]:`, error.message)
        })
        await page.setContent("<!doctype html><html><body></body></html>")
        await page.addScriptTag({
          path: spec.bundle === "effect" ? effectBundlePath : luiBundlePath
        })
        const result = await page.evaluate(
          ([n, c]) => window.bench(n, c),
          [spec.name, rows]
        )
        await page.close()
        if (pageErrors.length > 0) {
          throw new Error(
            `Uncaught pageerror in ${spec.name}: ${pageErrors.join("; ")}`
          )
        }
        rawRounds[spec.name].push(result)
      }
    }
  } finally {
    await browser.close()
  }

  // -- Aggregate statistics ----------------------------------------------------------------------

  const summary = {}
  for (const spec of selectedSpecs) {
    const entries = rawRounds[spec.name]
    const metrics = {}
    for (const metric of METRICS) {
      const vals = entries
        .map((r) => r[metric])
        .filter((v) => v !== undefined && v !== null)
      if (vals.length > 0) {
        metrics[metric] = summarizeValues(vals)
      }
    }
    summary[spec.name] = {
      framework: spec.framework,
      base: spec.base,
      metrics,
      maxMountHops: Math.max(...entries.map((r) => r.mountHops)),
      maxUpdateHops: Math.max(...entries.map((r) => r.updateHops))
    }
  }

  const comparison = {}
  for (const base of BASE_VARIANTS) {
    const effectSummary = summary[base]
    const luiSummary = summary["lui-" + base]
    if (!effectSummary || !luiSummary) continue
    const perMetric = {}
    for (const metric of METRICS) {
      const e = effectSummary.metrics[metric]
      const l = luiSummary.metrics[metric]
      if (e && l) {
        const bothPositive = e.median > 0 && l.median > 0
        perMetric[metric] = {
          effectUiMs: e.median,
          luiMs: l.median,
          speedupLuiVsEffectUi: bothPositive ? e.median / l.median : null,
          ratioLuiToEffectUi: bothPositive ? l.median / e.median : null
        }
      }
    }
    comparison[base] = perMetric
  }

  const payload = {
    benchmark: "headless-rows",
    timestamp: new Date().toISOString(),
    environment: {
      chromium: chromiumVersion,
      executablePath: executablePath ?? "playwright",
      node: process.version,
      platform: process.platform,
      arch: process.arch,
      git: gitCommits
    },
    build: {
      bundler: "esbuild",
      minify: commonEsbuildOptions.minify,
      format: commonEsbuildOptions.format,
      platform: commonEsbuildOptions.platform,
      target: commonEsbuildOptions.target,
      define: commonEsbuildOptions.define,
      conditions: BUILD_CONDITIONS
    },
    config: {
      rows,
      rounds,
      warmupRepeats: 5,
      measuredRepeats: 21,
      variants: selectedSpecs.map((s) => s.name)
    },
    bundles,
    summary,
    comparison,
    rounds: rawRounds
  }

  fs.mkdirSync(path.dirname(outPath), { recursive: true })
  fs.writeFileSync(outPath, JSON.stringify(payload, null, 2) + "\n", "utf8")

  // -- Print crisp Markdown comparison tables ----------------------------------------------------

  console.log("")
  console.log(
    `### Headless Rows Benchmark (${rows} rows, ${rounds} rounds, median (min-max) ms)`
  )
  console.log("")
  console.log(
    "| Variant | Framework | mount | hydrate | toggle | reverse | click | touch | open | hops (m/u) |"
  )
  console.log(
    "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"
  )

  const orderedForTable = []
  for (const base of BASE_VARIANTS) {
    if (summary[base]) orderedForTable.push(base)
    if (summary["lui-" + base]) orderedForTable.push("lui-" + base)
  }

  for (const name of orderedForTable) {
    const s = summary[name]
    const cols = METRICS.map((m) => fmtMs(s.metrics[m]))
    console.log(
      `| \`${name}\` | ${s.framework} | ${cols.join(" | ")} | ${s.maxMountHops}/${s.maxUpdateHops} |`
    )
  }

  const comparedBases = Object.keys(comparison)
  if (comparedBases.length > 0) {
    console.log("")
    console.log(
      "### Speedup Summary (`@effect/ui` median / `lui` median — >1.00x = `lui` faster)"
    )
    console.log("")
    console.log(
      "| Variant | mount | hydrate | toggle | reverse | click | touch | open |"
    )
    console.log("| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for (const base of comparedBases) {
      const c = comparison[base]
      const cols = METRICS.map((m) => {
        const entry = c[m]
        if (!entry || entry.speedupLuiVsEffectUi === null) return "—"
        return `${entry.speedupLuiVsEffectUi.toFixed(2)}x`
      })
      console.log(`| \`${base}\` | ${cols.join(" | ")} |`)
    }
  }

  console.log("")
  console.log(`Saved JSON results to ${outPath}`)
} finally {
  fs.rmSync(tmpDir, { recursive: true, force: true })
}
