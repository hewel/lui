import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const rootDir = path.resolve(import.meta.dirname, "..");
const distDir = path.join(rootDir, "dist");
const pkg = JSON.parse(
  fs.readFileSync(path.join(rootDir, "package.json"), "utf8"),
);
const iface = JSON.parse(
  fs.readFileSync(
    path.join(rootDir, "build/dev/javascript/lui/package-interface.json"),
    "utf8",
  ),
);

const SUBPATH_TO_GLEAM = {
  ".": "lui",
  "./codec": "lui/codec",
  "./command": "lui/command",
  "./component": "lui/component",
  "./feature": "lui/feature",
  "./head": "lui/head",
  "./html": "lui/html",
  "./browser_host": "lui/html/browser_host",
  "./html/subscription": "lui/html/subscription",
  "./server": "lui/html/server",
  "./hydrate": "lui/html/hydrate",
  "./mount": "lui/mount",
  "./part": "lui/part",
  "./query": "lui/query",
  "./renderer": "lui/renderer",
  "./route": "lui/route",
  "./router": "lui/router",
  "./step": "lui/step",
  "./subscription": "lui/subscription",
  "./validation": "lui/validation",
  "./view": "lui/view",
  "./virtualizer": "lui/virtualizer",
  "./testing/play": "lui/testing/play",
  "./testing/scene": "lui/testing/scene",
  "./testing/story": "lui/testing/story",
  "./testing/test_host": "lui/testing/test_host",
};

function parseStaticImports(filePath) {
  const src = fs.readFileSync(filePath, "utf8");
  const imports = [];
  for (const m of src.matchAll(
    /(?:^|\n)\s*import\s+(?:[^"';]+\s+from\s+)?["'](\.[^"']+)["']/g,
  )) {
    imports.push(path.resolve(path.dirname(filePath), m[1]));
  }
  for (const m of src.matchAll(
    /(?:^|\n)\s*export\s+(?:\*|\{[^}]*\})\s+from\s+["'](\.[^"']+)["']/g,
  )) {
    imports.push(path.resolve(path.dirname(filePath), m[1]));
  }
  return imports;
}

function getClosureFiles(entryRel) {
  const seen = new Set();
  const stack = [path.resolve(rootDir, entryRel)];
  while (stack.length > 0) {
    const cur = stack.pop();
    if (seen.has(cur)) continue;
    seen.add(cur);
    for (const next of parseStaticImports(cur)) {
      if (!seen.has(next)) stack.push(next);
    }
  }
  return [...seen].map((f) => path.relative(distDir, f)).sort();
}

function readClosureText(files) {
  return files
    .map((f) => fs.readFileSync(path.join(distDir, f), "utf8"))
    .join("\n");
}

function allowedPublicNames(gleamModule) {
  const mod = iface.modules[gleamModule];
  if (!mod) throw new Error(`Missing interface entry for ${gleamModule}`);
  const allowed = new Set();
  for (const name of [
    ...Object.keys(mod.functions ?? {}),
    ...Object.keys(mod.constants ?? {}),
  ]) {
    allowed.add(name);
    allowed.add(`${name}$`);
  }
  for (const [typeName, typeDef] of Object.entries(mod.types ?? {})) {
    const constructors = typeDef?.constructors ?? [];
    if (constructors.length === 0) continue;
    for (const ctor of constructors) {
      allowed.add(ctor.name);
      allowed.add(`${ctor.name}$`);
    }
    allowed.add(`__PREFIX__${typeName}$`);
  }
  return allowed;
}

function isAllowedSymbol(sym, allowed) {
  if (allowed.has(sym)) return true;
  for (const entry of allowed) {
    if (
      entry.startsWith("__PREFIX__") &&
      sym.startsWith(entry.slice("__PREFIX__".length))
    ) {
      return true;
    }
  }
  return false;
}

const errors = [];
function assert(cond, msg) {
  if (!cond) errors.push(msg);
}

// 1. Verify physical native-ESM closure isolation.
const closureRules = [
  {
    subpath: "./server",
    forbiddenFiles: [/dom-host/, /hydrate-adoption/, /kernel/],
    forbiddenCode: [
      /document\.createElement/,
      /host_try_apply_adopted/,
      /function hydrate_node\b/,
      /function patch_node_tagged\b/,
    ],
  },
  {
    subpath: ".",
    forbiddenFiles: [
      /^server\.js$/,
      /^route\.js$/,
      /decode-json/,
      /chunks\/json-/,
      /hydrate-adoption/,
      /chunks\/hydrate-/,
    ],
    forbiddenCode: [
      /host_try_apply_adopted/,
      /host_reconcile_adopted_attrs/,
      /function hydrate_node\b/,
      /InvalidIndex/,
      /InvalidKey/,
      /render_to_html/,
      /function parse_url\b/,
    ],
  },
  {
    subpath: "./browser_host",
    forbiddenFiles: [
      /^server\.js$/,
      /^route\.js$/,
      /decode-json/,
      /chunks\/json-/,
      /hydrate-adoption/,
      /chunks\/hydrate-/,
    ],
    forbiddenCode: [
      /host_try_apply_adopted/,
      /host_reconcile_adopted_attrs/,
      /function hydrate_node\b/,
      /InvalidIndex/,
      /InvalidKey/,
      /render_to_html/,
    ],
  },
  {
    subpath: "./component",
    forbiddenFiles: [
      /dom-host/,
      /decode-json/,
      /chunks\/json-/,
      /hydrate-adoption/,
      /kernel/,
    ],
    forbiddenCode: [
      /document\.createElement/,
      /host_try_apply_adopted/,
      /function hydrate_node\b/,
      /InvalidIndex/,
      /InvalidKey/,
    ],
  },
];

for (const rule of closureRules) {
  const entryRel = pkg.exports[rule.subpath];
  assert(Boolean(entryRel), `Missing package.json export "${rule.subpath}"`);
  if (!entryRel) continue;
  const files = getClosureFiles(entryRel);
  const text = readClosureText(files);
  for (const re of rule.forbiddenFiles) {
    const hit = files.find((f) => re.test(f));
    assert(
      !hit,
      `Closure leak in ${rule.subpath}: forbidden file "${hit}" matched ${re}`,
    );
  }
  for (const re of rule.forbiddenCode) {
    assert(
      !re.test(text),
      `Closure leak in ${rule.subpath}: forbidden code matched ${re}`,
    );
  }
}

// 2. Verify standalone dist/lui.min.js isolation.
const minSrc = fs.readFileSync(path.join(distDir, "lui.min.js"), "utf8");
for (const re of [
  /host_try_apply_adopted/,
  /host_reconcile_adopted_attrs/,
  /InvalidIndex/,
  /InvalidKey/,
  /render_to_html/,
  /InvalidUriEncoding/,
]) {
  assert(!re.test(minSrc), `Leak in dist/lui.min.js: matched ${re}`);
}

// 3. Verify every package.json subpath imports cleanly and exports ONLY public API symbols.
for (const [subpath, rel] of Object.entries(pkg.exports)) {
  const abs = path.resolve(rootDir, rel);
  assert(fs.existsSync(abs), `Missing emitted entry file ${rel} for ${subpath}`);
  if (!fs.existsSync(abs)) continue;
  const mod = await import(pathToFileURL(abs).href);
  const actualKeys = Object.keys(mod);
  assert(actualKeys.length > 0, `Entry ${subpath} (${rel}) exported 0 symbols`);

  if (subpath === "./testing") {
    assert(
      JSON.stringify(actualKeys.sort()) ===
        JSON.stringify(["play", "scene", "story", "test_host"]),
      `Unexpected ./testing barrel exports: ${actualKeys.join(", ")}`,
    );
    for (const ns of ["play", "scene", "story", "test_host"]) {
      const allowed = allowedPublicNames(`lui/testing/${ns}`);
      for (const sym of Object.keys(mod[ns])) {
        assert(
          isAllowedSymbol(sym, allowed),
          `Non-public export in ./testing.${ns}: "${sym}"`,
        );
      }
    }
    continue;
  }

  const gleamMod = SUBPATH_TO_GLEAM[subpath];
  assert(Boolean(gleamMod), `Unmapped package.json subpath: ${subpath}`);
  if (!gleamMod) continue;
  const allowed = allowedPublicNames(gleamMod);
  for (const sym of actualKeys) {
    assert(
      isAllowedSymbol(sym, allowed),
      `Non-public export in ${subpath} (${rel}): "${sym}"`,
    );
  }
}

// 4. Live runtime smoke tests across separated chunks using ONLY documented Gleam v1.13+ exports.
//    Exercises gleam_stdlib prelude bindings (`Result$Ok`, `Result$Error`, `List$Empty`, `List$NonEmpty`)
//    in `validation`, `route`/`router`, `codec`/`query`, and `server`!
const codec = await import(pathToFileURL(path.join(distDir, "codec.js")).href);
const query = await import(pathToFileURL(path.join(distDir, "query.js")).href);
const server = await import(
  pathToFileURL(path.join(distDir, "server.js")).href
);
const component = await import(
  pathToFileURL(path.join(distDir, "component.js")).href
);
const step = await import(pathToFileURL(path.join(distDir, "step.js")).href);
const html = await import(pathToFileURL(path.join(distDir, "html.js")).href);
const validation = await import(
  pathToFileURL(path.join(distDir, "validation.js")).href
);
const route = await import(pathToFileURL(path.join(distDir, "route.js")).href);
const router = await import(
  pathToFileURL(path.join(distDir, "router.js")).href
);
const testing = await import(
  pathToFileURL(path.join(distDir, "testing.js")).href
);

// 4a. Validation numeric parsing (exercises gleam_stdlib parse_int/parse_float + Result$Ok/Error)
const validIntField = validation.validate_field(
  "42",
  validation.parse_int("invalid"),
);
const unsafeIntField = validation.validate_field(
  "9007199254740993",
  validation.parse_int("invalid"),
);
const validFloatField = validation.validate_field(
  "3.5",
  validation.parse_float("invalid"),
);
const infFloatField = validation.validate_field(
  "1.0e999",
  validation.parse_float("invalid"),
);
assert(
  validation.FieldState$isValid(validIntField) &&
    validation.FieldState$Valid$value(validIntField) === 42,
  "dist/validation.js failed to parse valid int 42",
);
assert(
  validation.is_invalid(unsafeIntField) === true,
  "dist/validation.js failed to reject unsafe int 9007199254740993",
);
assert(
  validation.FieldState$isValid(validFloatField) &&
    validation.FieldState$Valid$value(validFloatField) === 3.5,
  "dist/validation.js failed to parse valid float 3.5",
);
assert(
  validation.is_invalid(infFloatField) === true,
  "dist/validation.js failed to reject infinite float 1.0e999",
);

// 4b. Route + Router (exercises gleam_stdlib List$Empty/List$NonEmpty + route.lit + parse_url + print_url)
const usersRoute = route.slash_int(route.lit("users"), "id");
const memRouter = router.memory(usersRoute, "/users/42", -1);
const initialLoc = router.current(memRouter);
assert(
  router.Location$Location$route(initialLoc) === 42 &&
    router.Location$Location$url(initialLoc) === "/users/42",
  `dist/route.js + dist/router.js initial parse mismatch: ${router.Location$Location$url(initialLoc)}`,
);
router.push(memRouter, 99);
const pushedLoc = router.current(memRouter);
assert(
  router.Location$Location$route(pushedLoc) === 99 &&
    router.Location$Location$url(pushedLoc) === "/users/99",
  `dist/route.js + dist/router.js push/print mismatch: ${router.Location$Location$url(pushedLoc)}`,
);
router.dispose(memRouter);

// 4c. Codec + Query round-trip using documented Query AsyncResult accessors
const qClient = query.new_client();
const qDef = query.define(
  "smoke",
  (k) => k,
  (_args, _resolve) => () => undefined,
);
query.register_codec(qClient, qDef, codec.int());
query.hydrate(qClient, '{"v":2,"rows":[["smoke","k",42,100]]}');
const peeked = query.peek(qClient, qDef, "k");
assert(
  query.AsyncResult$isSuccess(peeked) &&
    query.AsyncResult$Success$value(peeked) === 42,
  "dist/codec.js + dist/query.js failed to hydrate/peek int 42",
);

// 4d. Server SSR using documented SsrResult$SsrResult$html accessor
const app = component.simple(
  "Smoke",
  () => step.stay(undefined),
  (m) => step.stay(m),
  () => html.text("hello"),
);
const ssr = server.render_to_html(app, undefined);
assert(
  server.SsrResult$SsrResult$html(ssr) === "hello",
  `dist/server.js SSR mismatch: ${server.SsrResult$SsrResult$html(ssr)}`,
);

// 4e. Testing barrel play.with_mounted smoke
const renderedText = testing.play.with_mounted(app, undefined, (p) =>
  testing.play.text(p),
);
assert(
  renderedText === "hello",
  `dist/testing.js play.with_mounted mismatch: ${renderedText}`,
);

if (errors.length > 0) {
  console.error("dist verification FAILED:");
  for (const err of errors) console.error("  -", err);
  process.exit(1);
}

console.log(
  `Verified all ${Object.keys(pkg.exports).length} package.json exports, physical native-ESM closures, public-only named exports, runtime stdlib/codec/route/validation/server/testing execution, and dist/lui.min.js.`,
);
