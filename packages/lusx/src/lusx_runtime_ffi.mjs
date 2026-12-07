// Ultra-thin compiled runtime for `lusx`.
// MUST NOT import `lusx_engine.mjs`, `lusx/s.mjs`, or `lusx/c.mjs` so Rolldown
// tree-shakes the declaration library & compiler engine to 0 bytes in production.

// Style representation: { s: Object<slotKey, string | null | [cls, varName, val]> }

const EMPTY_SLOTS = /* @__PURE__ */ Object.freeze(/* @__PURE__ */ Object.create(null));
const EMPTY_STYLE = /* @__PURE__ */ Object.freeze({ s: EMPTY_SLOTS });

export function empty_style() {
  return EMPTY_STYLE;
}

// Wrap a compiled static slot table emitted by the Rolldown plugin.
export function __c(slots) {
  return { s: slots };
}

// Convert uncompiled Gleam fold slot entries List(#(String, Bool, String)) into a Style.
export function __from_fold_slots(entries) {
  const s = Object.create(null);
  let cur = entries;
  while (cur && cur.head !== undefined) {
    const [key, active, cls] = cur.head;
    s[key] = active ? cls : null;
    cur = cur.tail;
  }
  return { s };
}

// Construct a Style combining static base slots with dynamic entries:
// entries: Array<[slotKey, cls, varName, formattedValue] | Array<[slotKey, cls, varName, formattedValue]>>
export function __d(baseSlots, dynamicEntries) {
  const s = Object.assign(Object.create(null), baseSlots);
  for (let i = 0; i < dynamicEntries.length; i++) {
    const e = dynamicEntries[i];
    if (Array.isArray(e[0])) {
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

// Direct multi-slot dynamic helper (evaluates formatted value once across N slots).
export function __dm(specs, formattedValue) {
  const out = new Array(specs.length);
  for (let i = 0; i < specs.length; i++) {
    const sp = specs[i];
    out[i] = [sp[0], sp[1], sp[2], formattedValue];
  }
  return out;
}

// Direct inline node/part application when static classes + dynamic vars exist
// (no intermediate Style object or slot merge needed).
export function __apply_inline(target, staticClasses, dynVars, addClass, addStyle) {
  let out = target;
  if (staticClasses) {
    out = addClass(out, staticClasses);
  }
  for (let i = 0; i < dynVars.length; i++) {
    const entry = dynVars[i];
    if (Array.isArray(entry[0])) {
      const names = entry[0];
      const val = entry[1];
      for (let j = 0; j < names.length; j++) {
        out = addStyle(out, names[j], val);
      }
    } else {
      out = addStyle(out, entry[0], entry[1]);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Merge & Apply (preserves `null` tombstones in `merge`, drops them in `apply`)
// ---------------------------------------------------------------------------

function mergeInto(stylesList) {
  const merged = Object.create(null);
  let cur = stylesList;
  while (cur && cur.head !== undefined) {
    const st = cur.head;
    if (st && st.s) {
      const slots = st.s;
      for (const k in slots) {
        merged[k] = slots[k];
      }
    }
    cur = cur.tail;
  }
  return merged;
}

export function merge_styles(stylesList) {
  return { s: mergeInto(stylesList) };
}

export function apply_styles(target, stylesList, addClass, addStyle) {
  const merged = mergeInto(stylesList);
  const classes = [];
  const vars = [];
  for (const k in merged) {
    const v = merged[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") {
      classes.push(v);
    } else {
      // Dynamic entry: [cls, varName, value]
      if (v[0]) classes.push(v[0]);
      vars.push([v[1], v[2]]);
    }
  }
  let out = target;
  if (classes.length > 0) {
    out = addClass(out, classes.join(" "));
  }
  for (let i = 0; i < vars.length; i++) {
    out = addStyle(out, vars[i][0], vars[i][1]);
  }
  return out;
}

// Inspection helpers for Gleam unit tests (returns Gleam List(String) / List(#(String, String)))
export function resolve_classes_str(stylesList) {
  const merged = mergeInto(stylesList);
  const classes = [];
  for (const k in merged) {
    const v = merged[k];
    if (v === null || v === undefined) continue;
    if (typeof v === "string") classes.push(v);
    else if (v[0]) classes.push(v[0]);
  }
  return classes.join(" ");
}

export function resolve_slot_count(stylesList) {
  const merged = mergeInto(stylesList);
  let count = 0;
  for (const k in merged) {
    if (merged[k] !== null && merged[k] !== undefined) count++;
  }
  return count;
}

export function resolve_slot_class(stylesList, slotKey) {
  const merged = mergeInto(stylesList);
  const v = merged[slotKey];
  if (v === null || v === undefined) return "";
  return typeof v === "string" ? v : v[0] || "";
}

export function resolve_slot_var(stylesList, slotKey) {
  const merged = mergeInto(stylesList);
  const v = merged[slotKey];
  if (Array.isArray(v)) return `${v[1]}=${v[2]}`;
  return "";
}

// ---------------------------------------------------------------------------
// Compact Dynamic Value Formatters (exact parity with s.gleam)
// ---------------------------------------------------------------------------

function assertFiniteInt(n, name) {
  if (typeof n !== "number" || !Number.isInteger(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite integer, got ${String(n)}`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== "number" || !Number.isFinite(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite number, got ${String(n)}`);
  }
}

export function __fmt_space(n) {
  assertFiniteInt(n, "spacing");
  if (n === 0) return "0";
  const sign = n < 0 ? "-" : "";
  const abs = n < 0 ? -n : n;
  const whole = Math.trunc(abs / 4);
  const rem = abs % 4;
  const suffix = rem === 0 ? "rem" : rem === 1 ? ".25rem" : rem === 2 ? ".5rem" : ".75rem";
  return `${sign}${whole}${suffix}`;
}

export function __fmt_px(n) {
  assertFiniteInt(n, "px");
  return n === 0 ? "0" : `${n}px`;
}

export function __fmt_float(n) {
  assertFiniteNum(n, "float");
  const v = n === 0 ? 0 : n;
  return String(v).replace("e+", "e");
}

export function __fmt_rem(n) {
  assertFiniteNum(n, "rem");
  return n === 0 ? "0" : `${__fmt_float(n)}rem`;
}

export function __fmt_pct(n) {
  assertFiniteNum(n, "percentage");
  return `${__fmt_float(n)}%`;
}

export function __fmt_frac(num, den) {
  assertFiniteInt(num, "fraction numerator");
  assertFiniteInt(den, "fraction denominator");
  if (den <= 0) return "0%";
  return `${__fmt_float((num * 100) / den)}%`;
}

export function __fmt_oklch(l, ch, h) {
  assertFiniteNum(l, "oklch lightness");
  assertFiniteNum(ch, "oklch chroma");
  assertFiniteNum(h, "oklch hue");
  return `oklch(${__fmt_float(l)} ${__fmt_float(ch)} ${__fmt_float(h)})`;
}

export function __fmt_raw(s) {
  return String(s);
}

export function __fmt_int(n) {
  assertFiniteInt(n, "integer");
  return String(n);
}

export function __fmt_ms(n) {
  assertFiniteInt(n, "ms");
  return `${n}ms`;
}

export function __fmt_color(color) {
  return color && typeof color.css === "string" ? color.css : String(color);
}

export function __fmt_color_alpha(color, pct) {
  assertFiniteInt(pct, "alpha");
  const css = __fmt_color(color);
  const clamped = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  return `color-mix(in oklab, ${css} ${clamped}%, transparent)`;
}

export function __fmt_opacity(n) {
  assertFiniteInt(n, "opacity");
  const c = n < 0 ? 0 : n > 100 ? 100 : n;
  if (c === 0) return "0";
  if (c === 100) return "1";
  if (c < 10) return `0.0${c}`;
  return c % 10 === 0 ? `0.${c / 10}` : `0.${c}`;
}

export function __fmt_grid(n) {
  assertFiniteInt(n, "grid");
  return `repeat(${n}, minmax(0, 1fr))`;
}

export function __fmt_span(n) {
  assertFiniteInt(n, "span");
  return `span ${n} / span ${n}`;
}

export function __fmt_content(text) {
  return `"${text}"`;
}
