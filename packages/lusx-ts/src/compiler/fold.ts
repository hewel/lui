// Pure TypeScript declaration folder, rule metadata builder, and stylesheet renderer.
import {
  BREAKPOINT_META,
  PSEUDO_CLASS_META,
  PSEUDO_ELEM_META,
  isShorthandSlot,
  slotOrderIndex,
} from "../generated/meta.ts";
import { hashClass } from "./hash.ts";
import type { Condition, DarkMode, Decl, RuleMeta } from "./ir.ts";

export type FoldSlot =
  | { readonly kind: "static"; readonly cls: string }
  | { readonly kind: "tombstone" };

export interface FoldResult {
  readonly slots: readonly (readonly [string, FoldSlot])[];
  readonly rules: ReadonlyMap<string, RuleMeta>;
}

const MAX_RULE_CACHE_SIZE = 50_000;
const ruleMetaCache = new Map<string, RuleMeta>();

function cmpCodeUnit(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

function escapeCondSegment(s: string): string {
  let backslashes = 0;
  let out = "";
  let chunkStart = 0;
  let dirty = false;

  for (let i = 0; i < s.length; i++) {
    const ch = s.charCodeAt(i);
    if (ch === 0x5c /* \ */) {
      if (!dirty) {
        out = s.slice(0, i);
        dirty = true;
      } else if (backslashes === 0 && chunkStart < i) {
        out += s.slice(chunkStart, i);
      }
      backslashes++;
      chunkStart = i + 1;
    } else if (ch === 0x3e /* > */ || ch === 0x7c /* | */) {
      if (!dirty) {
        out = s.slice(0, i);
        dirty = true;
      } else if (chunkStart < i) {
        out += s.slice(chunkStart, i);
      }
      if (backslashes > 0) {
        out += "\\".repeat(backslashes * 2);
        backslashes = 0;
      }
      out += ch === 0x3e ? "\\>" : "\\|";
      chunkStart = i + 1;
    } else if (backslashes > 0) {
      out += "\\".repeat(backslashes);
      backslashes = 0;
      chunkStart = i;
    }
  }

  if (!dirty) return s;
  if (chunkStart < s.length) out += s.slice(chunkStart);
  if (backslashes > 0) out += "\\".repeat(backslashes * 2);
  return out;
}

function conditionSegment(c: Condition): string {
  switch (c.kind) {
    case "media":
      return `media:${escapeCondSegment(c.query)}`;
    case "container":
      return `container:${escapeCondSegment(c.name)}:${escapeCondSegment(c.query)}`;
    case "data":
      return `data:${escapeCondSegment(c.name)}=${escapeCondSegment(c.value)}`;
    case "aria":
      return `aria:${escapeCondSegment(c.name)}=${escapeCondSegment(c.value)}`;
    default:
      return c.kind;
  }
}

export function conditionKey(conds: readonly Condition[]): string {
  if (conds.length === 0) return "";
  if (conds.length === 1) return conditionSegment(conds[0]);
  let out = conditionSegment(conds[0]);
  for (let i = 1; i < conds.length; i++) {
    out += `>${conditionSegment(conds[i])}`;
  }
  return out;
}

export function makeSlotKey(conds: readonly Condition[], slotId: string): string {
  const ck = conditionKey(conds);
  return ck === "" ? slotId : `${ck}|${slotId}`;
}

function escapeAttrValue(value: string): string {
  return value.replaceAll("\\", "\\\\").replaceAll('"', '\\"');
}

function darkModeCacheKey(darkMode: DarkMode): string {
  switch (darkMode.kind) {
    case "media":
      return "m";
    case "class":
      return "c";
    case "selector":
      return `s:${darkMode.selector}`;
  }
}

interface AtRuleItem {
  readonly header: string;
  readonly tier: number;
}

export function computeRuleMeta(
  conds: readonly Condition[],
  slotId: string,
  prop: string,
  value: string,
  darkMode: DarkMode,
): RuleMeta {
  const ck = conditionKey(conds);
  const cacheKey = `${darkModeCacheKey(darkMode)}\0${ck}\0${slotId}\0${prop}\0${value}`;
  const cached = ruleMetaCache.get(cacheKey);
  if (cached !== undefined) return cached;

  const canonicalKey = `${ck}|${prop}|${value}`;
  const cls = hashClass(canonicalKey);
  const slotKey = ck === "" ? slotId : `${ck}|${slotId}`;
  const slotOrder = slotOrderIndex(slotId);

  let outerTier = prop.startsWith("--") ? 0 : isShorthandSlot(slotId) ? 100 : 200;
  let subTier = 0;

  let css: string;
  if (conds.length === 0) {
    css = `.${cls}{${prop}:${value}}`;
  } else {
    const atRules: AtRuleItem[] = [];
    const ancestorPrefixes: string[] = [];
    const attrSelectors: string[] = [];
    const pseudoClasses: [string, number][] = [];
    const pseudoElements: string[] = [];

    for (const cond of conds) {
      const pc = PSEUDO_CLASS_META.get(cond.kind);
      if (pc !== undefined) {
        const [sel, subId] = pc;
        const t = 300 + subId;
        if (outerTier < 300) {
          outerTier = t;
        } else if (outerTier < 500) {
          if (t > outerTier) outerTier = t;
        } else if (t > subTier) {
          subTier = t;
        }
        pseudoClasses.push([sel, subId]);
        continue;
      }

      if (cond.kind === "data" || cond.kind === "aria") {
        const attrName = `${cond.kind}-${cond.name}`;
        const sel =
          cond.value === "" ? `[${attrName}]` : `[${attrName}="${escapeAttrValue(cond.value)}"]`;
        if (outerTier < 350) {
          outerTier = 350;
        } else if (outerTier >= 500 && 350 > subTier) {
          subTier = 350;
        }
        attrSelectors.push(sel);
        continue;
      }

      const pe = PSEUDO_ELEM_META.get(cond.kind);
      if (pe !== undefined) {
        const [sel, subId] = pe;
        const t = 400 + subId;
        if (outerTier < 400) {
          outerTier = t;
        } else if (outerTier >= 500 && t > subTier) {
          subTier = t;
        }
        pseudoElements.push(sel);
        continue;
      }

      if (cond.kind === "dark") {
        if (darkMode.kind === "media") {
          if (outerTier < 505) {
            if (outerTier >= 300 && outerTier > subTier) subTier = outerTier;
            outerTier = 505;
          }
          atRules.push({ header: "@media (prefers-color-scheme: dark)", tier: 505 });
        } else {
          const prefix = darkMode.kind === "class" ? ".dark " : `${darkMode.selector} `;
          if (outerTier < 370) {
            outerTier = 370;
          } else if (outerTier >= 500 && 370 > subTier) {
            subTier = 370;
          }
          ancestorPrefixes.push(prefix);
        }
        continue;
      }

      if (cond.kind === "media") {
        if (outerTier < 600) {
          if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
          outerTier = 600;
        }
        atRules.push({ header: `@media ${cond.query}`, tier: 600 });
        continue;
      }

      if (cond.kind === "container") {
        const header =
          cond.name === "" ? `@container ${cond.query}` : `@container ${cond.name} ${cond.query}`;
        if (outerTier < 620) {
          if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
          outerTier = 620;
        }
        atRules.push({ header, tier: 620 });
        continue;
      }

      const bp = BREAKPOINT_META.get(cond.kind);
      if (bp !== undefined) {
        const [, tier, query] = bp;
        if (outerTier < tier) {
          if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
          outerTier = tier;
        }
        atRules.push({ header: `@media ${query}`, tier });
      }
    }

    if (pseudoClasses.length > 1) {
      pseudoClasses.sort((a, b) => a[1] - b[1]);
    }
    if (attrSelectors.length > 1) {
      attrSelectors.sort(cmpCodeUnit);
    }
    if (atRules.length > 1) {
      atRules.sort((a, b) => a.tier - b.tier || cmpCodeUnit(a.header, b.header));
    }

    const sortedPseudoClasses = pseudoClasses.map((p) => p[0]).join("");
    const sortedAttrs = attrSelectors.join("");
    const pseudoElems = pseudoElements.join("");
    const ancestorPrefix = ancestorPrefixes.join("");

    const selector = `${ancestorPrefix}.${cls}${sortedAttrs}${sortedPseudoClasses}${pseudoElems}`;
    css = `${selector}{${prop}:${value}}`;
    for (let i = atRules.length - 1; i >= 0; i--) {
      css = `${atRules[i].header}{${css}}`;
    }
  }

  const meta: RuleMeta = {
    canonicalKey,
    cls,
    slotKey,
    outerTier,
    subTier,
    slotOrder,
    css,
  };
  if (ruleMetaCache.size >= MAX_RULE_CACHE_SIZE) ruleMetaCache.clear();
  ruleMetaCache.set(cacheKey, meta);
  return meta;
}

function walkDecl(
  slotMap: Map<string, FoldSlot>,
  rules: Map<string, RuleMeta>,
  decl: Decl,
  conds: readonly Condition[],
  darkMode: DarkMode,
): void {
  switch (decl.$) {
    case "atom": {
      const meta = computeRuleMeta(conds, decl.slot, decl.prop, decl.value, darkMode);
      slotMap.set(meta.slotKey, { kind: "static", cls: meta.cls });
      rules.set(meta.canonicalKey, meta);
      break;
    }
    case "many": {
      for (const item of decl.items) {
        walkDecl(slotMap, rules, item, conds, darkMode);
      }
      break;
    }
    case "unset": {
      for (const slot of decl.slots) {
        slotMap.set(makeSlotKey(conds, slot), { kind: "tombstone" });
      }
      break;
    }
    case "cond": {
      const nextConds = conds.length === 0 ? [decl.cond] : [...conds, decl.cond];
      for (const child of decl.decls) {
        walkDecl(slotMap, rules, child, nextConds, darkMode);
      }
      break;
    }
    case "var": {
      const meta = computeRuleMeta(conds, `var:${decl.name}`, decl.name, decl.value, darkMode);
      slotMap.set(meta.slotKey, { kind: "static", cls: meta.cls });
      rules.set(meta.canonicalKey, meta);
      break;
    }
  }
}

export function foldDecls(decls: readonly Decl[], darkMode: DarkMode): FoldResult {
  const slotMap = new Map<string, FoldSlot>();
  const rules = new Map<string, RuleMeta>();
  for (const decl of decls) {
    walkDecl(slotMap, rules, decl, [], darkMode);
  }
  return { slots: [...slotMap.entries()], rules };
}

export function foldDeclsToSlotsObject(
  decls: Iterable<Decl>,
  darkMode: DarkMode = { kind: "media" },
): Record<string, string | null> {
  const slotMap = new Map<string, FoldSlot>();
  const rules = new Map<string, RuleMeta>();
  for (const decl of decls) {
    walkDecl(slotMap, rules, decl, [], darkMode);
  }
  const out: Record<string, string | null> = Object.create(null);
  for (const [key, slot] of slotMap) {
    out[key] = slot.kind === "static" ? slot.cls : null;
  }
  return out;
}

export function renderStylesheet(rules: Iterable<RuleMeta>): string {
  const deduped = new Map<string, RuleMeta>();
  for (const rule of rules) {
    deduped.set(rule.canonicalKey, rule);
  }
  if (deduped.size === 0) return "";
  const sorted = [...deduped.values()].sort(
    (a, b) =>
      a.outerTier - b.outerTier ||
      a.subTier - b.subTier ||
      a.slotOrder - b.slotOrder ||
      cmpCodeUnit(a.cls, b.cls),
  );
  return sorted.map((r) => r.css).join("\n");
}
