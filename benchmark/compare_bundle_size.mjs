import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import * as fs from "node:fs"
import { tmpdir } from "node:os"
import * as path from "node:path"
import { pathToFileURL } from "node:url"
import { parseArgs } from "node:util"
import { gzipSync } from "node:zlib"
import { rolldown, VERSION as rolldownVersion } from "rolldown"

const luiRoot = path.resolve(import.meta.dirname, "..")
const defaultUiRepo = path.resolve(
  process.env.EFFECT_UI_ROOT ??
    process.env.UI_REPO ??
    path.resolve(luiRoot, "../ui")
)
const defaultOut = path.join(luiRoot, "benchmark/results/bundle_size.json")
const distDir = path.join(luiRoot, "dist")
const buildConditions = ["production"]

const {
  values: { app: onlyApps, out: outPath, "ui-repo": uiRepoArg }
} = parseArgs({
  options: {
    app: { type: "string", multiple: true },
    out: { type: "string", default: defaultOut },
    "ui-repo": { type: "string", default: defaultUiRepo }
  }
})

const uiRepo = path.resolve(uiRepoArg)
const uiNodeModules = path.join(uiRepo, "node_modules")
const uiRunScript = path.join(
  uiRepo,
  "packages/ui/benchmark/bundle-size/run.mjs"
)
const uiPackageDir = path.join(uiRepo, "packages/ui")

function resolvePackageEntry(nodeModulesDir, pkgName) {
  const pkgDir = path.join(nodeModulesDir, pkgName)
  const pkgJsonPath = path.join(pkgDir, "package.json")
  assert.ok(
    fs.existsSync(pkgJsonPath),
    `Missing ${pkgName} at ${pkgDir}. Ensure dependencies are installed in ${uiRepo}.`
  )
  const pkg = JSON.parse(fs.readFileSync(pkgJsonPath, "utf8"))
  let entry = pkg.module ?? pkg.main ?? "index.js"
  if (typeof pkg.exports === "string") {
    entry = pkg.exports
  } else if (pkg.exports && typeof pkg.exports === "object") {
    const dot = pkg.exports["."] ?? pkg.exports
    if (typeof dot === "string") {
      entry = dot
    } else if (dot && typeof dot === "object") {
      const candidate = dot.import ?? dot.default ?? dot.node
      if (typeof candidate === "string") {
        entry = candidate
      } else if (candidate && typeof candidate === "object") {
        entry = candidate.default ?? candidate.import ?? entry
      }
    }
  }
  return pathToFileURL(path.resolve(pkgDir, entry)).href
}

process.env.NODE_ENV = "production"

const [{ build, version: viteVersion }, happyDomMod] = await Promise.all([
  import(resolvePackageEntry(uiNodeModules, "vite")),
  import(resolvePackageEntry(uiNodeModules, "happy-dom"))
])

const Window = happyDomMod.Window ?? happyDomMod.default?.Window
assert.ok(Window, "Could not load Window export from happy-dom")

const target = "es2023"
const origin = "http://localhost:8080"

async function inWindow(run, settings) {
  const window = new Window({
    url: origin + "/",
    settings: {
      enableJavaScriptEvaluation: true,
      suppressInsecureJavaScriptEnvironmentWarning: true,
      ...settings
    }
  })
  try {
    await run(window, window.document)
  } finally {
    await window.happyDOM.close()
  }
}

async function evaluate(window, chunks) {
  assert.equal(chunks.length, 1, "expected one JavaScript chunk")
  window.eval(chunks[0].code)
  await window.happyDOM.waitUntilComplete()
}

async function checkCounter(chunks) {
  await inWindow(async (window, document) => {
    document.body.innerHTML = "<div id=\"app\"></div>"
    await evaluate(window, chunks)
    const count = () => document.querySelector("#app span")?.textContent
    assert.equal(count(), "0", "counter did not mount")
    const increment = [...document.querySelectorAll("button")].find((button) =>
      button.textContent === "+"
    )
    assert.ok(increment, "missing increment button")
    increment.click()
    await window.happyDOM.waitUntilComplete()
    assert.equal(count(), "1", "counter did not increment")
  })
}

async function checkFeatures(chunks) {
  await inWindow(async (window, document) => {
    document.body.innerHTML = "<div id=\"app\"></div>"
    await evaluate(window, chunks)
    const app = document.getElementById("app")
    assert.equal(
      app.textContent,
      "badgebreak0",
      "the app did not show the Layer's child in its slot"
    )
    document.querySelector("#app button").click()
    await window.happyDOM.waitUntilComplete()
    assert.equal(
      app.textContent,
      "badgedown1",
      "the app did not show the fallback and hear of the failure"
    )
  })
}

async function checkRouting(chunks, entry) {
  const directory = fs.mkdtempSync(
    path.join(tmpdir(), "lui-bundle-size-routing-")
  )
  try {
    for (const chunk of chunks) {
      const file = path.join(directory, chunk.fileName)
      fs.mkdirSync(path.dirname(file), { recursive: true })
      // happy-dom compiles modules as scripts, where `import.meta` is a syntax error.
      fs.writeFileSync(
        file,
        chunk.code.replaceAll(
          "import.meta",
          `({ url: ${JSON.stringify(origin + "/" + chunk.fileName)} })`
        )
      )
    }
    await inWindow(async (window, document) => {
      document.body.innerHTML = "<div id=\"root\"></div>"
      const script = document.createElement("script")
      script.type = "module"
      script.src = origin + "/" + entry
      document.body.appendChild(script)
      await window.happyDOM.waitUntilComplete()
      const heading = () => document.querySelector("#root h1")?.textContent
      assert.equal(
        heading(),
        "Welcome Home",
        "routing did not mount the home page"
      )
      assert.equal(document.title, "Routing", "routing did not set the title")
      const link = (name) =>
        [...document.querySelectorAll("#root nav a")].find((a) =>
          a.textContent === name
        )
      link("Nested").click()
      await window.happyDOM.waitUntilComplete()
      assert.equal(
        window.location.pathname,
        "/nested/route/is/very/nested",
        "routing did not navigate"
      )
      assert.equal(
        heading(),
        "Very Nested Route!",
        "routing did not render the nested page"
      )
      assert.equal(
        document.title,
        "Nested | Routing",
        "routing did not update the title"
      )
    }, { fetch: { virtualServers: [{ url: origin, directory }] } })
  } finally {
    fs.rmSync(directory, { recursive: true, force: true })
  }
}

async function bundleLuiVite(input, check) {
  const { output } = await build({
    configFile: false,
    root: luiRoot,
    publicDir: false,
    mode: "production",
    logLevel: "warn",
    build: {
      target,
      write: false,
      rolldownOptions: { input, output: { format: "es" } }
    }
  })
  const chunks = output.filter((file) => file.type === "chunk")
  assert.equal(chunks.length, output.length, "expected JavaScript chunks only")
  const entryChunk = chunks.find((chunk) => chunk.isEntry)
  assert.ok(entryChunk, "missing entry chunk")
  await check(chunks, entryChunk.fileName)
  return {
    chunks: chunks.length,
    raw: chunks.reduce((sum, chunk) => sum + Buffer.byteLength(chunk.code), 0),
    gzip: chunks.reduce(
      (sum, chunk) => sum + gzipSync(chunk.code, { level: 9 }).length,
      0
    ),
    verified: true
  }
}

async function bundleLuiRolldown(input, check) {
  const bundle = await rolldown({
    input,
    platform: "browser",
    treeshake: true,
    transform: {
      target,
      define: { "process.env.NODE_ENV": '"production"' }
    },
    resolve: {
      conditionNames: [...buildConditions, "browser", "import", "default"]
    }
  })
  try {
    const { output } = await bundle.generate({
      format: "es",
      minify: true
    })
    const chunks = output.filter((file) => file.type === "chunk")
    assert.equal(chunks.length, output.length, "expected JavaScript chunks only")
    const entryChunk = chunks.find((chunk) => chunk.isEntry)
    assert.ok(entryChunk, "missing entry chunk")
    await check(chunks, entryChunk.fileName)
    return {
      chunks: chunks.length,
      raw: chunks.reduce((sum, chunk) => sum + Buffer.byteLength(chunk.code), 0),
      gzip: chunks.reduce(
        (sum, chunk) => sum + gzipSync(chunk.code, { level: 9 }).length,
        0
      ),
      verified: true
    }
  } finally {
    await bundle.close()
  }
}

function measureDistDirectory(dir) {
  if (!fs.existsSync(dir)) return null
  const files = []
  const walk = (current) => {
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const full = path.join(current, entry.name)
      if (entry.isDirectory()) {
        walk(full)
      } else if (entry.isFile()) {
        const rel = path.relative(dir, full).split(path.sep).join("/")
        const buf = fs.readFileSync(full)
        files.push({
          file: rel,
          raw: buf.length,
          gzip: gzipSync(buf, { level: 9 }).length
        })
      }
    }
  }
  walk(dir)
  files.sort((a, b) => {
    const aIsChunk = a.file.startsWith("chunks/")
    const bIsChunk = b.file.startsWith("chunks/")
    if (aIsChunk !== bIsChunk) return aIsChunk ? 1 : -1
    if (a.file === "lui.min.js") return 1
    if (b.file === "lui.min.js") return -1
    return a.file.localeCompare(b.file)
  })
  const minifiedSingle = files.find((f) => f.file === "lui.min.js") ?? null
  const multiEntry = files.filter((f) => f.file !== "lui.min.js")
  return {
    dir,
    files,
    minifiedSingleFile: minifiedSingle,
    multiEntryTotal: {
      files: multiEntry.length,
      raw: multiEntry.reduce((sum, f) => sum + f.raw, 0),
      gzip: multiEntry.reduce((sum, f) => sum + f.gzip, 0)
    },
    total: {
      files: files.length,
      raw: files.reduce((sum, f) => sum + f.raw, 0),
      gzip: files.reduce((sum, f) => sum + f.gzip, 0)
    }
  }
}

function measureEffectUi(appNames) {
  assert.ok(
    fs.existsSync(uiRunScript),
    `Missing @effect/ui benchmark runner at ${uiRunScript}`
  )
  const tempDir = fs.mkdtempSync(path.join(tmpdir(), "lui-compare-effect-ui-"))
  const tmpJson = path.join(tempDir, "effect-ui.json")
  try {
    execFileSync(
      process.execPath,
      [
        uiRunScript,
        ...appNames.flatMap((name) => ["--app", name]),
        "--json",
        tmpJson
      ],
      {
        cwd: uiPackageDir,
        stdio: ["ignore", "pipe", "inherit"]
      }
    )
    return JSON.parse(fs.readFileSync(tmpJson, "utf8"))
  } finally {
    fs.rmSync(tempDir, { recursive: true, force: true })
  }
}

function getGleamVersion() {
  try {
    return execFileSync("gleam", ["--version"], {
      cwd: luiRoot,
      encoding: "utf8"
    }).trim()
  } catch {
    return "unknown"
  }
}

function getGitSha(cwd) {
  try {
    return execFileSync("git", ["-C", cwd, "rev-parse", "HEAD"], {
      stdio: ["ignore", "pipe", "ignore"],
      encoding: "utf8"
    }).trim()
  } catch {
    return null
  }
}

const allApps = [
  {
    name: "counter",
    compiled: path.join(
      luiRoot,
      "build/dev/javascript/lui/lui/bench/counter_app.mjs"
    ),
    input: path.join(luiRoot, "benchmark/bundle-size/counter.mjs"),
    check: checkCounter
  },
  {
    name: "features",
    compiled: path.join(
      luiRoot,
      "build/dev/javascript/lui/lui/bench/features_app.mjs"
    ),
    input: path.join(luiRoot, "benchmark/bundle-size/features.mjs"),
    check: checkFeatures
  },
  {
    name: "routing",
    compiled: path.join(
      luiRoot,
      "build/dev/javascript/lui/lui/bench/routing_app.mjs"
    ),
    input: path.join(luiRoot, "benchmark/bundle-size/routing.mjs"),
    check: checkRouting
  }
]

const selectedApps = allApps.filter(
  (app) => onlyApps === undefined || onlyApps.includes(app.name)
)
for (const name of onlyApps ?? []) {
  assert.ok(
    selectedApps.some((app) => app.name === name),
    `unknown app: ${name}`
  )
}

for (const app of selectedApps) {
  assert.ok(
    fs.existsSync(app.compiled),
    `Missing compiled Gleam module ${app.compiled}. Run \`gleam build\` first.`
  )
  assert.ok(fs.existsSync(app.input), `Missing benchmark entry ${app.input}`)
}

const luiViteResults = new Map()
const luiRolldownResults = new Map()
for (const app of selectedApps) {
  luiViteResults.set(app.name, await bundleLuiVite(app.input, app.check))
  luiRolldownResults.set(app.name, await bundleLuiRolldown(app.input, app.check))
}

const distReport = measureDistDirectory(distDir)

const effectUiRun = measureEffectUi(selectedApps.map((app) => app.name))
const effectUiByName = new Map(
  effectUiRun.apps.map((entry) => [entry.name, entry])
)

const computeDelta = (lhs, rhs) => ({
  rawBytes: lhs.raw - rhs.raw,
  gzipBytes: lhs.gzip - rhs.gzip,
  rawRatio: Number((lhs.raw / rhs.raw).toFixed(3)),
  gzipRatio: Number((lhs.gzip / rhs.gzip).toFixed(3)),
  gzipSavedPct: Number((((rhs.gzip - lhs.gzip) / rhs.gzip) * 100).toFixed(1))
})

const compared = selectedApps.map((app) => {
  const lui = luiViteResults.get(app.name)
  const luiRolldown = luiRolldownResults.get(app.name)
  const effectEntry = effectUiByName.get(app.name)
  assert.ok(effectEntry, `Missing @effect/ui result for app: ${app.name}`)
  const effectUi = {
    chunks: effectEntry.chunks,
    raw: effectEntry.raw,
    gzip: effectEntry.gzip,
    addedGzip: effectEntry.addedGzip,
    verified: true
  }
  return {
    name: app.name,
    lui,
    luiRolldown,
    effectUi,
    delta: computeDelta(lui, effectUi),
    rolldownVsEffectUi: computeDelta(luiRolldown, effectUi),
    rolldownVsVite: computeDelta(luiRolldown, lui)
  }
})

const gitCommits = {
  lui: getGitSha(luiRoot),
  effectUi: getGitSha(uiRepo)
}

const reportData = {
  timestamp: new Date().toISOString(),
  environment: {
    vite: viteVersion,
    rolldown: rolldownVersion,
    effect: effectUiRun.effect,
    gleam: getGleamVersion(),
    node: process.version,
    target,
    format: "es",
    gzipLevel: 9,
    conditions: buildConditions,
    git: gitCommits
  },
  effectBaselineGzip: effectUiRun.baselineGzip,
  apps: compared,
  dist: distReport
}

const resolvedOut = path.resolve(outPath)
fs.mkdirSync(path.dirname(resolvedOut), { recursive: true })
fs.writeFileSync(resolvedOut, JSON.stringify(reportData, null, 2) + "\n")

const fmtInt = (n) => n.toLocaleString("en-US")
const fmtSigned = (n) => (n > 0 ? `+${fmtInt(n)}` : fmtInt(n))
const fmtPct = (pct) => (pct >= 0 ? `-${pct.toFixed(1)}%` : `+${Math.abs(pct).toFixed(1)}%`)

const renderTable = (tableHeaders, tableRows) =>
  [
    tableHeaders,
    tableHeaders.map((_, idx) => (idx === 0 ? "---" : "---:")),
    ...tableRows
  ].map((cells) => "| " + cells.join(" | ") + " |")

const headers = [
  "App",
  "lui Chunks",
  "lui Raw (B)",
  "lui Gzip (B)",
  "@effect/ui Chunks",
  "@effect/ui Raw (B)",
  "@effect/ui Gzip (B)",
  "@effect/ui Added Gzip (B)",
  "Gzip Δ (lui - @effect/ui)",
  "Gzip vs @effect/ui"
]

const rows = compared.map(({ name, lui, effectUi, delta }) => [
  name,
  String(lui.chunks),
  fmtInt(lui.raw),
  fmtInt(lui.gzip),
  String(effectUi.chunks),
  fmtInt(effectUi.raw),
  fmtInt(effectUi.gzip),
  fmtInt(effectUi.addedGzip),
  fmtSigned(delta.gzipBytes),
  `${(delta.gzipRatio * 100).toFixed(1)}% (${fmtPct(delta.gzipSavedPct)})`
])

const rolldownHeaders = [
  "App",
  "Chunks",
  "Rolldown Raw (B)",
  "Rolldown Gzip (B)",
  "vs Vite Raw Δ (B)",
  "vs Vite Gzip Δ (B)",
  "Gzip vs @effect/ui"
]

const rolldownRows = compared.map(
  ({ name, luiRolldown, rolldownVsVite, rolldownVsEffectUi }) => [
    name,
    String(luiRolldown.chunks),
    fmtInt(luiRolldown.raw),
    fmtInt(luiRolldown.gzip),
    fmtSigned(rolldownVsVite.rawBytes),
    fmtSigned(rolldownVsVite.gzipBytes),
    `${(rolldownVsEffectUi.gzipRatio * 100).toFixed(1)}% (${fmtPct(rolldownVsEffectUi.gzipSavedPct)})`
  ]
)

const markdownLines = [
  "### Bundle size comparison (`lui` vs `@effect/ui` — Vite 8 / Rolldown + Oxc)",
  "",
  `Vite ${viteVersion}/Rolldown, production, default Oxc minification, ${target}, ES modules, gzip level 9 per chunk. ${reportData.environment.gleam}, effect ${effectUiRun.effect}, Node ${process.version}.`,
  `Git: \`lui\` \`${gitCommits.lui?.slice(0, 12) ?? "unknown"}\`, \`@effect/ui\` \`${gitCommits.effectUi?.slice(0, 12) ?? "unknown"}\`. \`@effect/ui\` effect-only baseline: ${fmtInt(effectUiRun.baselineGzip)} B gzip. Every bundle passed identical \`happy-dom\` DOM assertions.`,
  "",
  ...renderTable(headers, rows),
  "",
  `### Direct Rolldown bundling (\`rolldown ${rolldownVersion}\`, \`minify: true\`, \`treeshake: true\`, \`${target}\`, \`happy-dom\` verified)`,
  "",
  ...renderTable(rolldownHeaders, rolldownRows)
]

if (distReport) {
  const distHeaders = ["File (`dist/`)", "Raw (B)", "Gzip (B)"]
  const distRows = distReport.files.map((f) => [
    `\`${f.file}\``,
    fmtInt(f.raw),
    fmtInt(f.gzip)
  ])
  distRows.push([
    "**Multi-entry total (excl. `lui.min.js`)**",
    fmtInt(distReport.multiEntryTotal.raw),
    fmtInt(distReport.multiEntryTotal.gzip)
  ])
  markdownLines.push(
    "",
    "### `pnpm run build` library output (`dist/`, Rolldown)",
    "",
    ...renderTable(distHeaders, distRows)
  )
}

markdownLines.push("", `JSON report written to \`${resolvedOut}\`.`)

console.log(markdownLines.join("\n"))
