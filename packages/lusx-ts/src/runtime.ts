// Zero-Gleam TypeScript compiled runtime for `lusx-ts`.
// MUST NOT import `gleam`, `uncompiled`, `planner`, `catalog`, or `lui`.

import {
  fmtColor,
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
  fmtRaw,
  fmtRem,
  fmtSpace,
  fmtSpan,
} from "./compiler/fmt.ts";

export {
  fmtSpace as __fmt_space,
  fmtPx as __fmt_px,
  fmtRem as __fmt_rem,
  fmtPct as __fmt_pct,
  fmtFrac as __fmt_frac,
  fmtRaw as __fmt_raw,
  fmtInt as __fmt_int,
  fmtMs as __fmt_ms,
  fmtColor as __fmt_color,
  fmtColorAlpha as __fmt_color_alpha,
  fmtOklch as __fmt_oklch,
  fmtOpacity as __fmt_opacity,
  fmtGrid as __fmt_grid,
  fmtSpan as __fmt_span,
  fmtContent as __fmt_content,
};

export type DynamicSlotTuple = readonly [cls: string, varName: string, value: string];
export type SlotEntryValue = string | null | DynamicSlotTuple;
export type SlotMap = Record<string, SlotEntryValue>;

export interface StyleValue {
  readonly s: SlotMap;
}

export type RuntimeStyleInput =
  | StyleValue
  | false
  | null
  | undefined
  | readonly RuntimeStyleInput[];

export interface RuntimeProps {
  className?: string;
  style?: Record<string, string>;
}

export interface RuntimeAttrs {
  class?: string;
  style?: string;
}

export interface RuntimeResolvedStyle {
  readonly className: string;
  readonly vars: readonly (readonly [string, string])[];
}

export type DynamicEntry =
  | readonly [slotKey: string, cls: string, varName: string, formattedValue: string]
  | readonly (readonly [slotKey: string, cls: string, varName: string, formattedValue: string])[];

function emptySlotMap(): SlotMap {
  return Object.create(null);
}

const EMPTY_SLOTS: SlotMap = /* @__PURE__ */ Object.freeze(/* @__PURE__ */ emptySlotMap());

export const empty: StyleValue = /* @__PURE__ */ Object.freeze({ s: EMPTY_SLOTS });

export function __c(slots: Record<string, string | null>): StyleValue {
  return { s: slots };
}

function isDynamicGroup(
  entry: DynamicEntry,
): entry is readonly (readonly [string, string, string, string])[] {
  return Array.isArray(entry[0]);
}

export function __d(
  baseSlots: Record<string, string | null>,
  dynamicEntries: readonly DynamicEntry[],
): StyleValue {
  const s: SlotMap = Object.assign(emptySlotMap(), baseSlots);
  for (let i = 0; i < dynamicEntries.length; i++) {
    const e = dynamicEntries[i];
    if (isDynamicGroup(e)) {
      for (let j = 0; j < e.length; j++) {
        const sub = e[j];
        s[sub[0]] = [sub[1], sub[2], sub[3]];
      }
    } else {
      s[e[0]] = [e[1], e[2], e[3]];
    }
  }
  return { s };
}

export function __dm(
  specs: readonly (readonly [string, string, string])[],
  formattedValue: string,
): readonly (readonly [string, string, string, string])[] {
  return specs.map((sp) => [sp[0], sp[1], sp[2], formattedValue]);
}

function isStyleObject(value: unknown): value is StyleValue {
  return (
    typeof value === "object" &&
    value !== null &&
    !Array.isArray(value) &&
    typeof (value as { s?: unknown }).s === "object" &&
    (value as { s?: unknown }).s !== null
  );
}

function mergeIntoJs(target: SlotMap, input: unknown): void {
  if (input === false || input === null || input === undefined) {
    return;
  }
  if (Array.isArray(input)) {
    for (let i = 0; i < input.length; i++) {
      mergeIntoJs(target, input[i]);
    }
    return;
  }
  if (isStyleObject(input)) {
    const slots = input.s;
    for (const k in slots) {
      target[k] = slots[k];
    }
    return;
  }
  const desc =
    typeof input === "string" ||
    typeof input === "number" ||
    typeof input === "boolean" ||
    typeof input === "bigint" ||
    typeof input === "symbol"
      ? String(input)
      : typeof input;
  throw new TypeError(
    `[lusx] Invalid style input: expected a Style, array, false, null, or undefined, got ${desc}`,
  );
}

function mergeAllSlots(styles: readonly unknown[]): SlotMap {
  const merged: SlotMap = Object.create(null);
  for (let i = 0; i < styles.length; i++) {
    mergeIntoJs(merged, styles[i]);
  }
  return merged;
}

// Read-only slot view with a zero-allocation fast path for 0 or 1 non-array Style.
function readSlots(styles: readonly unknown[]): SlotMap {
  if (styles.length === 0) {
    return EMPTY_SLOTS;
  }
  if (styles.length === 1) {
    const only = styles[0];
    if (only === false || only === null || only === undefined) {
      return EMPTY_SLOTS;
    }
    if (isStyleObject(only)) {
      return only.s;
    }
  }
  return mergeAllSlots(styles);
}

function readSlotsForInput(input: unknown): SlotMap {
  if (input === false || input === null || input === undefined) {
    return EMPTY_SLOTS;
  }
  if (isStyleObject(input)) {
    return input.s;
  }
  const merged: SlotMap = Object.create(null);
  mergeIntoJs(merged, input);
  return merged;
}

export function merge(...styles: readonly RuntimeStyleInput[]): StyleValue {
  return { s: mergeAllSlots(styles) };
}

export function resolve(...styles: readonly RuntimeStyleInput[]): RuntimeResolvedStyle {
  const slots = readSlots(styles);
  const classes: string[] = [];
  const vars: [string, string][] = [];
  for (const k in slots) {
    const v = slots[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") {
      if (v) classes.push(v);
    } else {
      if (v[0]) classes.push(v[0]);
      vars.push([v[1], v[2]]);
    }
  }
  return { className: classes.join(" "), vars };
}

export function toClassString(...styles: readonly RuntimeStyleInput[]): string {
  const slots = readSlots(styles);
  const classes: string[] = [];
  for (const k in slots) {
    const v = slots[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") {
      if (v) classes.push(v);
    } else if (v[0]) {
      classes.push(v[0]);
    }
  }
  return classes.join(" ");
}

export function props(...styles: readonly RuntimeStyleInput[]): RuntimeProps {
  const slots = readSlots(styles);
  const classes: string[] = [];
  let style: Record<string, string> | null = null;
  for (const k in slots) {
    const v = slots[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") {
      if (v) classes.push(v);
    } else {
      if (v[0]) classes.push(v[0]);
      if (style === null) style = {};
      style[v[1]] = v[2];
    }
  }
  const out: RuntimeProps = {};
  if (classes.length > 0) {
    out.className = classes.join(" ");
  }
  if (style !== null) {
    out.style = style;
  }
  return out;
}

export function attrs(...styles: readonly RuntimeStyleInput[]): RuntimeAttrs {
  const slots = readSlots(styles);
  const classes: string[] = [];
  let styleParts: string[] | null = null;
  for (const k in slots) {
    const v = slots[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") {
      if (v) classes.push(v);
    } else {
      if (v[0]) classes.push(v[0]);
      if (styleParts === null) styleParts = [];
      styleParts.push(`${v[1]}:${v[2]}`);
    }
  }
  const out: RuntimeAttrs = {};
  if (classes.length > 0) {
    out.class = classes.join(" ");
  }
  if (styleParts !== null) {
    out.style = styleParts.join(";");
  }
  return out;
}

export function __inlineProps(
  classes: string,
  dynPairs: readonly (readonly [string | readonly string[], string])[],
): RuntimeProps {
  const out: RuntimeProps = {};
  if (classes) {
    out.className = classes;
  }
  if (dynPairs && dynPairs.length > 0) {
    let style: Record<string, string> | null = null;
    for (let i = 0; i < dynPairs.length; i++) {
      const entry = dynPairs[i];
      const nameOrNames = entry[0];
      const val = entry[1];
      if (typeof nameOrNames === "string") {
        if (style === null) style = {};
        style[nameOrNames] = val;
      } else {
        for (let j = 0; j < nameOrNames.length; j++) {
          if (style === null) style = {};
          style[nameOrNames[j]] = val;
        }
      }
    }
    if (style !== null) {
      out.style = style;
    }
  }
  return out;
}

export function __inlineAttrs(
  classes: string,
  dynPairs: readonly (readonly [string | readonly string[], string])[],
): RuntimeAttrs {
  const out: RuntimeAttrs = {};
  if (classes) {
    out.class = classes;
  }
  if (dynPairs && dynPairs.length > 0) {
    const parts: string[] = [];
    for (let i = 0; i < dynPairs.length; i++) {
      const entry = dynPairs[i];
      const nameOrNames = entry[0];
      const val = entry[1];
      if (typeof nameOrNames === "string") {
        parts.push(`${nameOrNames}:${val}`);
      } else {
        for (let j = 0; j < nameOrNames.length; j++) {
          parts.push(`${nameOrNames[j]}:${val}`);
        }
      }
    }
    if (parts.length > 0) {
      out.style = parts.join(";");
    }
  }
  return out;
}

export function activeSlotCount(...styles: readonly RuntimeStyleInput[]): number {
  const slots = readSlots(styles);
  let count = 0;
  for (const k in slots) {
    const v = slots[k];
    if (v !== null && v !== undefined) count++;
  }
  return count;
}

export function slotClass(styles: RuntimeStyleInput, slotKey: string): string {
  const slots = readSlotsForInput(styles);
  if (!Object.hasOwn(slots, slotKey)) return "";
  const v = slots[slotKey];
  if (v === null || v === undefined) return "";
  return typeof v === "string" ? v : v[0] || "";
}

export function slotVar(styles: RuntimeStyleInput, slotKey: string): string {
  const slots = readSlotsForInput(styles);
  if (!Object.hasOwn(slots, slotKey)) return "";
  const v = slots[slotKey];
  if (Array.isArray(v)) return `${v[1]}=${v[2]}`;
  return "";
}
