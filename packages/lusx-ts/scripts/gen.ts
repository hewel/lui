import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const pkgRoot = path.resolve(import.meta.dirname, "..");
const lusxSpecDir = path.resolve(pkgRoot, "../lusx/spec");
const tokensPath = path.join(lusxSpecDir, "tailwind-tokens.json");
const catalogPath = path.join(lusxSpecDir, "lusx-catalog.json");

const OUT_PATHS = {
  cTs: "src/generated/c.ts",
  cDts: "src/generated/c.d.ts",
  sTs: "src/generated/s.ts",
  sDts: "src/generated/s.d.ts",
  metaTs: "src/generated/meta.ts",
  catalogTs: "src/generated/catalog.ts",
  namesTs: "src/generated/names.ts",
} as const;

export interface TextSizeToken {
  readonly size: string;
  readonly line_height: string;
}

export interface TransitionsToken {
  readonly ease: string;
  readonly duration: string;
  readonly default_props: string;
  readonly color_props: string;
}

export interface TokensSpec {
  readonly schema_version: number;
  readonly preset: string;
  readonly colors: {
    readonly keywords: Record<string, string>;
    readonly palettes: Record<string, Record<string, string>>;
  };
  readonly breakpoints: Record<string, string>;
  readonly radius: Record<string, string>;
  readonly shadows: Record<string, string>;
  readonly text_sizes: Record<string, TextSizeToken>;
  readonly leading: Record<string, string>;
  readonly font_weights: Record<string, string>;
  readonly tracking: Record<string, string>;
  readonly max_widths: Record<string, string>;
  readonly transitions: TransitionsToken;
}

export interface SlotEntry {
  readonly id: string;
  readonly shorthand: boolean;
}

export interface AtomSpec {
  readonly slot: string;
  readonly prop: string;
  readonly value: string;
}

export interface TargetSpec {
  readonly slot: string;
  readonly prop: string;
  readonly conditional_non_zero?: string;
}

export interface StaticConstRaw {
  readonly name: string;
  readonly atoms?: readonly AtomSpec[];
  readonly token_group?: string;
  readonly token_key?: string;
  readonly slots?: readonly { readonly slot: string; readonly prop: string }[];
}

export interface ParamSpec {
  readonly name: string;
  readonly type: string;
}

export interface ParamUtilSpec {
  readonly name: string;
  readonly params: readonly ParamSpec[];
  readonly fmt: string;
  readonly targets: readonly TargetSpec[];
  readonly dynamic: {
    readonly supported: boolean;
    readonly reason?: string;
  };
}

export interface VarSetterSpec {
  readonly name: string;
  readonly var_kind: string;
  readonly fmt: string;
}

export interface UnsetSpec {
  readonly name: string;
  readonly slots: readonly string[];
}

export interface ConditionSpec {
  readonly name: string;
  readonly kind: string;
  readonly category: string;
  readonly selector?: string;
  readonly token_key?: string;
  readonly tier: number;
  readonly arity: number;
  readonly preset?: readonly string[];
}

export interface CatalogSpec {
  readonly schema_version: number;
  readonly catalog_version: number;
  readonly slot_order: readonly SlotEntry[];
  readonly static_consts: readonly StaticConstRaw[];
  readonly param_utils: readonly ParamUtilSpec[];
  readonly var_setters: readonly VarSetterSpec[];
  readonly unsets: readonly UnsetSpec[];
  readonly conditions: readonly ConditionSpec[];
}

interface ResolvedStaticConst {
  readonly name: string;
  readonly atoms: readonly AtomSpec[];
}

const JS_RESERVED_WORDS = new Set([
  "await",
  "break",
  "case",
  "catch",
  "class",
  "const",
  "continue",
  "debugger",
  "default",
  "delete",
  "do",
  "else",
  "enum",
  "export",
  "extends",
  "false",
  "finally",
  "for",
  "function",
  "if",
  "implements",
  "import",
  "in",
  "instanceof",
  "interface",
  "let",
  "new",
  "null",
  "package",
  "private",
  "protected",
  "public",
  "return",
  "static",
  "super",
  "switch",
  "this",
  "throw",
  "true",
  "try",
  "typeof",
  "var",
  "void",
  "while",
  "with",
  "yield",
]);

function capitalise(segment: string): string {
  if (!segment) return "";
  return segment.charAt(0).toUpperCase() + segment.slice(1).toLowerCase();
}

export function snakeToCamel(name: string): string {
  const parts = name.split("_");
  if (parts.length === 0) return "";
  return parts[0] + parts.slice(1).map(capitalise).join("");
}

function isValidJsIdent(name: string): boolean {
  return /^[A-Za-z_$][A-Za-z0-9_$]*$/.test(name);
}

function cmpAscii(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

function quoteStr(value: string): string {
  return JSON.stringify(value);
}

function orderedKeywords(keywords: Record<string, string>): [string, string][] {
  const preferred = ["transparent", "current", "white", "black"];
  const preferredSet = new Set(preferred);
  const head: [string, string][] = preferred
    .filter((k) => Object.hasOwn(keywords, k))
    .map((k) => [k, keywords[k]]);
  const tail: [string, string][] = Object.keys(keywords)
    .filter((k) => !preferredSet.has(k))
    .sort(cmpAscii)
    .map((k) => [k, keywords[k]]);
  return [...head, ...tail];
}

function orderedPalettes(
  palettes: Record<string, Record<string, string>>,
): [string, [string, string][]][] {
  const preferred = ["slate", "gray", "zinc", "blue", "emerald", "amber", "red"];
  const preferredSet = new Set(preferred);
  const names = [
    ...preferred.filter((k) => Object.hasOwn(palettes, k)),
    ...Object.keys(palettes)
      .filter((k) => !preferredSet.has(k))
      .sort(cmpAscii),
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

function expectedParamTypes(fmt: string): readonly string[] {
  switch (fmt) {
    case "space":
    case "px":
    case "int":
    case "opacity":
    case "grid":
    case "span":
    case "ms":
    case "border_w":
      return ["Int"];
    case "rem":
    case "pct":
      return ["Float"];
    case "frac":
      return ["Int", "Int"];
    case "raw":
    case "content":
      return ["String"];
    case "color":
      return ["Color"];
    case "len_var":
      return ["LenVar"];
    default:
      throw new Error(`Unknown param_util fmt: ${fmt}`);
  }
}

function resolveTokenValue(group: string, key: string, tokens: TokensSpec): string {
  const map: Record<string, Record<string, string> | undefined> = {
    radius: tokens.radius,
    shadows: tokens.shadows,
    leading: tokens.leading,
    font_weights: tokens.font_weights,
    tracking: tokens.tracking,
    max_widths: tokens.max_widths,
  };
  const dict = map[group];
  if (!dict) throw new Error(`Unknown token_group: ${group}`);
  if (!Object.hasOwn(dict, key)) {
    throw new Error(`Missing token ${group}.${key} in tailwind-tokens.json`);
  }
  return dict[key];
}

function resolveStaticConsts(
  tokens: TokensSpec,
  catalog: CatalogSpec,
  slotSet: ReadonlySet<string>,
): ResolvedStaticConst[] {
  const checkSlot = (slot: string): void => {
    if (!slotSet.has(slot)) throw new Error(`Dangling slot reference: ${slot}`);
  };
  return catalog.static_consts.map((item) => {
    if (item.atoms && !item.token_group && !item.token_key && !item.slots) {
      if (item.atoms.length === 0) throw new Error(`static_const ${item.name} has empty atoms`);
      for (const a of item.atoms) checkSlot(a.slot);
      return { name: item.name, atoms: item.atoms };
    }
    if (!item.atoms && item.token_group === "text_sizes" && item.token_key && !item.slots) {
      const ts = tokens.text_sizes[item.token_key];
      if (!ts) throw new Error(`Missing text_sizes.${item.token_key} for ${item.name}`);
      checkSlot("font_size");
      checkSlot("line_height");
      return {
        name: item.name,
        atoms: [
          { slot: "font_size", prop: "font-size", value: ts.size },
          { slot: "line_height", prop: "line-height", value: ts.line_height },
        ],
      };
    }
    if (!item.atoms && item.token_group === "transitions" && item.token_key && !item.slots) {
      const props =
        item.token_key === "default_props"
          ? tokens.transitions.default_props
          : item.token_key === "color_props"
            ? tokens.transitions.color_props
            : null;
      if (!props) {
        throw new Error(`Invalid transitions token_key for ${item.name}: ${item.token_key}`);
      }
      checkSlot("trans_prop");
      checkSlot("trans_ease");
      checkSlot("trans_dur");
      return {
        name: item.name,
        atoms: [
          { slot: "trans_prop", prop: "transition-property", value: props },
          {
            slot: "trans_ease",
            prop: "transition-timing-function",
            value: tokens.transitions.ease,
          },
          { slot: "trans_dur", prop: "transition-duration", value: tokens.transitions.duration },
        ],
      };
    }
    if (!item.atoms && item.token_group && item.token_key && item.slots) {
      if (item.slots.length === 0) throw new Error(`static_const ${item.name} has empty slots`);
      const value = resolveTokenValue(item.token_group, item.token_key, tokens);
      const atoms: AtomSpec[] = item.slots.map((sl) => {
        checkSlot(sl.slot);
        return { slot: sl.slot, prop: sl.prop, value };
      });
      return { name: item.name, atoms };
    }
    throw new Error(`Invalid static_const shape for ${item.name}`);
  });
}

function validateCoreSpecs(tokens: TokensSpec, catalog: CatalogSpec): ResolvedStaticConst[] {
  if (tokens.schema_version !== 1) {
    throw new Error(`Unsupported tailwind-tokens.json schema_version: ${tokens.schema_version}`);
  }
  if (catalog.schema_version !== 1) {
    throw new Error(`Unsupported lusx-catalog.json schema_version: ${catalog.schema_version}`);
  }
  if (catalog.catalog_version < 1) {
    throw new Error(`Invalid catalog_version: ${catalog.catalog_version}`);
  }
  if (catalog.slot_order.length === 0) {
    throw new Error("slot_order must not be empty");
  }

  const slotSet = new Set<string>();
  for (const sl of catalog.slot_order) {
    if (!sl.id) throw new Error("Empty slot id in slot_order");
    if (slotSet.has(sl.id)) throw new Error(`Duplicate slot id in slot_order: ${sl.id}`);
    slotSet.add(sl.id);
  }

  const seenNames = new Set<string>();
  const allNames = [
    ...catalog.static_consts.map((x) => x.name),
    ...catalog.param_utils.map((x) => x.name),
    ...catalog.var_setters.map((x) => x.name),
    ...catalog.unsets.map((x) => x.name),
    ...catalog.conditions.map((x) => x.name),
  ];
  for (const name of allNames) {
    if (!name) throw new Error("Empty export name in lusx-catalog.json");
    if (seenNames.has(name)) throw new Error(`Duplicate export name in lusx-catalog.json: ${name}`);
    seenNames.add(name);
  }

  const resolvedStatics = resolveStaticConsts(tokens, catalog, slotSet);

  for (const u of catalog.param_utils) {
    const expected = expectedParamTypes(u.fmt);
    const actual = u.params.map((p) => p.type);
    if (actual.length !== expected.length || actual.some((t, i) => t !== expected[i])) {
      throw new Error(`Param type/arity mismatch for ${u.name} (fmt=${u.fmt})`);
    }
    if (u.targets.length === 0) throw new Error(`param_util ${u.name} has empty targets`);
    for (const t of u.targets) {
      if (!slotSet.has(t.slot)) throw new Error(`Dangling slot reference: ${t.slot}`);
    }
    const hasCond = u.targets.some((t) => t.conditional_non_zero !== undefined);
    if (u.dynamic.supported) {
      if (u.fmt === "len_var" || u.fmt === "border_w" || hasCond) {
        throw new Error(
          `param_util ${u.name} cannot claim dynamic.supported=true with fmt=${u.fmt}`,
        );
      }
    } else if (!u.dynamic.reason) {
      throw new Error(
        `param_util ${u.name} has dynamic.supported=false without a non-empty reason`,
      );
    }
  }

  for (const v of catalog.var_setters) {
    const ok =
      (v.var_kind === "ColorVar" && v.fmt === "color") ||
      (v.var_kind === "LenVar" && (v.fmt === "px" || v.fmt === "rem" || v.fmt === "raw"));
    if (!ok) {
      throw new Error(`Invalid var_setter ${v.name}: var_kind=${v.var_kind}, fmt=${v.fmt}`);
    }
  }

  for (const u of catalog.unsets) {
    if (u.slots.length === 0) throw new Error(`unset ${u.name} has empty slots`);
    for (const sl of u.slots) {
      if (!slotSet.has(sl)) throw new Error(`Dangling slot reference: ${sl}`);
    }
  }

  for (const c of catalog.conditions) {
    switch (c.category) {
      case "pseudo_class":
      case "pseudo_elem":
        if (c.arity !== 0 || !c.selector) throw new Error(`Invalid pseudo condition: ${c.name}`);
        break;
      case "dark":
        if (c.arity !== 0) throw new Error("dark condition must have arity 0");
        break;
      case "breakpoint":
        if (c.arity !== 0 || !c.token_key || !Object.hasOwn(tokens.breakpoints, c.token_key)) {
          throw new Error(`Invalid breakpoint condition: ${c.name}`);
        }
        break;
      case "at_rule":
        if (c.arity < 1 || c.arity > 2) throw new Error(`Invalid at_rule arity for ${c.name}`);
        break;
      case "attr":
        if (c.arity !== 2) throw new Error(`attr condition ${c.name} must have arity 2`);
        break;
      case "attr_preset":
        if (c.arity !== 0 || !c.preset || c.preset.length !== 2) {
          throw new Error(`attr_preset ${c.name} must have arity 0 and 2-item preset`);
        }
        break;
      default:
        throw new Error(`Unknown condition category for ${c.name}: ${c.category}`);
    }
  }

  return resolvedStatics;
}

function sExportPairs(catalog: CatalogSpec): [string, string][] {
  return [
    ...catalog.static_consts.map((x): [string, string] => [snakeToCamel(x.name), x.name]),
    ...catalog.param_utils.map((x): [string, string] => [snakeToCamel(x.name), x.name]),
    ...catalog.unsets.map((x): [string, string] => [snakeToCamel(x.name), x.name]),
    ...catalog.var_setters.map((x): [string, string] => [snakeToCamel(x.name), x.name]),
    ...catalog.conditions.map((x): [string, string] => [snakeToCamel(x.name), x.name]),
  ];
}

function cExportPairs(tokens: TokensSpec): [string, string][] {
  const builtins: [string, string][] = [
    ["toCss", "to_css"],
    ["hex", "hex"],
    ["oklch", "oklch"],
    ["alpha", "alpha"],
    ["var", "var"],
  ];
  const keywords = orderedKeywords(tokens.colors.keywords).map(([k]): [string, string] => [
    snakeToCamel(k),
    k,
  ]);
  const palettes = orderedPalettes(tokens.colors.palettes).flatMap(([pal, shades]) =>
    shades.map(([shade]): [string, string] => {
      const canonical = `${pal}_${shade}`;
      return [snakeToCamel(canonical), canonical];
    }),
  );
  return [...builtins, ...keywords, ...palettes];
}

function varExportPairs(): [string, string][] {
  return [
    ["colorVar", "color_var"],
    ["lenVar", "len_var"],
    ["colorVarName", "color_var_name"],
    ["lenVarName", "len_var_name"],
  ];
}

export function validateTsExports(
  subpath: string,
  pairs: readonly [string, string][],
  allowedReserved: ReadonlySet<string> = new Set(),
): void {
  const seen = new Set<string>();
  for (const [tsName, canonical] of pairs) {
    if (!isValidJsIdent(tsName)) {
      throw new Error(
        `Invalid JS export identifier in lusx-ts/${subpath}: ${tsName} (from ${canonical})`,
      );
    }
    if (JS_RESERVED_WORDS.has(tsName) && !allowedReserved.has(tsName)) {
      throw new Error(
        `Reserved JS keyword export in lusx-ts/${subpath}: ${tsName} (from ${canonical})`,
      );
    }
    if (seen.has(tsName)) {
      throw new Error(
        `Duplicate JS export name in lusx-ts/${subpath}: ${tsName} (from ${canonical})`,
      );
    }
    seen.add(tsName);
  }
}

export function validateSpecsForTs(tokens: TokensSpec, catalog: CatalogSpec): void {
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

function renderCTs(tokens: TokensSpec): string {
  const header = `// Typed color palette and color constructors for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import { __fmt_color_alpha, __fmt_oklch } from "../runtime.ts";
import { colorVarName, type ColorVarValue } from "../var.ts";

export interface ColorValue {
  readonly css: string;
}

export function toCss(color: ColorValue): string {
  return color.css;
}

export function hex(value: string): ColorValue {
  return Object.freeze({ css: value });
}

export function oklch(l: number, ch: number, h: number): ColorValue {
  return Object.freeze({ css: __fmt_oklch(l, ch, h) });
}

export function alpha(color: ColorValue, pct: number): ColorValue {
  return Object.freeze({ css: __fmt_color_alpha(color.css, pct) });
}

function _var(token: ColorVarValue): ColorValue {
  return Object.freeze({ css: \`var(\${colorVarName(token)})\` });
}

export { _var as var };`;

  const kwSection =
    "// Base Keywords\n" +
    orderedKeywords(tokens.colors.keywords)
      .map(
        ([k, v]) =>
          `export const ${snakeToCamel(k)}: ColorValue = /* @__PURE__ */ Object.freeze({ css: ${quoteStr(v)} });`,
      )
      .join("\n");

  const palSections = orderedPalettes(tokens.colors.palettes).map(([pal, shades]) => {
    const items = shades.map(
      ([shade, val]) =>
        `export const ${snakeToCamel(`${pal}_${shade}`)}: ColorValue = /* @__PURE__ */ Object.freeze({ css: ${quoteStr(val)} });`,
    );
    return `// ${capitalise(pal)}\n${items.join("\n")}`;
  });

  return `${[header, kwSection, ...palSections].join("\n\n")}\n`;
}

function renderCDts(tokens: TokensSpec): string {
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

function tsTypeForParam(paramType: string): string {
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

function tsImplTypeForParam(paramType: string): string {
  switch (paramType) {
    case "Int":
    case "Float":
      return "number";
    case "String":
      return "string";
    case "Color":
      return "ColorValue";
    case "LenVar":
      return "LenVarValue";
    default:
      return "string";
  }
}

function renderAtomObj(a: AtomSpec): string {
  return `{ $: "atom", slot: ${quoteStr(a.slot)}, prop: ${quoteStr(a.prop)}, value: ${quoteStr(a.value)} }`;
}

function valueExprForTsParam(u: ParamUtilSpec): string {
  const p0 = u.params[0] ? snakeToCamel(u.params[0].name) : "n";
  const p1 = u.params[1] ? snakeToCamel(u.params[1].name) : "den";
  switch (u.fmt) {
    case "space":
      return `fmtSpace(${p0})`;
    case "px":
    case "border_w":
      return `fmtPx(${p0})`;
    case "rem":
      return `fmtRem(${p0})`;
    case "pct":
      return `fmtPct(${p0})`;
    case "frac":
      return `fmtFrac(${p0}, ${p1})`;
    case "raw":
      return `fmtRaw(${p0})`;
    case "int":
      return `fmtInt(${p0})`;
    case "ms":
      return `fmtMs(${p0})`;
    case "color":
      return `fmtColor(${p0})`;
    case "opacity":
      return `fmtOpacity(${p0})`;
    case "grid":
      return `fmtGrid(${p0})`;
    case "span":
      return `fmtSpan(${p0})`;
    case "content":
      return `fmtContent(${p0})`;
    case "len_var":
      return `\`var(\${lenVarName(${p0})})\``;
    default:
      return p0;
  }
}

function renderSStaticConst(sc: ResolvedStaticConst): string {
  const tsName = snakeToCamel(sc.name);
  if (sc.atoms.length === 1) {
    return `export const ${tsName}: Decl = /* @__PURE__ */ Object.freeze<Decl>(${renderAtomObj(sc.atoms[0])});`;
  }
  const items = sc.atoms.map(renderAtomObj).join(", ");
  return `export const ${tsName}: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [${items}] });`;
}

function renderSParamUtil(u: ParamUtilSpec): string {
  const tsName = snakeToCamel(u.name);
  const sig = u.params
    .map((p) => `${snakeToCamel(p.name)}: ${tsImplTypeForParam(p.type)}`)
    .join(", ");
  const valExpr = valueExprForTsParam(u);

  if (u.fmt === "border_w") {
    const p0 = snakeToCamel(u.params[0].name);
    const zeroAtoms = u.targets
      .filter((t) => t.conditional_non_zero === undefined)
      .map((t) => `{ $: "atom", slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, value: v }`)
      .join(", ");
    const nonZeroAtoms = u.targets
      .map((t) =>
        t.conditional_non_zero === undefined
          ? `{ $: "atom", slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, value: v }`
          : `{ $: "atom", slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, value: ${quoteStr(t.conditional_non_zero)} }`,
      )
      .join(", ");
    return `export function ${tsName}(${sig}): Decl {\n  const v = ${valExpr};\n  return ${p0} === 0 ? { $: "many", items: [${zeroAtoms}] } : { $: "many", items: [${nonZeroAtoms}] };\n}`;
  }

  if (u.targets.length === 1) {
    const t = u.targets[0];
    return `export function ${tsName}(${sig}): Decl {\n  return { $: "atom", slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, value: ${valExpr} };\n}`;
  }

  const atoms = u.targets
    .map((t) => `{ $: "atom", slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, value: v }`)
    .join(", ");
  return `export function ${tsName}(${sig}): Decl {\n  const v = ${valExpr};\n  return { $: "many", items: [${atoms}] };\n}`;
}

function renderSUnset(u: UnsetSpec): string {
  const tsName = snakeToCamel(u.name);
  const slots = u.slots.map(quoteStr).join(", ");
  return `export const ${tsName}: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: [${slots}] });`;
}

function renderSVarSetter(v: VarSetterSpec): string {
  const tsName = snakeToCamel(v.name);
  if (v.var_kind === "ColorVar" && v.fmt === "color") {
    return `export function ${tsName}(token: ColorVarValue, val: ColorValue): Decl {\n  return { $: "var", name: colorVarName(token), value: fmtColor(val) };\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "px") {
    return `export function ${tsName}(token: LenVarValue, px: number): Decl {\n  return { $: "var", name: lenVarName(token), value: fmtPx(px) };\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "rem") {
    return `export function ${tsName}(token: LenVarValue, rem: number): Decl {\n  return { $: "var", name: lenVarName(token), value: fmtRem(rem) };\n}`;
  }
  if (v.var_kind === "LenVar" && v.fmt === "raw") {
    return `export function ${tsName}(token: LenVarValue, raw: string): Decl {\n  return { $: "var", name: lenVarName(token), value: fmtRaw(raw) };\n}`;
  }
  return "";
}

function renderSCondition(c: ConditionSpec): string {
  const tsName = snakeToCamel(c.name);
  if (c.category === "attr_preset" && c.preset) {
    return `export function ${tsName}(decls: readonly Decl[]): Decl {\n  return { $: "cond", cond: { kind: ${quoteStr(c.kind)}, name: ${quoteStr(c.preset[0])}, value: ${quoteStr(c.preset[1])} }, decls };\n}`;
  }
  if (c.arity === 0) {
    return `export function ${tsName}(decls: readonly Decl[]): Decl {\n  return { $: "cond", cond: { kind: ${quoteStr(c.kind)} }, decls };\n}`;
  }
  if (c.arity === 1) {
    return `export function ${tsName}(query: string, decls: readonly Decl[]): Decl {\n  return { $: "cond", cond: { kind: ${quoteStr(c.kind)}, query }, decls };\n}`;
  }
  if (c.category === "at_rule" && c.arity === 2) {
    return `export function ${tsName}(name: string, query: string, decls: readonly Decl[]): Decl {\n  return { $: "cond", cond: { kind: ${quoteStr(c.kind)}, name, query }, decls };\n}`;
  }
  if (c.arity === 2) {
    return `export function ${tsName}(name: string, value: string, decls: readonly Decl[]): Decl {\n  return { $: "cond", cond: { kind: ${quoteStr(c.kind)}, name, value }, decls };\n}`;
  }
  return "";
}

function renderSTs(resolvedStatics: readonly ResolvedStaticConst[], catalog: CatalogSpec): string {
  const header = `// Atomic CSS declarations, conditions, theme variable setters, and \`unset*\`
// tombstones for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import type { Decl } from "../compiler/ir.ts";
import {
  __fmt_color as fmtColor,
  __fmt_content as fmtContent,
  __fmt_frac as fmtFrac,
  __fmt_grid as fmtGrid,
  __fmt_int as fmtInt,
  __fmt_ms as fmtMs,
  __fmt_opacity as fmtOpacity,
  __fmt_pct as fmtPct,
  __fmt_px as fmtPx,
  __fmt_raw as fmtRaw,
  __fmt_rem as fmtRem,
  __fmt_space as fmtSpace,
  __fmt_span as fmtSpan,
} from "../runtime.ts";
import { colorVarName, lenVarName, type ColorVarValue, type LenVarValue } from "../var.ts";
import type { ColorValue } from "./c.ts";`;

  const statics = resolvedStatics.map(renderSStaticConst);
  const params = catalog.param_utils.map(renderSParamUtil);
  const unsets = catalog.unsets.map(renderSUnset);
  const setters = catalog.var_setters.map(renderSVarSetter);
  const conds = catalog.conditions.map(renderSCondition);

  return `${[header, statics.join("\n"), ...params, unsets.join("\n"), ...setters, ...conds].join("\n\n")}\n`;
}

function renderSDts(catalog: CatalogSpec): string {
  const header = `// Atomic CSS declarations, conditions, theme variable setters, and \`unset*\`
// tombstones for \`lusx-ts\` (TypeScript).
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.
import type { Color, ColorVar, Decl, LenVar } from "../types.d.ts";`;

  const staticLines = catalog.static_consts.map(
    (sc) => `export declare const ${snakeToCamel(sc.name)}: Decl;`,
  );
  const paramLines = catalog.param_utils.map((u) => {
    const sig = u.params
      .map((p) => `${snakeToCamel(p.name)}: ${tsTypeForParam(p.type)}`)
      .join(", ");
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
    if (c.arity === 1) {
      return `export declare function ${tsName}(query: string, decls: readonly Decl[]): Decl;`;
    }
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

function renderMetaTs(tokens: TokensSpec, catalog: CatalogSpec): string {
  const slotIndexEntries = catalog.slot_order
    .map((sl, idx) => `  [${quoteStr(sl.id)}, ${idx + 1}],`)
    .join("\n");
  const shorthandEntries = catalog.slot_order
    .filter((sl) => sl.shorthand)
    .map((sl) => `  ${quoteStr(sl.id)},`)
    .join("\n");

  const pseudoClassKinds = new Set(
    catalog.conditions.filter((c) => c.category === "pseudo_class").map((c) => c.kind),
  );
  const pseudoClassEntries: string[] = [];
  for (const [kind, sel, subId] of [
    ["link", ":link", 1],
    ["visited", ":visited", 2],
  ] as const) {
    if (!pseudoClassKinds.has(kind)) {
      pseudoClassEntries.push(`  [${quoteStr(kind)}, [${quoteStr(sel)}, ${subId}]],`);
    }
  }
  for (const c of catalog.conditions) {
    if (c.category === "pseudo_class") {
      pseudoClassEntries.push(
        `  [${quoteStr(c.kind)}, [${quoteStr(c.selector ?? "")}, ${c.tier - 300}]],`,
      );
    }
  }

  const pseudoElemEntries = catalog.conditions
    .filter((c) => c.category === "pseudo_elem")
    .map((c) => `  [${quoteStr(c.kind)}, [${quoteStr(c.selector ?? "")}, ${c.tier - 400}]],`)
    .join("\n");

  const bpEntries = catalog.conditions
    .filter((c) => c.category === "breakpoint" && c.token_key)
    .map((c) => {
      const bw = tokens.breakpoints[c.token_key!];
      return `  [${quoteStr(c.kind)}, [${quoteStr(c.kind)}, ${c.tier}, ${quoteStr(`(min-width: ${bw})`)}]],`;
    })
    .join("\n");

  return `// Lightweight generated slot & condition metadata for \`fold\` and uncompiled fallback.
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.

export const CATALOG_VERSION = ${catalog.catalog_version};

export const SLOT_INDEX: ReadonlyMap<string, number> = new Map([
${slotIndexEntries}
]);

export const SHORTHAND_SLOTS: ReadonlySet<string> = new Set([
${shorthandEntries}
]);

export const PSEUDO_CLASS_META: ReadonlyMap<string, readonly [selector: string, subId: number]> = new Map([
${pseudoClassEntries.join("\n")}
]);

export const PSEUDO_ELEM_META: ReadonlyMap<string, readonly [selector: string, subId: number]> = new Map([
${pseudoElemEntries}
]);

export const BREAKPOINT_META: ReadonlyMap<string, readonly [kind: string, tier: number, query: string]> = new Map([
${bpEntries}
]);

export function slotOrderIndex(slotId: string): number {
  if (slotId.startsWith("var:")) return 9999;
  return SLOT_INDEX.get(slotId) ?? 9999;
}

export function isShorthandSlot(slotId: string): boolean {
  return SHORTHAND_SLOTS.has(slotId);
}

export function breakpointQuery(kind: string): string | undefined {
  return BREAKPOINT_META.get(kind)?.[2];
}

export function breakpointHeader(kind: string): string | undefined {
  const q = BREAKPOINT_META.get(kind)?.[2];
  return q !== undefined ? \`@media \${q}\` : undefined;
}
`;
}

function renderCatalogTs(
  tokens: TokensSpec,
  catalog: CatalogSpec,
  resolvedStatics: readonly ResolvedStaticConst[],
): string {
  const slotOrderEntries = catalog.slot_order
    .map(
      (sl, idx) => `  { id: ${quoteStr(sl.id)}, shorthand: ${sl.shorthand}, order: ${idx + 1} },`,
    )
    .join("\n");

  const staticEntries = resolvedStatics
    .map((sc) => {
      const atoms = sc.atoms
        .map(
          (a) =>
            `{ slot: ${quoteStr(a.slot)}, prop: ${quoteStr(a.prop)}, value: ${quoteStr(a.value)} }`,
        )
        .join(", ");
      return `  [${quoteStr(sc.name)}, [${atoms}]],`;
    })
    .join("\n");

  const unsetEntries = catalog.unsets
    .map((u) => `  [${quoteStr(u.name)}, [${u.slots.map(quoteStr).join(", ")}]],`)
    .join("\n");

  const paramEntries = catalog.param_utils
    .map((u) => {
      const params = u.params.map((p) => quoteStr(p.type)).join(", ");
      const targets = u.targets
        .map((t) =>
          t.conditional_non_zero !== undefined
            ? `{ slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)}, conditionalNonZero: ${quoteStr(t.conditional_non_zero)} }`
            : `{ slot: ${quoteStr(t.slot)}, prop: ${quoteStr(t.prop)} }`,
        )
        .join(", ");
      const reason = u.dynamic.reason !== undefined ? quoteStr(u.dynamic.reason) : "undefined";
      return `  [${quoteStr(u.name)}, { name: ${quoteStr(u.name)}, params: [${params}], fmt: ${quoteStr(u.fmt)}, targets: [${targets}], dynamicSupported: ${u.dynamic.supported}, exclusionReason: ${reason} }],`;
    })
    .join("\n");

  const varSetterEntries = catalog.var_setters
    .map(
      (v) =>
        `  [${quoteStr(v.name)}, { name: ${quoteStr(v.name)}, varKind: ${quoteStr(v.var_kind)}, fmt: ${quoteStr(v.fmt)} }],`,
    )
    .join("\n");

  const condEntries = catalog.conditions
    .map((c) => {
      const query =
        c.category === "breakpoint" && c.token_key
          ? `(min-width: ${tokens.breakpoints[c.token_key]})`
          : "";
      const preset =
        c.preset && c.preset.length === 2
          ? `[${quoteStr(c.preset[0])}, ${quoteStr(c.preset[1])}]`
          : "undefined";
      return `  [${quoteStr(c.name)}, { name: ${quoteStr(c.name)}, kind: ${quoteStr(c.kind)}, category: ${quoteStr(c.category)}, selector: ${quoteStr(c.selector ?? "")}, query: ${quoteStr(query)}, tier: ${c.tier}, arity: ${c.arity}, preset: ${preset} }],`;
    })
    .join("\n");

  const colorEntries = [
    ...orderedKeywords(tokens.colors.keywords).map(
      ([k, v]) => `  [${quoteStr(k)}, ${quoteStr(v)}],`,
    ),
    ...orderedPalettes(tokens.colors.palettes).flatMap(([pal, shades]) =>
      shades.map(([shade, val]) => `  [${quoteStr(`${pal}_${shade}`)}, ${quoteStr(val)}],`),
    ),
  ].join("\n");

  return `// Single-source-of-truth compiler catalog generated from \`packages/lusx/spec/lusx-catalog.json\`
// + \`packages/lusx/spec/tailwind-tokens.json\`. DO NOT EDIT BY HAND.
import {
  fmtColorAlpha,
  fmtContent,
  fmtFrac,
  fmtGrid,
  fmtInt,
  fmtMs,
  fmtOklch,
  fmtOpacity,
  fmtPct,
  fmtPx,
  fmtRem,
  fmtSpace,
  fmtSpan,
  normalizeVarName,
} from "../compiler/fmt.ts";
import type { Condition, Decl, FmtKind, ParamType, SimpleConditionKind } from "../compiler/ir.ts";
export {
  CATALOG_VERSION,
  SLOT_INDEX,
  SHORTHAND_SLOTS,
  breakpointHeader,
  breakpointQuery,
  isShorthandSlot,
  slotOrderIndex,
} from "./meta.ts";

export interface SlotSpec {
  readonly id: string;
  readonly shorthand: boolean;
  readonly order: number;
}

export interface AtomSpec {
  readonly slot: string;
  readonly prop: string;
  readonly value: string;
}

export interface TargetSpec {
  readonly slot: string;
  readonly prop: string;
  readonly conditionalNonZero?: string;
}

export interface ParamUtilSpec {
  readonly name: string;
  readonly params: readonly ParamType[];
  readonly fmt: FmtKind;
  readonly targets: readonly TargetSpec[];
  readonly dynamicSupported: boolean;
  readonly exclusionReason: string | undefined;
}

export interface DynamicRecipe {
  readonly name: string;
  readonly params: readonly ParamType[];
  readonly fmt: FmtKind;
  readonly targets: readonly { readonly slot: string; readonly prop: string }[];
}

export interface VarSetterSpec {
  readonly name: string;
  readonly varKind: "ColorVar" | "LenVar";
  readonly fmt: FmtKind;
}

export interface ConditionSpec {
  readonly name: string;
  readonly kind: string;
  readonly category:
    | "pseudo_class"
    | "pseudo_elem"
    | "dark"
    | "breakpoint"
    | "at_rule"
    | "attr"
    | "attr_preset";
  readonly selector: string;
  readonly query: string;
  readonly tier: number;
  readonly arity: number;
  readonly preset: readonly [string, string] | undefined;
}

export type ParamArg =
  | { readonly $: "int"; readonly value: number }
  | { readonly $: "float"; readonly value: number }
  | { readonly $: "string"; readonly value: string }
  | { readonly $: "var_name"; readonly value: string };

export type CArg =
  | { readonly $: "string"; readonly value: string }
  | { readonly $: "int"; readonly value: number }
  | { readonly $: "float"; readonly value: number };

export const SLOT_ORDER: readonly SlotSpec[] = [
${slotOrderEntries}
];

export const STATIC_CONSTS: ReadonlyMap<string, readonly AtomSpec[]> = new Map([
${staticEntries}
]);

export const UNSETS: ReadonlyMap<string, readonly string[]> = new Map([
${unsetEntries}
]);

export const PARAM_UTILS: ReadonlyMap<string, ParamUtilSpec> = new Map([
${paramEntries}
]);

export const VAR_SETTERS: ReadonlyMap<string, VarSetterSpec> = new Map([
${varSetterEntries}
]);

export const CONDITIONS: ReadonlyMap<string, ConditionSpec> = new Map([
${condEntries}
]);

export const COLORS: ReadonlyMap<string, string> = new Map([
${colorEntries}
]);

export function lookupStatic(name: string): readonly AtomSpec[] | undefined {
  return STATIC_CONSTS.get(name);
}

export function lookupUnset(name: string): readonly string[] | undefined {
  return UNSETS.get(name);
}

export function lookupParamUtil(name: string): ParamUtilSpec | undefined {
  return PARAM_UTILS.get(name);
}

export function lookupDynamicExclusion(name: string): string | undefined {
  const spec = PARAM_UTILS.get(name);
  return spec && !spec.dynamicSupported ? spec.exclusionReason : undefined;
}

export function lookupDynamicRecipe(name: string): DynamicRecipe | undefined {
  const spec = PARAM_UTILS.get(name);
  if (!spec || !spec.dynamicSupported) return undefined;
  return {
    name: spec.name,
    params: spec.params,
    fmt: spec.fmt,
    targets: spec.targets,
  };
}

export function lookupVarSetter(name: string): VarSetterSpec | undefined {
  return VAR_SETTERS.get(name);
}

export function lookupCondition(name: string): ConditionSpec | undefined {
  return CONDITIONS.get(name);
}

export function evalStaticConst(name: string): Decl | undefined {
  const atoms = STATIC_CONSTS.get(name);
  if (!atoms) return undefined;
  if (atoms.length === 1) {
    const a = atoms[0];
    return { $: "atom", slot: a.slot, prop: a.prop, value: a.value };
  }
  return {
    $: "many",
    items: atoms.map((a) => ({ $: "atom", slot: a.slot, prop: a.prop, value: a.value })),
  };
}

export function evalUnset(name: string): Decl | undefined {
  const slots = UNSETS.get(name);
  return slots ? { $: "unset", slots } : undefined;
}

export function evalSConst(name: string): Decl | undefined {
  return evalStaticConst(name) ?? evalUnset(name);
}

export function evalCConst(name: string): string | undefined {
  return COLORS.get(name);
}

export function evalCCall(
  name: string,
  args: readonly CArg[],
): { readonly ok: true; readonly value: string } | { readonly ok: false; readonly error: string } {
  if (name === "hex" && args.length === 1 && args[0].$ === "string") {
    return { ok: true, value: args[0].value };
  }
  if (
    name === "oklch" &&
    args.length === 3 &&
    args[0].$ === "float" &&
    args[1].$ === "float" &&
    args[2].$ === "float"
  ) {
    return { ok: true, value: fmtOklch(args[0].value, args[1].value, args[2].value) };
  }
  if (name === "alpha" && args.length === 2 && args[0].$ === "string" && args[1].$ === "int") {
    return { ok: true, value: fmtColorAlpha(args[0].value, args[1].value) };
  }
  if (name === "var" && args.length === 1 && args[0].$ === "string") {
    return { ok: true, value: \`var(\${normalizeVarName(args[0].value)})\` };
  }
  return { ok: false, error: \`Invalid c.\${name} call\` };
}

function formatStaticParamValue(fmt: FmtKind, args: readonly ParamArg[]): string | undefined {
  switch (fmt) {
    case "space":
      return args.length === 1 && args[0].$ === "int" ? fmtSpace(args[0].value) : undefined;
    case "px":
    case "border_w":
      return args.length === 1 && args[0].$ === "int" ? fmtPx(args[0].value) : undefined;
    case "rem":
      return args.length === 1 && args[0].$ === "float" ? fmtRem(args[0].value) : undefined;
    case "pct":
      return args.length === 1 && args[0].$ === "float" ? fmtPct(args[0].value) : undefined;
    case "frac":
      return args.length === 2 && args[0].$ === "int" && args[1].$ === "int"
        ? fmtFrac(args[0].value, args[1].value)
        : undefined;
    case "raw":
    case "color":
      return args.length === 1 && args[0].$ === "string" ? args[0].value : undefined;
    case "int":
      return args.length === 1 && args[0].$ === "int" ? fmtInt(args[0].value) : undefined;
    case "ms":
      return args.length === 1 && args[0].$ === "int" ? fmtMs(args[0].value) : undefined;
    case "opacity":
      return args.length === 1 && args[0].$ === "int" ? fmtOpacity(args[0].value) : undefined;
    case "grid":
      return args.length === 1 && args[0].$ === "int" ? fmtGrid(args[0].value) : undefined;
    case "span":
      return args.length === 1 && args[0].$ === "int" ? fmtSpan(args[0].value) : undefined;
    case "content":
      return args.length === 1 && args[0].$ === "string" ? fmtContent(args[0].value) : undefined;
    case "len_var":
      return args.length === 1 && args[0].$ === "var_name"
        ? \`var(\${normalizeVarName(args[0].value)})\`
        : undefined;
  }
}

export function evalStaticParam(
  name: string,
  args: readonly ParamArg[],
): { readonly ok: true; readonly value: Decl } | { readonly ok: false; readonly error: string } {
  const paramSpec = PARAM_UTILS.get(name);
  if (paramSpec) {
    const val = formatStaticParamValue(paramSpec.fmt, args);
    if (val === undefined) return { ok: false, error: \`Invalid arguments for s.\${name}\` };
    if (paramSpec.fmt === "border_w") {
      const isZero = args[0].$ === "int" && args[0].value === 0;
      const items: Decl[] = [];
      for (const t of paramSpec.targets) {
        if (t.conditionalNonZero === undefined) {
          items.push({ $: "atom", slot: t.slot, prop: t.prop, value: val });
        } else if (!isZero) {
          items.push({ $: "atom", slot: t.slot, prop: t.prop, value: t.conditionalNonZero });
        }
      }
      return { ok: true, value: { $: "many", items } };
    }
    if (paramSpec.targets.length === 1) {
      const t = paramSpec.targets[0];
      return { ok: true, value: { $: "atom", slot: t.slot, prop: t.prop, value: val } };
    }
    return {
      ok: true,
      value: {
        $: "many",
        items: paramSpec.targets.map((t) => ({ $: "atom", slot: t.slot, prop: t.prop, value: val })),
      },
    };
  }

  const setter = VAR_SETTERS.get(name);
  if (setter) {
    if (args.length === 2 && args[0].$ === "var_name") {
      const vn = normalizeVarName(args[0].value);
      const a1 = args[1];
      if (setter.varKind === "ColorVar" && setter.fmt === "color" && a1.$ === "string") {
        return { ok: true, value: { $: "var", name: vn, value: a1.value } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "px" && a1.$ === "int") {
        return { ok: true, value: { $: "var", name: vn, value: fmtPx(a1.value) } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "rem" && a1.$ === "float") {
        return { ok: true, value: { $: "var", name: vn, value: fmtRem(a1.value) } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "raw" && a1.$ === "string") {
        return { ok: true, value: { $: "var", name: vn, value: a1.value } };
      }
    }
    return { ok: false, error: \`Invalid arguments for s.\${name}\` };
  }

  return { ok: false, error: \`Unknown s.\${name} utility\` };
}

export function evalCondition(
  name: string,
  args: readonly string[],
  children: readonly Decl[],
): { readonly ok: true; readonly value: Condition; readonly decl: Decl } | { readonly ok: false; readonly error: string } {
  const spec = CONDITIONS.get(name);
  if (!spec) return { ok: false, error: \`Unknown condition s.\${name}\` };

  let cond: Condition;
  if (spec.category === "attr_preset" && spec.preset) {
    if (args.length !== 0) return { ok: false, error: \`Invalid arguments for s.\${name}\` };
    cond =
      spec.kind === "data"
        ? { kind: "data", name: spec.preset[0], value: spec.preset[1] }
        : { kind: "aria", name: spec.preset[0], value: spec.preset[1] };
  } else if (spec.arity === 0) {
    if (args.length !== 0) return { ok: false, error: \`Invalid arguments for s.\${name}\` };
    cond = { kind: spec.kind as SimpleConditionKind };
  } else if (spec.arity === 1) {
    if (args.length !== 1) return { ok: false, error: \`Invalid arguments for s.\${name}\` };
    cond = { kind: "media", query: args[0] };
  } else if (spec.arity === 2) {
    if (args.length !== 2) return { ok: false, error: \`Invalid arguments for s.\${name}\` };
    if (spec.kind === "container") {
      cond = { kind: "container", name: args[0], query: args[1] };
    } else if (spec.kind === "data") {
      cond = { kind: "data", name: args[0], value: args[1] };
    } else if (spec.kind === "aria") {
      cond = { kind: "aria", name: args[0], value: args[1] };
    } else {
      return { ok: false, error: \`Unsupported condition: \${name}\` };
    }
  } else {
    return { ok: false, error: \`Unsupported condition: \${name}\` };
  }

  return { ok: true, value: cond, decl: { $: "cond", cond, decls: children } };
}
`;
}

function renderNameMap(exportName: string, pairs: readonly [string, string][]): string {
  const entries = pairs
    .map(([tsName, canonical]) => `  ${tsName}: ${quoteStr(canonical)},`)
    .join("\n");
  return `export const ${exportName}: Readonly<Record<string, string | undefined>> = Object.freeze(\n  Object.assign(Object.create(null) as Record<string, string>, {\n${entries}\n  }),\n);`;
}

function renderNamesTs(tokens: TokensSpec, catalog: CatalogSpec): string {
  const header = `// Canonical name lookup tables for TypeScript \`lusx-ts\` extraction.
// GENERATED FROM \`packages/lusx/spec/lusx-catalog.json\` + \`tailwind-tokens.json\` — DO NOT EDIT BY HAND.`;
  return `${[
    header,
    renderNameMap("JS_S_TO_CANONICAL", sExportPairs(catalog)),
    renderNameMap("JS_C_TO_CANONICAL", cExportPairs(tokens)),
    renderNameMap("JS_VAR_TO_CANONICAL", varExportPairs()),
  ].join("\n\n")}\n`;
}

export function generateAll(
  tokens: TokensSpec,
  catalog: CatalogSpec,
): { readonly path: string; readonly content: string }[] {
  const resolvedStatics = validateCoreSpecs(tokens, catalog);
  validateSpecsForTs(tokens, catalog);
  return [
    { path: OUT_PATHS.cTs, content: renderCTs(tokens) },
    { path: OUT_PATHS.cDts, content: renderCDts(tokens) },
    { path: OUT_PATHS.sTs, content: renderSTs(resolvedStatics, catalog) },
    { path: OUT_PATHS.sDts, content: renderSDts(catalog) },
    { path: OUT_PATHS.metaTs, content: renderMetaTs(tokens, catalog) },
    { path: OUT_PATHS.catalogTs, content: renderCatalogTs(tokens, catalog, resolvedStatics) },
    { path: OUT_PATHS.namesTs, content: renderNamesTs(tokens, catalog) },
  ];
}

function main(): void {
  const args = process.argv.slice(2);
  let mode: "write" | "check" | "dry-run" = "write";
  if (args.length === 1 && args[0] === "--check") mode = "check";
  else if (args.length === 1 && args[0] === "--dry-run") mode = "dry-run";
  else if (args.length > 0) {
    console.error("[lusx-ts gen] Usage: node scripts/gen.ts [--check | --dry-run]");
    process.exit(1);
  }

  const tokens = JSON.parse(fs.readFileSync(tokensPath, "utf8")) as TokensSpec;
  const catalog = JSON.parse(fs.readFileSync(catalogPath, "utf8")) as CatalogSpec;
  const files = generateAll(tokens, catalog);

  if (mode === "dry-run") {
    console.log(`[lusx-ts gen] dry-run ok: validated specs and rendered ${files.length} files`);
    return;
  }

  if (mode === "check") {
    const drifted: string[] = [];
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
