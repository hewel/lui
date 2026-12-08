// Zero-Gleam TypeScript compiled runtime for `lusx-ts`.
// MUST NOT import `gleam`, `ir`, `uncompiled`, `planner`, or `lui`.

export {
  __c,
  __d,
  __dm,
  __fmt_space,
  __fmt_px,
  __fmt_rem,
  __fmt_pct,
  __fmt_frac,
  __fmt_raw,
  __fmt_int,
  __fmt_ms,
  __fmt_color,
  __fmt_color_alpha,
  __fmt_oklch,
  __fmt_opacity,
  __fmt_grid,
  __fmt_span,
  __fmt_content,
} from "../../lusx/src/lusx_runtime_ffi.mjs";

const EMPTY_SLOTS = /* @__PURE__ */ Object.freeze(
  /* @__PURE__ */ Object.create(null),
);

export const empty = /* @__PURE__ */ Object.freeze({ s: EMPTY_SLOTS });

function isStyleObject(value) {
  return (
    typeof value === "object" &&
    value !== null &&
    !Array.isArray(value) &&
    typeof value.s === "object" &&
    value.s !== null
  );
}

function mergeIntoJs(target, input) {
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
  throw new TypeError(
    `[lusx] Invalid style input: expected a Style, array, false, null, or undefined, got ${String(input)}`,
  );
}

function mergeAllSlots(styles) {
  const merged = Object.create(null);
  for (let i = 0; i < styles.length; i++) {
    mergeIntoJs(merged, styles[i]);
  }
  return merged;
}

// Read-only slot view with a zero-allocation fast path for 0 or 1 non-array Style.
function readSlots(styles) {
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

function readSlotsForInput(input) {
  if (input === false || input === null || input === undefined) {
    return EMPTY_SLOTS;
  }
  if (isStyleObject(input)) {
    return input.s;
  }
  const merged = Object.create(null);
  mergeIntoJs(merged, input);
  return merged;
}

export function merge(...styles) {
  return { s: mergeAllSlots(styles) };
}

export function resolve(...styles) {
  const slots = readSlots(styles);
  const classes = [];
  const vars = [];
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

export function toClassString(...styles) {
  const slots = readSlots(styles);
  const classes = [];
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

export function props(...styles) {
  const slots = readSlots(styles);
  const classes = [];
  let style = null;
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
  const out = {};
  if (classes.length > 0) {
    out.className = classes.join(" ");
  }
  if (style !== null) {
    out.style = style;
  }
  return out;
}

export function attrs(...styles) {
  const slots = readSlots(styles);
  const classes = [];
  let styleParts = null;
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
  const out = {};
  if (classes.length > 0) {
    out.class = classes.join(" ");
  }
  if (styleParts !== null) {
    out.style = styleParts.join(";");
  }
  return out;
}

export function __inlineProps(classes, dynPairs) {
  const out = {};
  if (classes) {
    out.className = classes;
  }
  if (dynPairs && dynPairs.length > 0) {
    let style = null;
    for (let i = 0; i < dynPairs.length; i++) {
      const entry = dynPairs[i];
      const nameOrNames = entry[0];
      const val = entry[1];
      if (Array.isArray(nameOrNames)) {
        for (let j = 0; j < nameOrNames.length; j++) {
          if (style === null) style = {};
          style[nameOrNames[j]] = val;
        }
      } else {
        if (style === null) style = {};
        style[nameOrNames] = val;
      }
    }
    if (style !== null) {
      out.style = style;
    }
  }
  return out;
}

export function __inlineAttrs(classes, dynPairs) {
  const out = {};
  if (classes) {
    out.class = classes;
  }
  if (dynPairs && dynPairs.length > 0) {
    const parts = [];
    for (let i = 0; i < dynPairs.length; i++) {
      const entry = dynPairs[i];
      const nameOrNames = entry[0];
      const val = entry[1];
      if (Array.isArray(nameOrNames)) {
        for (let j = 0; j < nameOrNames.length; j++) {
          parts.push(`${nameOrNames[j]}:${val}`);
        }
      } else {
        parts.push(`${nameOrNames}:${val}`);
      }
    }
    if (parts.length > 0) {
      out.style = parts.join(";");
    }
  }
  return out;
}

export function activeSlotCount(...styles) {
  const slots = readSlots(styles);
  let count = 0;
  for (const k in slots) {
    const v = slots[k];
    if (v !== null && v !== undefined) count++;
  }
  return count;
}

export function slotClass(styles, slotKey) {
  const slots = readSlotsForInput(styles);
  if (!Object.hasOwn(slots, slotKey)) return "";
  const v = slots[slotKey];
  if (v === null || v === undefined) return "";
  return typeof v === "string" ? v : v[0] || "";
}

export function slotVar(styles, slotKey) {
  const slots = readSlotsForInput(styles);
  if (!Object.hasOwn(slots, slotKey)) return "";
  const v = slots[slotKey];
  if (Array.isArray(v)) return `${v[1]}=${v[2]}`;
  return "";
}
