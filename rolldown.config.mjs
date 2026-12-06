import fs from "node:fs";
import path from "node:path";
import { defineConfig } from "rolldown";

const buildRoot = path.resolve(import.meta.dirname, "build/dev/javascript/lui");
const stdlibRoot = path.resolve(
  import.meta.dirname,
  "build/dev/javascript/gleam_stdlib",
);
const ifacePath = path.join(buildRoot, "package-interface.json");
const PUBLIC_PREFIX = "virtual:lui-public/";
const TESTING_ENTRY_ID = "virtual:lui/testing";
const RESOLVED_TESTING_ENTRY_ID = `\0${TESTING_ENTRY_ID}`;
const STDLIB_DECODE_ID = "virtual:gleam-stdlib-decode";
const RESOLVED_STDLIB_DECODE_ID = `\0${STDLIB_DECODE_ID}`;

const PUBLIC_ENTRIES = {
  lui: "lui",
  codec: "lui/codec",
  command: "lui/command",
  component: "lui/component",
  feature: "lui/feature",
  head: "lui/head",
  html: "lui/html",
  browser_host: "lui/html/browser_host",
  html_subscription: "lui/html/subscription",
  server: "lui/html/server",
  hydrate: "lui/html/hydrate",
  mount: "lui/mount",
  part: "lui/part",
  query: "lui/query",
  renderer: "lui/renderer",
  route: "lui/route",
  router: "lui/router",
  step: "lui/step",
  subscription: "lui/subscription",
  validation: "lui/validation",
  view: "lui/view",
  virtualizer: "lui/virtualizer",
  play: "lui/testing/play",
  scene: "lui/testing/scene",
  story: "lui/testing/story",
  test_host: "lui/testing/test_host",
};

function readExportedIdentifiers(mjsPath) {
  const src = fs.readFileSync(mjsPath, "utf8");
  const exported = new Set();
  for (const m of src.matchAll(
    /^export (?:async )?(?:function|const|let|var|class) ([A-Za-z0-9_$]+)/gm,
  )) {
    exported.add(m[1]);
  }
  for (const m of src.matchAll(/^export \{([^}]+)\}/gm)) {
    for (const part of m[1].split(",")) {
      const trimmed = part.trim();
      if (!trimmed) continue;
      const asMatch = trimmed.match(/as\s+([A-Za-z0-9_$]+)$/);
      exported.add(asMatch ? asMatch[1] : trimmed);
    }
  }
  return exported;
}

function loadPackageInterface() {
  if (!fs.existsSync(ifacePath)) {
    throw new Error(
      `Missing ${ifacePath}. Run "pnpm run build:gleam" before bundling.`,
    );
  }
  return JSON.parse(fs.readFileSync(ifacePath, "utf8"));
}

function computePublicExports(iface, gleamModule) {
  const mod = iface.modules[gleamModule];
  if (!mod) {
    throw new Error(`Module "${gleamModule}" not found in package-interface.json`);
  }
  const mjsPath = path.join(buildRoot, `${gleamModule}.mjs`);
  const exported = readExportedIdentifiers(mjsPath);
  const allowed = new Set();

  for (const name of [
    ...Object.keys(mod.functions ?? {}),
    ...Object.keys(mod.constants ?? {}),
  ]) {
    if (exported.has(name)) {
      allowed.add(name);
    } else if (exported.has(`${name}$`)) {
      allowed.add(`${name}$`);
    }
  }

  for (const [typeName, typeDef] of Object.entries(mod.types ?? {})) {
    const constructors = typeDef?.constructors ?? [];
    if (constructors.length === 0) continue; // Opaque type: export no constructors.
    for (const ctor of constructors) {
      if (exported.has(ctor.name)) allowed.add(ctor.name);
      if (exported.has(`${ctor.name}$`)) allowed.add(`${ctor.name}$`);
    }
    const prefix = `${typeName}$`;
    for (const sym of exported) {
      if (sym.startsWith(prefix)) allowed.add(sym);
    }
  }

  return {
    mjsPath,
    names: [...allowed].sort(),
  };
}

function publicSurfacePlugin() {
  const iface = loadPackageInterface();
  const entryModules = new Map();
  for (const [entryName, gleamModule] of Object.entries(PUBLIC_ENTRIES)) {
    const { mjsPath, names } = computePublicExports(iface, gleamModule);
    const code =
      names.length > 0
        ? `export {\n  ${names.join(",\n  ")},\n} from ${JSON.stringify(mjsPath)};\n`
        : "export {};\n";
    entryModules.set(`${PUBLIC_PREFIX}${entryName}`, code);
  }

  const testingNsPrefix = "virtual:lui-testing-ns/";
  const testingBarrelCode = [
    `export * as play from ${JSON.stringify(`${testingNsPrefix}play`)};`,
    `export * as scene from ${JSON.stringify(`${testingNsPrefix}scene`)};`,
    `export * as story from ${JSON.stringify(`${testingNsPrefix}story`)};`,
    `export * as test_host from ${JSON.stringify(`${testingNsPrefix}test_host`)};`,
  ].join("\n");

  return {
    name: "lui-public-surface",
    resolveId(id) {
      if (id === TESTING_ENTRY_ID) return RESOLVED_TESTING_ENTRY_ID;
      if (id.startsWith(testingNsPrefix)) return `\0${id}`;
      if (entryModules.has(id)) return `\0${id}`;
      return null;
    },
    load(id) {
      if (id === RESOLVED_TESTING_ENTRY_ID) return testingBarrelCode;
      if (id.startsWith(`\0${testingNsPrefix}`)) {
        const name = id.slice(`\0${testingNsPrefix}`.length);
        return entryModules.get(`${PUBLIC_PREFIX}${name}`) ?? null;
      }
      if (id.startsWith(`\0${PUBLIC_PREFIX}`)) {
        return entryModules.get(id.slice(1)) ?? null;
      }
      return null;
    },
  };
}

/**
 * Decouples gleam_stdlib's decode-only FFI helpers (`lookup_field`, `decode_list`,
 * `decode_dict`, `decode_bit_array`) from the core `gleam_stdlib.mjs` runtime so
 * mount-only native ESM closures never pull `gleam/dynamic/decode.mjs` singletons.
 */
function isolateGleamStdlibDecodePlugin() {
  const stdlibEntry = path.join(stdlibRoot, "gleam_stdlib.mjs");
  const decodeEntry = path.join(stdlibRoot, "gleam/dynamic/decode.mjs");
  const gleamRuntime = path.join(stdlibRoot, "gleam.mjs");
  const dictRuntime = path.join(stdlibRoot, "dict.mjs");

  const decodeImportRe =
    /import\s*\{[\s\S]*?\}\s*from\s*"\.\/gleam\/dynamic\/decode\.mjs";\r?\n/;
  const decodeBlockRe =
    /export function lookup_field\(data, key\)[\s\S]*?export function decode_bit_array\(data\)\s*\{[\s\S]*?\r?\n\}\r?\n/;

  let extractedDecodeBlock = null;

  return {
    name: "lui-isolate-gleam-stdlib-decode",
    resolveId(id) {
      if (id === STDLIB_DECODE_ID) return RESOLVED_STDLIB_DECODE_ID;
      return null;
    },
    load(id) {
      if (id === RESOLVED_STDLIB_DECODE_ID) {
        if (!extractedDecodeBlock) {
          const raw = fs.readFileSync(stdlibEntry, "utf8");
          const m = raw.match(decodeBlockRe);
          if (!m) {
            throw new Error(
              `Could not extract decode helpers from ${stdlibEntry}`,
            );
          }
          extractedDecodeBlock = m[0];
        }
        return [
          `import { BitArray, BitArray$BitArray, List$Empty, List$NonEmpty, List$NonEmpty$first, List$NonEmpty$rest, List$isEmpty, List$isNonEmpty, Result$Ok$0, Result$isOk } from ${JSON.stringify(gleamRuntime)};`,
          `import { default as Dict, make as dict_new, fold as dict_fold, get as dict_get } from ${JSON.stringify(dictRuntime)};`,
          `import { decode_error, Lookup$Found, Lookup$Missing, Lookup$InvalidIndex, Lookup$InvalidKey } from ${JSON.stringify(decodeEntry)};`,
          `function isList(data) { return List$isEmpty(data) || List$isNonEmpty(data); }`,
          `function arrayToList(array) { let list = List$Empty(); let i = array.length; while (i--) { list = List$NonEmpty(array[i], list); } return list; }`,
          extractedDecodeBlock,
        ].join("\n");
      }
      if (id === stdlibEntry) {
        const raw = fs.readFileSync(stdlibEntry, "utf8");
        const blockMatch = raw.match(decodeBlockRe);
        if (!blockMatch || !decodeImportRe.test(raw)) {
          return null;
        }
        extractedDecodeBlock = blockMatch[0];
        return raw.replace(decodeImportRe, "").replace(decodeBlockRe, "");
      }
      if (id === decodeEntry) {
        const raw = fs.readFileSync(decodeEntry, "utf8");
        const stdlibImportRe =
          /import\s*\{([^}]+)\}\s*from\s*"\.\.\/\.\.\/gleam_stdlib\.mjs";/;
        const match = raw.match(stdlibImportRe);
        if (!match) return null;
        const moved = new Set([
          "lookup_field",
          "decode_list",
          "decode_dict",
          "decode_bit_array",
        ]);
        const kept = [];
        const redirected = [];
        for (const spec of match[1].split(",")) {
          const trimmed = spec.trim();
          if (!trimmed) continue;
          const origName = trimmed.split(/\s+as\s+/)[0].trim();
          if (moved.has(origName)) redirected.push(trimmed);
          else kept.push(trimmed);
        }
        if (redirected.length === 0) return null;
        const replacement = [
          kept.length > 0
            ? `import { ${kept.join(", ")} } from "../../gleam_stdlib.mjs";`
            : "",
          `import { ${redirected.join(", ")} } from ${JSON.stringify(STDLIB_DECODE_ID)};`,
        ]
          .filter(Boolean)
          .join("\n");
        return raw.replace(stdlibImportRe, replacement);
      }
      return null;
    },
  };
}

const multiEntryInput = Object.fromEntries(
  Object.keys(PUBLIC_ENTRIES).map((name) => [name, `${PUBLIC_PREFIX}${name}`]),
);
multiEntryInput.testing = TESTING_ENTRY_ID;

export default defineConfig([
  {
    input: multiEntryInput,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    preserveEntrySignatures: "allow-extension",
    plugins: [publicSurfacePlugin(), isolateGleamStdlibDecodePlugin()],
    output: {
      dir: "dist",
      cleanDir: true,
      format: "esm",
      entryFileNames: "[name].js",
      chunkFileNames: "chunks/[name]-[hash].js",
      codeSplitting: {
        includeDependenciesRecursively: false,
        groups: [
          {
            name: "decode-json",
            test: /(?:gleam\/dynamic\/decode\.mjs|gleam-stdlib-decode|gleam_json|lui\/codec\.mjs)$/,
            priority: 30,
          },
          {
            name: "hydrate-adoption",
            test: /(?:lui_hydrate_ffi\.mjs|lui\/internal\/dom_adoption\.mjs|lui\/internal\/kernel_hydrate\.mjs)$/,
            priority: 25,
          },
          {
            name: "dom-host",
            test: /lui_dom_ffi\.mjs$/,
            priority: 20,
          },
        ],
      },
    },
  },
  {
    input: `${PUBLIC_PREFIX}lui`,
    platform: "browser",
    treeshake: { moduleSideEffects: false },
    plugins: [publicSurfacePlugin(), isolateGleamStdlibDecodePlugin()],
    output: {
      file: "dist/lui.min.js",
      format: "esm",
      minify: true,
      codeSplitting: false,
    },
  },
]);
