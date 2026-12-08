// Lightweight generated slot & condition metadata for `fold` and uncompiled fallback.
// GENERATED FROM `packages/lusx/spec/lusx-catalog.json` + `tailwind-tokens.json` — DO NOT EDIT BY HAND.

export const CATALOG_VERSION = 1;

export const SLOT_INDEX: ReadonlyMap<string, number> = new Map([
  ["display", 1],
  ["box_sizing", 2],
  ["flex_dir", 3],
  ["flex_wrap", 4],
  ["flex", 5],
  ["flex_grow", 6],
  ["flex_shrink", 7],
  ["items", 8],
  ["self", 9],
  ["justify", 10],
  ["grid_cols", 11],
  ["grid_rows", 12],
  ["col_span", 13],
  ["row_span", 14],
  ["row_gap", 15],
  ["col_gap", 16],
  ["pos", 17],
  ["top", 18],
  ["right", 19],
  ["bottom", 20],
  ["left", 21],
  ["z", 22],
  ["pt", 23],
  ["pr", 24],
  ["pb", 25],
  ["pl", 26],
  ["mt", 27],
  ["mr", 28],
  ["mb", 29],
  ["ml", 30],
  ["w", 31],
  ["h", 32],
  ["min_w", 33],
  ["min_h", 34],
  ["max_w", 35],
  ["max_h", 36],
  ["color", 37],
  ["font_size", 38],
  ["line_height", 39],
  ["font_weight", 40],
  ["text_align", 41],
  ["text_decor", 42],
  ["tracking", 43],
  ["text_overflow", 44],
  ["white_space", 45],
  ["bg", 46],
  ["btw", 47],
  ["brw", 48],
  ["bbw", 49],
  ["blw", 50],
  ["border_style", 51],
  ["border_color", 52],
  ["rtl", 53],
  ["rtr", 54],
  ["rbr", 55],
  ["rbl", 56],
  ["shadow", 57],
  ["opacity", 58],
  ["overflow", 59],
  ["overflow_x", 60],
  ["overflow_y", 61],
  ["cursor", 62],
  ["user_select", 63],
  ["pointer_events", 64],
  ["trans_prop", 65],
  ["trans_ease", 66],
  ["trans_dur", 67],
  ["content", 68],
]);

export const SHORTHAND_SLOTS: ReadonlySet<string> = new Set([
  "flex",
  "overflow",
]);

export const PSEUDO_CLASS_META: ReadonlyMap<string, readonly [selector: string, subId: number]> = new Map([
  ["link", [":link", 1]],
  ["visited", [":visited", 2]],
  ["hover", [":hover", 4]],
  ["focus", [":focus", 5]],
  ["focus_visible", [":focus-visible", 6]],
  ["focus_within", [":focus-within", 3]],
  ["active", [":active", 7]],
  ["disabled", [":disabled", 8]],
  ["checked", [":checked", 9]],
]);

export const PSEUDO_ELEM_META: ReadonlyMap<string, readonly [selector: string, subId: number]> = new Map([
  ["before", ["::before", 1]],
  ["after", ["::after", 2]],
  ["placeholder", ["::placeholder", 3]],
]);

export const BREAKPOINT_META: ReadonlyMap<string, readonly [kind: string, tier: number, query: string]> = new Map([
  ["sm", ["sm", 510, "(min-width: 40rem)"]],
  ["md", ["md", 520, "(min-width: 48rem)"]],
  ["lg", ["lg", 530, "(min-width: 64rem)"]],
  ["xl", ["xl", 540, "(min-width: 80rem)"]],
  ["xl2", ["xl2", 550, "(min-width: 96rem)"]],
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
  return q !== undefined ? `@media ${q}` : undefined;
}
