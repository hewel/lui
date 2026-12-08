import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const pkgRoot = path.resolve(import.meta.dirname, "..");
const lusxSpecDir = path.resolve(pkgRoot, "../lusx/spec");
const tokensPath = path.join(lusxSpecDir, "tailwind-tokens.json");
const catalogPath = path.join(lusxSpecDir, "lusx-catalog.json");

const OUT_PATHS = {
  cMjs: "src/generated/c.mjs",
  cDts: "src/generated/c.d.ts",
  sMjs: "src/generated/s.mjs",
  sDts: "src/generated/s.d.ts",
  namesMjs: "src/generated/names.mjs",
};

const JS_RESERVED_WORDS = new Set([
  "await", "break", "case", "catch", "class", "const", "continue", "debugger",
  "default", "delete", "do", "else", "enum", "export", "extends", "false",
  "finally", "for", "function", "if", "implements", "import", "in", "instanceof",
  "interface", "let", "new", "null", "package", "private", "protected", "public",
  "return", "static", "super", "switch", "this", "throw", "true", "try",
  "typeof", "var", "void", "while", "with", "yield",
]);

function capitalise(segment) {
  if (!segment) return "";
  return segment.charAt(0).toUpperCase() + segment.slice(1).toLowerCase();
}

export function snakeToCamel(name) {
  const parts = name.split("_");
  if (parts.length === 0) return "";
  return parts[0] + parts.slice(1).map(capitalise).join("");
}

function isValidJsIdent(name) {
  return /^[A-Za-z_$][A-Za-z0-9_$]*$/.test(name);
}

function cmpAscii(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

function quoteStr(value) {
  return `"${String(value).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n")}"`;
}

function orderedKeywords(keywords) {
  const preferred = ["transparent", "current", "white", "black"];
  const preferredSet = new Set(preferred);
  const head = preferred.filter((k) => Object.hasOwn(keywords, k)).map((k) => [k, keywords[k]]);
  const tail = Object.keys(keywords)
    .filter((k) => !preferredSet.has(k))
    .sort(cmpAscii)
    .map((k) => [k, keywords[k]]);
  return [...head, ...tail];
}

function orderedPalettes(palettes) {
  const preferred = ["slate", "gray", "zinc", "blue", "emerald", "amber", "red"];
  const preferredSet = new Set(preferred);
  const names = [
    ...preferred.filter((k) => Object.hasOwn(palettes, k)),
    ...Object.keys(palettes).filter((k) => !preferredSet.has(k)).sort(cmpAscii),
  ];
  return names.map((pal) => {
    const shades = Object.entries(palettes[pal]).sort(([a], [b]) => {
      const aInt = /^-?\d+$/.test(a);
      const bInt = /^-?\d+$/.test(b);
      if (aInt && bInt) return Number(a) - Number(b);
      return cmpAscii(a, b);
    });
    return [pal, shades];
  });
}

function sExportPairs(catalog) {
  return [
    ...catalog.static_consts.map((x) => [snakeToCamel(x.name), x.name]),
    ...catalog.param_utils.map((x) => [snakeToCamel(x.name), x.name]),
    ...catalog.unsets.map((x) => [snakeToCamel(x.name), x.name]),
    ...catalog.var_setters.map((x) => [snakeToCamel(x.name), x.name]),
    ...catalog.conditions.map((x) => [snakeToCamel(x.name), x.name]),
  ];
}

function cExportPairs(tokens) {
  const builtins = [
    ["toCss", "to_css"],
    ["hex", "hex"],
    ["oklch", "oklch"],
    ["alpha", "alpha"],
    ["var", "var"],
  ];
  const keywords = orderedKeywords(tokens.colors.keywords).map(([k]) => [snakeToCamel(k), k]);
  const palettes = orderedPalettes(tokens.colors.palettes).flatMap(([pal, shades]) =>
    shades.map(([shade]) => {
      const canonical = `${pal}_${shade}`;
      return [snakeToCamel(canonical), canonical];
    }),
  );
  return [...builtins, ...keywords, ...palettes];
}

function varExportPairs() {
  return [
    ["colorVar", "color_var"],
    ["lenVar", "len_var"],
    ["colorVarName", "color_var_name"],
    ["lenVarName", "len_var_name"],
  ];
}

export function validateTsExports(subpath, pairs, allowedReserved = new Set()) {
  const seen = new Set();
  for (const [tsName, canonical] of pairs) {
    if (!isValidJsIdent(tsName)) {
      throw new Error(`Invalid JS export identifier in lusx-ts/${subpath}: ${tsName} (from ${canonical})`);
    }
    if (JS_RESERVED_WORDS.has(tsName) && !allowedReserved.has(tsName)) {
      throw new Error(`Reserved JS keyword export in lusx-ts/${subpath}: ${tsName} (from ${canonical})`);
    }
    if (seen.has(tsName)) {
      throw new Error(`Duplicate JS export name in lusx-ts/${subpath}: ${tsName} (from ${canonical})`);
    }
    seen.add(tsName);
  }
}

export function validateSpecsForTs(tokens, catalog) {
  for (const u of catalog.param_utils) {
    for (const p of u.params) {
      const tsParam = snakeToCamel(p.name);
      if (!isValidJsIdent(tsParam) || JS_RESERVED_WORDS.has(tsParam)) {
        throw new Error(`Invalid JS parameter name for ${u.name}: ${p.name}`);
      }
    }
  }
  validateTsExports("s", sExportPairs(catalog));
  validateTsExports("c", cExportPairs(tokens), new Set(["var"]));
  validateTsExports("var", varExportPairs());
}

function renderCMjs(tokens) {
  const header = `// Typed color palette and color constructors for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import { colorVarName } from "../var.mjs";

function assertFiniteInt(n, name) {
  if (typeof n !== "number" || !Number.isInteger(n)) {
    throw new RangeError(\`[lusx] \${name} requires a finite integer, got \${String(n)}\`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== "number" || !Number.isFinite(n)) {
    throw new RangeError(\`[lusx] \${name} requires a finite number, got \${String(n)}\`);
  }
}

function fmtFloat(n) {
  const v = n === 0 ? 0 : n;
  return String(v).replace("e+", "e");
}

export function toCss(color) {
  return color.css;
}

export function hex(value) {
  return Object.freeze({ css: value });
}

export function oklch(l, ch, h) {
  assertFiniteNum(l, "oklch lightness");
  assertFiniteNum(ch, "oklch chroma");
  assertFiniteNum(h, "oklch hue");
  return Object.freeze({
    css: \`oklch(\${fmtFloat(l)} \${fmtFloat(ch)} \${fmtFloat(h)})\`,
  });
}

export function alpha(color, pct) {
  assertFiniteInt(pct, "alpha");
  const clamped = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  return Object.freeze({
    css: \`color-mix(in oklab, \${color.css} \${clamped}%, transparent)\`,
  });
}

function _var(token) {
  return Object.freeze({ css: \`var(\${colorVarName(token)})\` });
}

export { _var as var };`;

  const kwSection =
    "// Base Keywords\n" +
    orderedKeywords(tokens.colors.keywords)
      .map(([k, v]) => `export const ${snakeToCamel(k)} = /* @__PURE__ */ Object.freeze({ css: ${quoteStr(v)} });`)
      .join("\n");

  const palSections = orderedPalettes(tokens.colors.palettes).map(([pal, shades]) => {
    const items = shades.map(
      ([shade, val]) =>
        `export const ${snakeToCamel(`${pal}_${shade}`)} = /* @__PURE__ */ Object.freeze({ css: ${quoteStr(val)} });`,
    );
    return `// ${capitalise(pal)}\n${items.join("\n")}`;
  });

  return `${[header, kwSection, ...palSections].join("\n\n")}\n`;
}

function renderCDts(tokens) {
  const header = `// Typed color palette and color constructors for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import type { Color, ColorVar } from "../types.d.ts";

export declare function toCss(color: Color): string;
export declare function hex(value: string): Color;
export declare function oklch(l: number, ch: number, h: number): Color;
export declare function alpha(color: Color, pct: number): Color;
declare function _var(token: ColorVar): Color;
export { _var as var };`;

  const kwLines = orderedKeywords(tokens.colors.keywords).map(
    ([k]) => `export declare const ${snakeToCamel(k)}: Color;`,
  );
  const palLines = orderedPalettes(tokens.colors.palettes).flatMap(([pal, shades]) =>
    shades.map(([shade]) => `export declare const ${snakeToCamel(`${pal}_${shade}`)}: Color;`),
  );

  return `${[header, kwLines.join("\n"), palLines.join("\n")].join("\n\n")}\n`;
}

function tsTypeForParam(paramType) {
  switch (paramType) {
    case "Int":
    case "Float":
      return "number";
    case "String":
      return "string";
    case "Color":
      return "Color";
    case "LenVar":
      return "LenVar";
    default:
      return "string";
  }
}

function renderSParamUtil(u) {
  const tsName = snakeToCamel(u.name);
  const params = u.params.map((p) => [snakeToCamel(p.name), p.type]);
  const argNames = params.map(([n]) => n).join(", ");
  const guards = [];
  for (const [n, t] of params) {
    if (t === "Int") guards.push(`  assertFiniteInt(${n}, ${quoteStr(tsName)});`);
    else if (t === "Float") guards.push(`  assertFiniteNum(${n}, ${quoteStr(tsName)});`);
  }
  const body = [...guards, `  return $gs.${u.name}(${argNames});`].join("\n");
  return `export function ${tsName}(${argNames}) {\n${body}\n}`;
}

function renderSVarSetter(v) {
  const tsName = snakeToCamel(v.name);
  if (v.var_kind === "ColorVar" && v.fmt === "color") {
    return `export function ${tsName}(token, val) {\n  return $gs.${v.name}(token, val);\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "px") {
    return `export function ${tsName}(token, px) {\n  assertFiniteInt(px, ${quoteStr(tsName)});\n  return $gs.${v.name}(token, px);\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "rem") {
    return `export function ${tsName}(token, rem) {\n  assertFiniteNum(rem, ${quoteStr(tsName)});\n  return $gs.${v.name}(token, rem);\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "raw") {
    return `export function ${tsName}(token, raw) {\n  return $gs.${v.name}(token, raw);\n}`;
  }
  return "";
}

function renderSCondition(c) {
  const tsName = snakeToCamel(c.name);
  if (c.arity === 0) {
    return `export function ${tsName}(decls) {\n  return $gs.${c.name}(toList(Array.from(decls)));\n}`;
  }
  if (c.arity === 1) {
    return `export function ${tsName}(query, decls) {\n  return $gs.${c.name}(query, toList(Array.from(decls)));\n}`;
  }
  if (c.category === "at_rule" && c.arity === 2) {
    return `export function ${tsName}(name, query, decls) {\n  return $gs.${c.name}(name, query, toList(Array.from(decls)));\n}`;
  }
  if (c.arity === 2) {
    return `export function ${tsName}(name, value, decls) {\n  return $gs.${c.name}(name, value, toList(Array.from(decls)));\n}`;
  }
  return "";
}

function renderSMjs(catalog) {
  const gleamRoot = "../../../lusx/build/dev/javascript/lusx";
  const header = `// Atomic CSS declarations, conditions, theme variable setters, and \`unset*\`
// tombstones for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import { toList } from "${gleamRoot}/gleam.mjs";
import * as $gs from "${gleamRoot}/lusx/s.mjs";

function assertFiniteInt(n, name) {
  if (typeof n !== "number" || !Number.isInteger(n)) {
    throw new RangeError(\`[lusx] \${name} requires a finite integer, got \${String(n)}\`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== "number" || !Number.isFinite(n)) {
    throw new RangeError(\`[lusx] \${name} requires a finite number, got \${String(n)}\`);
  }
}`;

  const constReexports = [
    ...catalog.static_consts.map((sc) => sc.name),
    ...catalog.unsets.map((u) => u.name),
  ].map((canonical) => {
    const tsName = snakeToCamel(canonical);
    return tsName === canonical ? `  ${canonical},` : `  ${canonical} as ${tsName},`;
  });

  const reexportBlock = `export {\n${constReexports.join("\n")}\n} from "${gleamRoot}/lusx/s.mjs";`;
  const paramFns = catalog.param_utils.map(renderSParamUtil);
  const setterFns = catalog.var_setters.map(renderSVarSetter);
  const condFns = catalog.conditions.map(renderSCondition);

  return `${[header, reexportBlock, ...paramFns, ...setterFns, ...condFns].join("\n\n")}\n`;
}

function renderSDts(catalog) {
  const header = `// Atomic CSS declarations, conditions, theme variable setters, and \`unset*\`
// tombstones for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import type { Color, ColorVar, Decl, LenVar } from "../types.d.ts";`;

  const staticLines = catalog.static_consts.map(
    (sc) => `export declare const ${snakeToCamel(sc.name)}: Decl;`,
  );
  const paramLines = catalog.param_utils.map((u) => {
    const sig = u.params.map((p) => `${snakeToCamel(p.name)}: ${tsTypeForParam(p.type)}`).join(", ");
    return `export declare function ${snakeToCamel(u.name)}(${sig}): Decl;`;
  });
  const unsetLines = catalog.unsets.map(
    (u) => `export declare const ${snakeToCamel(u.name)}: Decl;`,
  );
  const setterLines = catalog.var_setters.map((v) => {
    const tsName = snakeToCamel(v.name);
    if (v.var_kind === "ColorVar" && v.fmt === "color") {
      return `export declare function ${tsName}(token: ColorVar, val: Color): Decl;`;
    }
    if (v.var_kind === "LenVar" && v.fmt === "px") {
      return `export declare function ${tsName}(token: LenVar, px: number): Decl;`;
    }
    if (v.var_kind === "LenVar" && v.fmt === "rem") {
      return `export declare function ${tsName}(token: LenVar, rem: number): Decl;`;
    }
    if (v.var_kind === "LenVar" && v.fmt === "raw") {
      return `export declare function ${tsName}(token: LenVar, raw: string): Decl;`;
    }
    return "";
  });
  const condLines = catalog.conditions.map((c) => {
    const tsName = snakeToCamel(c.name);
    if (c.arity === 0) return `export declare function ${tsName}(decls: readonly Decl[]): Decl;`;
    if (c.arity === 1) return `export declare function ${tsName}(query: string, decls: readonly Decl[]): Decl;`;
    if (c.category === "at_rule" && c.arity === 2) {
      return `export declare function ${tsName}(name: string, query: string, decls: readonly Decl[]): Decl;`;
    }
    if (c.arity === 2) {
      return `export declare function ${tsName}(name: string, value: string, decls: readonly Decl[]): Decl;`;
    }
    return "";
  });

  return `${[
    header,
    staticLines.join("\n"),
    paramLines.join("\n"),
    unsetLines.join("\n"),
    setterLines.join("\n"),
    condLines.join("\n"),
  ].join("\n\n")}\n`;
}

function renderNameMap(exportName, pairs) {
  const entries = pairs.map(([tsName, canonical]) => `  ${tsName}: ${quoteStr(canonical)},`).join("\n");
  return `export const ${exportName} = Object.freeze({\n  __proto__: null,\n${entries}\n});`;
}

function renderNamesMjs(tokens, catalog) {
  const header = `// Canonical name lookup tables for TypeScript -> Gleam \`lusx\` extraction.
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.`;
  return `${[
    header,
    renderNameMap("JS_S_TO_CANONICAL", sExportPairs(catalog)),
    renderNameMap("JS_C_TO_CANONICAL", cExportPairs(tokens)),
    renderNameMap("JS_VAR_TO_CANONICAL", varExportPairs()),
  ].join("\n\n")}\n`;
}

export function generateAll(tokens, catalog) {
  validateSpecsForTs(tokens, catalog);
  return [
    { path: OUT_PATHS.cMjs, content: renderCMjs(tokens) },
    { path: OUT_PATHS.cDts, content: renderCDts(tokens) },
    { path: OUT_PATHS.sMjs, content: renderSMjs(catalog) },
    { path: OUT_PATHS.sDts, content: renderSDts(catalog) },
    { path: OUT_PATHS.namesMjs, content: renderNamesMjs(tokens, catalog) },
  ];
}

function main() {
  const args = process.argv.slice(2);
  let mode = "write";
  if (args.length === 1 && args[0] === "--check") mode = "check";
  else if (args.length === 1 && args[0] === "--dry-run") mode = "dry-run";
  else if (args.length > 0) {
    console.error("[lusx-ts gen] Usage: node scripts/gen.mjs [--check | --dry-run]");
    process.exit(1);
  }

  const tokens = JSON.parse(fs.readFileSync(tokensPath, "utf8"));
  const catalog = JSON.parse(fs.readFileSync(catalogPath, "utf8"));
  const files = generateAll(tokens, catalog);

  if (mode === "dry-run") {
    console.log(`[lusx-ts gen] dry-run ok: validated specs and rendered ${files.length} files`);
    return;
  }

  if (mode === "check") {
    const drifted = [];
    for (const file of files) {
      const abs = path.join(pkgRoot, file.path);
      const existing = fs.existsSync(abs) ? fs.readFileSync(abs, "utf8") : null;
      if (existing !== file.content) drifted.push(file.path);
    }
    if (drifted.length > 0) {
      console.error(
        `[lusx-ts gen] ERROR: Catalog drift detected in: ${drifted.join(", ")}. Run \`pnpm --filter lusx-ts run gen:catalog\`.`,
      );
      process.exit(1);
    }
    console.log("[lusx-ts gen] catalog is up to date");
    return;
  }

  for (const file of files) {
    const abs = path.join(pkgRoot, file.path);
    fs.mkdirSync(path.dirname(abs), { recursive: true });
    fs.writeFileSync(abs, file.content, "utf8");
  }
  console.log(`[lusx-ts gen] generated ${files.length} files`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main();
}
