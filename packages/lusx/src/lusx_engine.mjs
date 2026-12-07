// Single-source-of-truth atomic CSS engine shared by:
//   1. `lusx_uncompiled_ffi.mjs` (uncompiled runtime fallback / `gleam test`)
//   2. `packages/lusx/plugin/rolldown.mjs` (compile-time Rolldown plugin)
//
// Zero DOM dependencies. Pure deterministic canonical hashing & cascade sorting.

// ---------------------------------------------------------------------------
// Canonical Slot Registry (order defines deterministic intra-tier tie-breaking)
// ---------------------------------------------------------------------------

const SLOT_ORDER_LIST = [
  // Display & box
  "display", "box_sizing",
  // Flex & grid
  "flex_dir", "flex_wrap", "flex", "flex_grow", "flex_shrink",
  "items", "self", "justify",
  "grid_cols", "grid_rows", "col_span", "row_span",
  "row_gap", "col_gap",
  // Position
  "pos", "top", "right", "bottom", "left", "z",
  // Padding & margin
  "pt", "pr", "pb", "pl",
  "mt", "mr", "mb", "ml",
  // Sizing
  "w", "h", "min_w", "min_h", "max_w", "max_h",
  // Typography
  "color", "font_size", "line_height", "font_weight",
  "text_align", "text_decor", "tracking", "text_overflow", "white_space",
  // Background & border
  "bg",
  "btw", "brw", "bbw", "blw", "border_style", "border_color",
  "rtl", "rtr", "rbr", "rbl",
  // Effects & interactivity
  "shadow", "opacity",
  "overflow", "overflow_x", "overflow_y",
  "cursor", "user_select", "pointer_events",
  "trans_prop", "trans_ease", "trans_dur",
  "content",
];

const SLOT_ORDER = Object.create(null);
for (let i = 0; i < SLOT_ORDER_LIST.length; i++) {
  SLOT_ORDER[SLOT_ORDER_LIST[i]] = i + 1;
}

const SHORTHAND_SLOTS = new Set(["flex", "overflow"]);

// ---------------------------------------------------------------------------
// Deterministic Hash (Dual 32-bit FNV-1a -> Base36)
// ---------------------------------------------------------------------------

function fnv1a32(str, seed) {
  let h = seed >>> 0;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h >>> 0;
}

export function hashClass(canonicalKey) {
  const h1 = fnv1a32(canonicalKey, 0x811c9dc5);
  const h2 = fnv1a32(canonicalKey, 0x9e3779b9);
  const s1 = h1.toString(36).padStart(4, "0").slice(-4);
  const s2 = h2.toString(36).padStart(3, "0").slice(-3);
  return "x" + s1 + s2;
}

export function hashVar(condKey, slot) {
  const key = condKey + "|" + slot;
  const h1 = fnv1a32(key, 0x811c9dc5);
  const h2 = fnv1a32(key, 0x050c5d1f);
  return "--x-" + h1.toString(36).slice(-4) + h2.toString(36).slice(-2);
}

// ---------------------------------------------------------------------------
// Canonical Condition Model & Priority Tiers
// ---------------------------------------------------------------------------

const PSEUDO_CLASS_META = {
  link: { sel: ":link", sub: 1 },
  visited: { sel: ":visited", sub: 2 },
  focus_within: { sel: ":focus-within", sub: 3 },
  hover: { sel: ":hover", sub: 4 },
  focus: { sel: ":focus", sub: 5 },
  focus_visible: { sel: ":focus-visible", sub: 6 },
  active: { sel: ":active", sub: 7 },
  disabled: { sel: ":disabled", sub: 8 },
  checked: { sel: ":checked", sub: 9 },
};

const PSEUDO_ELEM_META = {
  before: { sel: "::before", sub: 1 },
  after: { sel: "::after", sub: 2 },
  placeholder: { sel: "::placeholder", sub: 3 },
};

const BREAKPOINT_META = {
  sm: { query: "(min-width: 640px)", tier: 510 },
  md: { query: "(min-width: 768px)", tier: 520 },
  lg: { query: "(min-width: 1024px)", tier: 530 },
  xl: { query: "(min-width: 1280px)", tier: 540 },
  xl2: { query: "(min-width: 1536px)", tier: 550 },
};

function escapeAttrValue(value) {
  return String(value).replace(/\\/g, "\\\\").replace(/"/g, '\\"');
}

export function conditionKey(conds) {
  if (!conds || conds.length === 0) return "";
  return conds
    .map((c) => {
      if (c.kind === "data") return `data:${c.arg}=${c.arg2}`;
      if (c.kind === "aria") return `aria:${c.arg}=${c.arg2}`;
      if (c.kind === "media") return `media:${c.arg}`;
      if (c.kind === "container") return `container:${c.arg}:${c.arg2}`;
      return c.kind;
    })
    .join(">");
}

export function makeSlotKey(conds, slot) {
  const ck = conditionKey(conds);
  return ck ? `${ck}|${slot}` : slot;
}

export function computeRuleMeta(conds, slot, prop, value, darkMode = "media") {
  const ck = conditionKey(conds);
  const canonicalKey = `${ck}|${prop}|${value}`;
  const cls = hashClass(canonicalKey);

  // Base property tier: 0 = CSS var setter, 100 = shorthand, 200 = longhand
  let baseTier = 200;
  if (prop.startsWith("--")) {
    baseTier = 0;
  } else if (SHORTHAND_SLOTS.has(slot)) {
    baseTier = 100;
  }

  let outerTier = baseTier;
  let subTier = 0;

  const atRules = [];
  const ancestorPrefixes = [];
  const attrSelectors = [];
  const pseudoClasses = [];
  const pseudoElements = [];

  for (const c of conds || []) {
    if (c.kind in PSEUDO_CLASS_META) {
      const m = PSEUDO_CLASS_META[c.kind];
      pseudoClasses.push(m);
      const t = 300 + m.sub;
      if (outerTier < 300) outerTier = t;
      else if (outerTier < 500) outerTier = Math.max(outerTier, t);
      else subTier = Math.max(subTier, t);
    } else if (c.kind === "data" || c.kind === "aria") {
      const attrName = `${c.kind}-${c.arg}`;
      const sel =
        c.arg2 === ""
          ? `[${attrName}]`
          : `[${attrName}="${escapeAttrValue(c.arg2)}"]`;
      attrSelectors.push(sel);
      if (outerTier < 350) outerTier = 350;
      else if (outerTier >= 500) subTier = Math.max(subTier, 350);
    } else if (c.kind in PSEUDO_ELEM_META) {
      const m = PSEUDO_ELEM_META[c.kind];
      pseudoElements.push(m);
      const t = 400 + m.sub;
      if (outerTier < 400) outerTier = t;
      else if (outerTier >= 500) subTier = Math.max(subTier, t);
    } else if (c.kind === "dark") {
      if (darkMode === "class") {
        ancestorPrefixes.push(".dark ");
        if (outerTier < 370) outerTier = 370;
        else if (outerTier >= 500) subTier = Math.max(subTier, 370);
      } else if (darkMode && typeof darkMode === "object" && darkMode.selector) {
        ancestorPrefixes.push(`${darkMode.selector} `);
        if (outerTier < 370) outerTier = 370;
        else if (outerTier >= 500) subTier = Math.max(subTier, 370);
      } else {
        atRules.push({ kind: "media", header: "@media (prefers-color-scheme: dark)", tier: 505 });
        if (outerTier < 505) {
          if (outerTier >= 300) subTier = Math.max(subTier, outerTier);
          outerTier = 505;
        }
      }
    } else if (c.kind in BREAKPOINT_META) {
      const m = BREAKPOINT_META[c.kind];
      atRules.push({ kind: "media", header: `@media ${m.query}`, tier: m.tier });
      if (outerTier < m.tier) {
        if (outerTier >= 300 && outerTier < 500) subTier = Math.max(subTier, outerTier);
        outerTier = m.tier;
      }
    } else if (c.kind === "media") {
      atRules.push({ kind: "media", header: `@media ${c.arg}`, tier: 600 });
      if (outerTier < 600) {
        if (outerTier >= 300 && outerTier < 500) subTier = Math.max(subTier, outerTier);
        outerTier = 600;
      }
    } else if (c.kind === "container") {
      const header = c.arg ? `@container ${c.arg} ${c.arg2}` : `@container ${c.arg2}`;
      atRules.push({ kind: "container", header, tier: 620 });
      if (outerTier < 620) {
        if (outerTier >= 300 && outerTier < 500) subTier = Math.max(subTier, outerTier);
        outerTier = 620;
      }
    }
  }

  pseudoClasses.sort((a, b) => a.sub - b.sub);
  attrSelectors.sort();
  atRules.sort((a, b) => a.tier - b.tier || a.header.localeCompare(b.header));

  const selector =
    ancestorPrefixes.join("") +
    "." +
    cls +
    attrSelectors.join("") +
    pseudoClasses.map((p) => p.sel).join("") +
    pseudoElements.map((p) => p.sel).join("");

  let css = `${selector}{${prop}:${value}}`;
  for (let i = atRules.length - 1; i >= 0; i--) {
    css = `${atRules[i].header}{${css}}`;
  }

  return {
    canonicalKey,
    cls,
    slotKey: makeSlotKey(conds, slot),
    outerTier,
    subTier,
    slotOrder: SLOT_ORDER[slot] || 9999,
    css,
  };
}

export function renderStylesheet(rulesMap) {
  const rules = Array.from(rulesMap.values());
  rules.sort((a, b) => {
    if (a.outerTier !== b.outerTier) return a.outerTier - b.outerTier;
    if (a.subTier !== b.subTier) return a.subTier - b.subTier;
    if (a.slotOrder !== b.slotOrder) return a.slotOrder - b.slotOrder;
    return a.cls < b.cls ? -1 : a.cls > b.cls ? 1 : 0;
  });
  return rules.map((r) => r.css).join("\n");
}

// ---------------------------------------------------------------------------
// Walk Gleam `Decl` Runtime Tree (used by both uncompiled fallback & static plugin eval)
// ---------------------------------------------------------------------------

function forEachGleamList(list, fn) {
  let cur = list;
  while (cur && cur.head !== undefined) {
    fn(cur.head);
    cur = cur.tail;
  }
}

function walkDecl(decl, conds, slots, rulesMap, darkMode) {
  if (!decl || typeof decl !== "object") return;
  // Detect variant by fields (minification-safe — never relies on constructor.name!)
  if (decl.prop !== undefined && decl.slot !== undefined) {
    // Atom(slot, prop, value)
    const meta = computeRuleMeta(conds, decl.slot, decl.prop, decl.value, darkMode);
    slots[meta.slotKey] = meta.cls;
    if (rulesMap) rulesMap.set(meta.canonicalKey, meta);
  } else if (decl.items !== undefined) {
    // Many(items)
    forEachGleamList(decl.items, (item) =>
      walkDecl(item, conds, slots, rulesMap, darkMode),
    );
  } else if (decl.slots !== undefined) {
    // Unset(slots)
    forEachGleamList(decl.slots, (slot) => {
      slots[makeSlotKey(conds, slot)] = null;
    });
  } else if (decl.kind !== undefined && decl.decls !== undefined) {
    // Cond(kind, arg, arg2, decls)
    const nextConds = conds.concat([
      { kind: decl.kind, arg: decl.arg, arg2: decl.arg2 },
    ]);
    forEachGleamList(decl.decls, (child) =>
      walkDecl(child, nextConds, slots, rulesMap, darkMode),
    );
  } else if (decl.name !== undefined && decl.value !== undefined) {
    // VarSet(name, value)
    const slot = "var:" + decl.name;
    const meta = computeRuleMeta(conds, slot, decl.name, decl.value, darkMode);
    slots[meta.slotKey] = meta.cls;
    if (rulesMap) rulesMap.set(meta.canonicalKey, meta);
  }
}

export function compileDeclList(declList, rulesMap = null, darkMode = "media") {
  const slots = Object.create(null);
  forEachGleamList(declList, (d) => walkDecl(d, [], slots, rulesMap, darkMode));
  return slots;
}

export function compileDeclArray(declArr, rulesMap = null, darkMode = "media") {
  const slots = Object.create(null);
  for (let i = 0; i < declArr.length; i++) {
    walkDecl(declArr[i], [], slots, rulesMap, darkMode);
  }
  return slots;
}

// ---------------------------------------------------------------------------
// Dynamic Utility Metadata (used by Rolldown plugin when an arg is non-constant)
// ---------------------------------------------------------------------------

export const CONDITION_FNS = {
  hover: { kind: "hover", staticArgs: 0 },
  focus: { kind: "focus", staticArgs: 0 },
  focus_visible: { kind: "focus_visible", staticArgs: 0 },
  focus_within: { kind: "focus_within", staticArgs: 0 },
  active: { kind: "active", staticArgs: 0 },
  disabled: { kind: "disabled", staticArgs: 0 },
  checked: { kind: "checked", staticArgs: 0 },
  before: { kind: "before", staticArgs: 0 },
  after: { kind: "after", staticArgs: 0 },
  placeholder: { kind: "placeholder", staticArgs: 0 },
  dark: { kind: "dark", staticArgs: 0 },
  sm: { kind: "sm", staticArgs: 0 },
  md: { kind: "md", staticArgs: 0 },
  lg: { kind: "lg", staticArgs: 0 },
  xl: { kind: "xl", staticArgs: 0 },
  xl2: { kind: "xl2", staticArgs: 0 },
  media: { kind: "media", staticArgs: 1 },
  container: { kind: "container", staticArgs: 2 },
  data: { kind: "data", staticArgs: 2 },
  aria: { kind: "aria", staticArgs: 2 },
  aria_expanded: { kind: "aria", preset: ["expanded", "true"], staticArgs: 0 },
  aria_selected: { kind: "aria", preset: ["selected", "true"], staticArgs: 0 },
  aria_disabled: { kind: "aria", preset: ["disabled", "true"], staticArgs: 0 },
};

const PAD_4 = [
  { slot: "pt", prop: "padding-top" },
  { slot: "pr", prop: "padding-right" },
  { slot: "pb", prop: "padding-bottom" },
  { slot: "pl", prop: "padding-left" },
];
const PAD_X = [
  { slot: "pl", prop: "padding-left" },
  { slot: "pr", prop: "padding-right" },
];
const PAD_Y = [
  { slot: "pt", prop: "padding-top" },
  { slot: "pb", prop: "padding-bottom" },
];
const MAR_4 = [
  { slot: "mt", prop: "margin-top" },
  { slot: "mr", prop: "margin-right" },
  { slot: "mb", prop: "margin-bottom" },
  { slot: "ml", prop: "margin-left" },
];
const MAR_X = [
  { slot: "ml", prop: "margin-left" },
  { slot: "mr", prop: "margin-right" },
];
const MAR_Y = [
  { slot: "mt", prop: "margin-top" },
  { slot: "mb", prop: "margin-bottom" },
];
const INSET_4 = [
  { slot: "top", prop: "top" },
  { slot: "right", prop: "right" },
  { slot: "bottom", prop: "bottom" },
  { slot: "left", prop: "left" },
];
const RAD_4 = [
  { slot: "rtl", prop: "border-top-left-radius" },
  { slot: "rtr", prop: "border-top-right-radius" },
  { slot: "rbr", prop: "border-bottom-right-radius" },
  { slot: "rbl", prop: "border-bottom-left-radius" },
];
const GAP_2 = [
  { slot: "row_gap", prop: "row-gap" },
  { slot: "col_gap", prop: "column-gap" },
];
const SIZE_2 = [
  { slot: "w", prop: "width" },
  { slot: "h", prop: "height" },
];

export const DYNAMIC_UTILS = {
  // Padding
  p: { targets: PAD_4, fmt: "__fmt_space" },
  px: { targets: PAD_X, fmt: "__fmt_space" },
  py: { targets: PAD_Y, fmt: "__fmt_space" },
  pt: { targets: [{ slot: "pt", prop: "padding-top" }], fmt: "__fmt_space" },
  pr: { targets: [{ slot: "pr", prop: "padding-right" }], fmt: "__fmt_space" },
  pb: { targets: [{ slot: "pb", prop: "padding-bottom" }], fmt: "__fmt_space" },
  pl: { targets: [{ slot: "pl", prop: "padding-left" }], fmt: "__fmt_space" },
  p_px: { targets: PAD_4, fmt: "__fmt_px" },
  px_px: { targets: PAD_X, fmt: "__fmt_px" },
  py_px: { targets: PAD_Y, fmt: "__fmt_px" },
  pt_px: { targets: [{ slot: "pt", prop: "padding-top" }], fmt: "__fmt_px" },
  pr_px: { targets: [{ slot: "pr", prop: "padding-right" }], fmt: "__fmt_px" },
  pb_px: { targets: [{ slot: "pb", prop: "padding-bottom" }], fmt: "__fmt_px" },
  pl_px: { targets: [{ slot: "pl", prop: "padding-left" }], fmt: "__fmt_px" },
  p_rem: { targets: PAD_4, fmt: "__fmt_rem" },
  p_raw: { targets: PAD_4, fmt: "__fmt_raw" },

  // Margin
  m: { targets: MAR_4, fmt: "__fmt_space" },
  mx: { targets: MAR_X, fmt: "__fmt_space" },
  my: { targets: MAR_Y, fmt: "__fmt_space" },
  mt: { targets: [{ slot: "mt", prop: "margin-top" }], fmt: "__fmt_space" },
  mr: { targets: [{ slot: "mr", prop: "margin-right" }], fmt: "__fmt_space" },
  mb: { targets: [{ slot: "mb", prop: "margin-bottom" }], fmt: "__fmt_space" },
  ml: { targets: [{ slot: "ml", prop: "margin-left" }], fmt: "__fmt_space" },
  m_px: { targets: MAR_4, fmt: "__fmt_px" },
  mt_px: { targets: [{ slot: "mt", prop: "margin-top" }], fmt: "__fmt_px" },
  mr_px: { targets: [{ slot: "mr", prop: "margin-right" }], fmt: "__fmt_px" },
  mb_px: { targets: [{ slot: "mb", prop: "margin-bottom" }], fmt: "__fmt_px" },
  ml_px: { targets: [{ slot: "ml", prop: "margin-left" }], fmt: "__fmt_px" },

  // Gap & Inset & Position
  gap: { targets: GAP_2, fmt: "__fmt_space" },
  gap_x: { targets: [{ slot: "col_gap", prop: "column-gap" }], fmt: "__fmt_space" },
  gap_y: { targets: [{ slot: "row_gap", prop: "row-gap" }], fmt: "__fmt_space" },
  gap_px: { targets: GAP_2, fmt: "__fmt_px" },
  inset: { targets: INSET_4, fmt: "__fmt_space" },
  inset_x: {
    targets: [
      { slot: "left", prop: "left" },
      { slot: "right", prop: "right" },
    ],
    fmt: "__fmt_space",
  },
  inset_y: {
    targets: [
      { slot: "top", prop: "top" },
      { slot: "bottom", prop: "bottom" },
    ],
    fmt: "__fmt_space",
  },
  top: { targets: [{ slot: "top", prop: "top" }], fmt: "__fmt_space" },
  right: { targets: [{ slot: "right", prop: "right" }], fmt: "__fmt_space" },
  bottom: { targets: [{ slot: "bottom", prop: "bottom" }], fmt: "__fmt_space" },
  left: { targets: [{ slot: "left", prop: "left" }], fmt: "__fmt_space" },
  top_px: { targets: [{ slot: "top", prop: "top" }], fmt: "__fmt_px" },
  right_px: { targets: [{ slot: "right", prop: "right" }], fmt: "__fmt_px" },
  bottom_px: { targets: [{ slot: "bottom", prop: "bottom" }], fmt: "__fmt_px" },
  left_px: { targets: [{ slot: "left", prop: "left" }], fmt: "__fmt_px" },
  z: { targets: [{ slot: "z", prop: "z-index" }], fmt: "__fmt_int" },

  // Sizing
  w: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_space" },
  h: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_space" },
  size: { targets: SIZE_2, fmt: "__fmt_space" },
  w_px: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_px" },
  h_px: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_px" },
  w_rem: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_rem" },
  h_rem: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_rem" },
  w_pct: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_pct" },
  h_pct: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_pct" },
  w_frac: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_frac", arity: 2 },
  h_frac: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_frac", arity: 2 },
  w_raw: { targets: [{ slot: "w", prop: "width" }], fmt: "__fmt_raw" },
  h_raw: { targets: [{ slot: "h", prop: "height" }], fmt: "__fmt_raw" },
  min_w: { targets: [{ slot: "min_w", prop: "min-width" }], fmt: "__fmt_space" },
  min_h: { targets: [{ slot: "min_h", prop: "min-height" }], fmt: "__fmt_space" },
  max_w: { targets: [{ slot: "max_w", prop: "max-width" }], fmt: "__fmt_space" },
  max_h: { targets: [{ slot: "max_h", prop: "max-height" }], fmt: "__fmt_space" },
  max_w_px: { targets: [{ slot: "max_w", prop: "max-width" }], fmt: "__fmt_px" },

  // Typography & Colors
  color: { targets: [{ slot: "color", prop: "color" }], fmt: "__fmt_color" },
  text_px: { targets: [{ slot: "font_size", prop: "font-size" }], fmt: "__fmt_px" },
  bg: { targets: [{ slot: "bg", prop: "background-color" }], fmt: "__fmt_color" },
  border_color: { targets: [{ slot: "border_color", prop: "border-color" }], fmt: "__fmt_color" },

  // Radius & Effects & Grid
  rounded_px: { targets: RAD_4, fmt: "__fmt_px" },
  rounded_tl_px: { targets: [{ slot: "rtl", prop: "border-top-left-radius" }], fmt: "__fmt_px" },
  rounded_tr_px: { targets: [{ slot: "rtr", prop: "border-top-right-radius" }], fmt: "__fmt_px" },
  rounded_br_px: { targets: [{ slot: "rbr", prop: "border-bottom-right-radius" }], fmt: "__fmt_px" },
  rounded_bl_px: { targets: [{ slot: "rbl", prop: "border-bottom-left-radius" }], fmt: "__fmt_px" },
  opacity: { targets: [{ slot: "opacity", prop: "opacity" }], fmt: "__fmt_opacity" },
  duration: { targets: [{ slot: "trans_dur", prop: "transition-duration" }], fmt: "__fmt_ms" },
  grid_cols: { targets: [{ slot: "grid_cols", prop: "grid-template-columns" }], fmt: "__fmt_grid" },
  grid_rows: { targets: [{ slot: "grid_rows", prop: "grid-template-rows" }], fmt: "__fmt_grid" },
  col_span: { targets: [{ slot: "col_span", prop: "grid-column" }], fmt: "__fmt_span" },
  row_span: { targets: [{ slot: "row_span", prop: "grid-row" }], fmt: "__fmt_span" },
  content: { targets: [{ slot: "content", prop: "content" }], fmt: "__fmt_content" },
};
