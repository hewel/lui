import {
  Ok,
  Error as GleamError,
  CustomType,
  Empty,
  NonEmpty,
  UtfCodepoint,
  toList,
  isEqual,
} from "./gleam.mjs";
import { Some, None } from "../gleam_stdlib/gleam/option.mjs";

const NONE = /*#__PURE__*/ new None();
const EMPTY_LIST = /*#__PURE__*/ new Empty();
const EMPTY_VEC = /*#__PURE__*/ Object.freeze([]);
let uidCounter = 0;

function formatError(err) {
  if (err instanceof Error) {
    return err.message || String(err);
  }
  return String(err);
}

// --- Coercion, identity, UID, fast structural equality ---

export function unsafe_coerce(value) {
  return value;
}

export function identical(a, b) {
  return Object.is(a, b);
}

export function next_uid() {
  uidCounter += 1;
  return uidCounter;
}

const ctorKeysCache = /*#__PURE__*/ new WeakMap();

export function fast_equal(a, b) {
  if (a === b) return true;
  if (a === null || b === null || typeof a !== "object" || typeof b !== "object") {
    return false;
  }
  const ctor = a.constructor;
  if (ctor !== b.constructor) return false;

  if (a instanceof CustomType) {
    if (typeof a.equals === "function") {
      return isEqual(a, b);
    }
    let keys = ctorKeysCache.get(ctor);
    if (keys === undefined) {
      keys = Object.keys(a);
      ctorKeysCache.set(ctor, keys);
    }
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      const av = a[k];
      const bv = b[k];
      if (av !== bv && !fast_equal(av, bv)) return false;
    }
    return true;
  }

  if (a instanceof NonEmpty) {
    let curA = a;
    let curB = b;
    while (curA instanceof NonEmpty && curB instanceof NonEmpty) {
      const ha = curA.head;
      const hb = curB.head;
      if (ha !== hb && !fast_equal(ha, hb)) return false;
      curA = curA.tail;
      curB = curB.tail;
    }
    return curA === curB || (curA instanceof Empty && curB instanceof Empty);
  }

  if (a instanceof Empty) {
    return true;
  }

  if (Array.isArray(a)) {
    const len = a.length;
    if (len !== b.length) return false;
    for (let i = 0; i < len; i++) {
      const av = a[i];
      const bv = b[i];
      if (av !== bv && !fast_equal(av, bv)) return false;
    }
    return true;
  }

  if (a instanceof UtfCodepoint) {
    return a.value === b.value;
  }

  return isEqual(a, b);
}

// --- Mutable Ref ---

export function new_ref(initial) {
  return { current: initial };
}

export function get_ref(ref) {
  return ref.current;
}

export function set_ref(ref, value) {
  ref.current = value;
  return undefined;
}

// --- Indexed JS Array (Vec) ---

export function vec_new() {
  return [];
}

export function vec_of1(a) {
  return [a];
}

export function empty_vec() {
  return EMPTY_VEC;
}

export function vec_with_length(len, fill) {
  const arr = new Array(len);
  for (let i = 0; i < len; i++) {
    arr[i] = fill;
  }
  return arr;
}

export function vec_copy_prefix(src, prefixLen, totalLen, fill) {
  const arr = new Array(totalLen);
  for (let i = 0; i < prefixLen; i++) {
    arr[i] = src[i];
  }
  for (let i = prefixLen; i < totalLen; i++) {
    arr[i] = fill;
  }
  return arr;
}

export function vec_truncate(vec, newLen) {
  vec.length = newLen;
  return undefined;
}

export function vec_from_list(list) {
  const out = [];
  let cur = list;
  while (cur instanceof NonEmpty) {
    out.push(cur.head);
    cur = cur.tail;
  }
  return out;
}

export function vec_to_list(vec) {
  return toList(vec);
}

export function vec_length(vec) {
  return vec.length;
}

export function vec_get(vec, index) {
  return vec[index];
}

export function vec_get_opt(vec, index) {
  if (index >= 0 && index < vec.length) {
    return new Some(vec[index]);
  }
  return NONE;
}

export function vec_set(vec, index, value) {
  vec[index] = value;
  return undefined;
}

export function vec_push(vec, value) {
  vec.push(value);
  return undefined;
}

export function vec_pop(vec) {
  if (vec.length === 0) {
    return NONE;
  }
  return new Some(vec.pop());
}

export function vec_clear(vec) {
  vec.length = 0;
  return undefined;
}

export function vec_slice(vec, start, end) {
  return vec.slice(start, end);
}

export function vec_join(vec, sep) {
  return vec.join(sep);
}

export function vec_sort_by(vec, cmp) {
  vec.sort(cmp);
  return undefined;
}

export function vec_copy(vec) {
  return vec.slice();
}

export function vec_reverse(vec) {
  vec.reverse();
  return undefined;
}

// --- Unboxed Int32Array ---

export function int32_new(len) {
  return new Int32Array(len);
}

export function int32_length(arr) {
  return arr.length;
}

export function int32_get(arr, index) {
  return arr[index];
}

export function int32_set(arr, index, value) {
  arr[index] = value;
  return undefined;
}

// --- JS Map (MutMap) ---

export function map_new() {
  return new Map();
}

export function map_get(map, key) {
  if (map.has(key)) {
    return new Some(map.get(key));
  }
  return NONE;
}

export function map_set(map, key, value) {
  map.set(key, value);
  return undefined;
}

export function map_delete(map, key) {
  return map.delete(key);
}

export function map_has(map, key) {
  return map.has(key);
}

export function map_clear(map) {
  map.clear();
  return undefined;
}

export function map_size(map) {
  return map.size;
}

export function map_values(map) {
  return toList(Array.from(map.values()));
}

export function map_keys(map) {
  return toList(Array.from(map.keys()));
}

export function map_entries(map) {
  return toList(Array.from(map.entries()));
}

export function map_values_vec(map) {
  return Array.from(map.values());
}

// --- JS Set (MutSet) ---

export function set_new() {
  return new Set();
}

export function set_add(set, value) {
  set.add(value);
  return undefined;
}

export function set_delete(set, value) {
  return set.delete(value);
}

export function set_has(set, value) {
  return set.has(value);
}

export function set_clear(set) {
  set.clear();
  return undefined;
}

export function set_size(set) {
  return set.size;
}

export function set_to_list(set) {
  return toList(Array.from(set.values()));
}

export function set_to_vec(set) {
  return Array.from(set.values());
}

// --- Scheduling & Clocks ---

export function schedule_microtask(task) {
  if (typeof globalThis.queueMicrotask === "function") {
    globalThis.queueMicrotask(task);
  } else {
    Promise.resolve().then(task);
  }
  return undefined;
}

export function set_timeout(delayMs, cb) {
  return globalThis.setTimeout(cb, delayMs);
}

export function clear_timeout(id) {
  globalThis.clearTimeout(id);
  return undefined;
}

export function set_interval(delayMs, cb) {
  return globalThis.setInterval(cb, delayMs);
}

export function clear_interval(id) {
  globalThis.clearInterval(id);
  return undefined;
}

export function request_animation_frame(cb) {
  if (typeof globalThis.requestAnimationFrame === "function") {
    return { kind: "raf", id: globalThis.requestAnimationFrame(cb) };
  }
  return {
    kind: "timeout",
    id: globalThis.setTimeout(() => cb(perf_now()), 0),
  };
}

export function cancel_animation_frame(handle) {
  if (!handle) return undefined;
  if (handle.kind === "raf" && typeof globalThis.cancelAnimationFrame === "function") {
    globalThis.cancelAnimationFrame(handle.id);
  } else {
    globalThis.clearTimeout(handle.id);
  }
  return undefined;
}

export function now_ms() {
  return Date.now();
}

export function perf_now() {
  if (globalThis.performance && typeof globalThis.performance.now === "function") {
    return globalThis.performance.now();
  }
  return Date.now();
}

// --- Error Boundaries ---

export function try_call(fn) {
  try {
    return new Ok(fn());
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

export function try_call1(fn, a) {
  try {
    return new Ok(fn(a));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

export function try_call2(fn, a, b) {
  try {
    return new Ok(fn(a, b));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

export function try_call3(fn, a, b, c) {
  try {
    return new Ok(fn(a, b, c));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

export function throw_error(message) {
  throw new Error(message);
}

// --- JSON, Escaping, URI & Security ---

export function json_stringify(value) {
  try {
    const out = JSON.stringify(value);
    if (out === undefined) {
      return new GleamError("Value is not JSON-serializable");
    }
    return new Ok(out);
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

function canonicalize(value) {
  if (value === null) return "null";
  const t = typeof value;
  if (t === "boolean") return value ? "true" : "false";
  if (t === "number") {
    if (Object.is(value, -0)) return "-0";
    if (!Number.isFinite(value)) {
      throw new Error("Non-finite number is not canonical JSON");
    }
    return String(value);
  }
  if (t === "string") return JSON.stringify(value);
  if (Array.isArray(value)) {
    const parts = new Array(value.length);
    for (let i = 0; i < value.length; i++) {
      parts[i] = canonicalize(value[i]);
    }
    return "[" + parts.join(",") + "]";
  }
  if (t === "object") {
    const keys = Object.keys(value).sort();
    const parts = [];
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      const v = value[k];
      if (v !== undefined) {
        parts.push(JSON.stringify(k) + ":" + canonicalize(v));
      }
    }
    return "{" + parts.join(",") + "}";
  }
  throw new Error("Unsupported value type in canonical JSON: " + t);
}

export function json_stringify_canonical(value) {
  try {
    return new Ok(canonicalize(value));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

export function json_parse(raw) {
  try {
    return new Ok(JSON.parse(raw));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

const SCRIPT_ESCAPE_RE = /[<\u2028\u2029]/g;

export function escape_json_for_script(json) {
  return json.replace(SCRIPT_ESCAPE_RE, (ch) => {
    if (ch === "<") return "\\u003c";
    if (ch === "\u2028") return "\\u2028";
    return "\\u2029";
  });
}

const ALNUM_ONLY_RE = /^[A-Za-z0-9]*$/;
const ESCAPE_ID_CACHE = /*#__PURE__*/ new Map();
const ESCAPE_ID_CACHE_MAX = 4096;

export function escape_id_segment(segment) {
  if (ALNUM_ONLY_RE.test(segment)) {
    return segment;
  }
  const cached = ESCAPE_ID_CACHE.get(segment);
  if (cached !== undefined) {
    return cached;
  }
  let out = "";
  const len = segment.length;
  let last = 0;
  for (let i = 0; i < len; i++) {
    const c = segment.charCodeAt(i);
    if (
      (c >= 48 && c <= 57) ||
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122)
    ) {
      continue;
    }
    if (i > last) {
      out += segment.slice(last, i);
    }
    // Handle surrogate pair if high surrogate followed by low surrogate
    if (c >= 0xd800 && c <= 0xdbff && i + 1 < len) {
      const c2 = segment.charCodeAt(i + 1);
      if (c2 >= 0xdc00 && c2 <= 0xdfff) {
        const cp = ((c - 0xd800) << 10) + (c2 - 0xdc00) + 0x10000;
        out += "_" + cp.toString(36) + "_";
        i += 1;
        last = i + 1;
        continue;
      }
    }
    out += "_" + c.toString(36) + "_";
    last = i + 1;
  }
  if (last < len) {
    out += segment.slice(last);
  }
  if (ESCAPE_ID_CACHE.size >= ESCAPE_ID_CACHE_MAX) {
    ESCAPE_ID_CACHE.clear();
  }
  ESCAPE_ID_CACHE.set(segment, out);
  return out;
}

const PATH_SPECIAL_RE = /[\\/\[\]]/;

export function escape_path_segment(segment) {
  if (!PATH_SPECIAL_RE.test(segment)) {
    return segment;
  }
  return segment
    .replaceAll("\\", "\\\\")
    .replaceAll("/", "\\/")
    .replaceAll("[", "\\[")
    .replaceAll("]", "\\]");
}

const SVG_TAGS = /*#__PURE__*/ new Set([
  "svg",
  "g",
  "path",
  "circle",
  "ellipse",
  "rect",
  "line",
  "polyline",
  "polygon",
  "text",
  "tspan",
  "defs",
  "use",
  "symbol",
  "clipPath",
  "mask",
  "pattern",
  "linearGradient",
  "radialGradient",
  "stop",
  "filter",
  "marker",
  "image",
  "foreignObject",
  "desc",
  "metadata",
]);

export function is_svg_tag(tag) {
  return SVG_TAGS.has(tag);
}

const WS_SPLIT_RE = /[ \t\n\r]+/;

export function merge_token_lists_fast(existing, added) {
  if (existing === "") return added;
  if (added === "") return existing;
  // Fast single-token common case (no whitespace in either)
  if (
    existing.indexOf(" ") === -1 &&
    existing.indexOf("\t") === -1 &&
    existing.indexOf("\n") === -1 &&
    added.indexOf(" ") === -1 &&
    added.indexOf("\t") === -1 &&
    added.indexOf("\n") === -1
  ) {
    return existing === added ? existing : existing + " " + added;
  }
  const aParts = existing.split(WS_SPLIT_RE);
  const bParts = added.split(WS_SPLIT_RE);
  const out = [];
  for (let i = 0; i < aParts.length; i++) {
    const t = aParts[i];
    if (t !== "") out.push(t);
  }
  for (let i = 0; i < bParts.length; i++) {
    const t = bParts[i];
    if (t !== "" && out.indexOf(t) === -1) {
      out.push(t);
    }
  }
  return out.join(" ");
}

export function encode_uri_component(s) {
  return encodeURIComponent(s);
}

export function decode_uri_component(s) {
  try {
    return new Ok(decodeURIComponent(s));
  } catch (err) {
    return new GleamError(formatError(err));
  }
}

// Strips ASCII control characters and whitespace before scheme inspection
const CONTROL_OR_SPACE_RE = /[\u0000-\u0020\u007f]/g;

export function is_blocked_url(value) {
  const normalized = value.replace(CONTROL_OR_SPACE_RE, "").toLowerCase();
  return (
    normalized.startsWith("javascript:") ||
    normalized.startsWith("vbscript:")
  );
}

export function is_negative_zero(x) {
  return Object.is(x, -0);
}

// --- Dynamic Import & Promise Bridge ---

export function dynamic_import(path, onOk, onErr) {
  import(path).then(
    (mod) => onOk(mod),
    (err) => onErr(formatError(err)),
  );
  return undefined;
}

export function await_promise(promise, onOk, onErr) {
  Promise.resolve(promise).then(
    (val) => onOk(val),
    (err) => onErr(formatError(err)),
  );
  return undefined;
}

// --- Lean Mutable Component Instance (Single Monomorphic Heap Object, Lazy Collections) ---

const F_IS_HEADLESS = 1 << 0;
const F_HAS_HEAD = 1 << 1;
const F_RESTORE = 1 << 2;
const F_DIRTY = 1 << 3;
const F_RENDERING = 1 << 4;
const F_DISPOSED = 1 << 5;
const F_PARKED = 1 << 6;
const F_DEFERRED = 1 << 7;
const F_LAZY_SUBSCRIBED = 1 << 8;
const F_IN_ID_MAP = 1 << 9;

class LuiInstance {
  constructor(
    id,
    name,
    key,
    depth,
    flags,
    parent,
    declarer,
    compDef,
    props,
    onEmit,
    parentDom,
    mountedEmpty,
  ) {
    this.id = id;
    this.name = name;
    this.key = key;
    this.depth = depth;
    this.flags = flags;
    this.headSubtreeCount = 0;
    this.parent = parent;
    this.declarer = declarer;
    this.compDef = compDef;
    this.props = props;
    this.model = undefined;
    this.onEmit = onEmit;
    this.mounted = mountedEmpty;
    this.parentDom = parentDom;
    this.parentChildren = undefined;
    this.extra = undefined;
  }
}

function getExtra(inst) {
  let e = inst.extra;
  if (e === undefined) {
    e = {
      path: undefined,
      pathPrefix: undefined,
      fallback: undefined,
      onFailure: undefined,
      headlessRender: undefined,
      lastParts: undefined,
      slots: undefined,
      slotOutlets: undefined,
      parentAnchor: undefined,
      parentAnchorUp: undefined,
      children: undefined,
      keptChildren: undefined,
      activeSubs: undefined,
      runningCmds: undefined,
      refs: undefined,
      sharedChannels: undefined,
      readBindings: undefined,
      keptBacklink: undefined,
      failed: undefined,
      stateCodec: undefined,
      mountCursor: undefined,
    };
    inst.extra = e;
  }
  return e;
}

export function inst_new(
  id,
  name,
  key,
  explicitPathOpt,
  pathPrefixOpt,
  depth,
  isHeadless,
  hasHead,
  restore,
  parentOpt,
  declarerOpt,
  compDef,
  props,
  onEmitOpt,
  slotsList,
  fallbackOpt,
  onFailureOpt,
  headlessRenderOpt,
  parentDom,
  initialAnchorOpt,
  stateCodecOpt,
  mountedEmpty,
) {
  let flags = 0;
  if (isHeadless) flags |= F_IS_HEADLESS;
  if (hasHead) flags |= F_HAS_HEAD;
  if (restore) flags |= F_RESTORE;
  const parent = parentOpt instanceof Some ? parentOpt[0] : undefined;
  const declarer = declarerOpt instanceof Some ? declarerOpt[0] : undefined;
  const onEmit = onEmitOpt instanceof Some ? onEmitOpt[0] : undefined;
  const inst = new LuiInstance(
    id,
    name,
    key,
    depth,
    flags,
    parent,
    declarer,
    compDef,
    props,
    onEmit,
    parentDom,
    mountedEmpty,
  );
  if (explicitPathOpt instanceof Some) {
    getExtra(inst).path = explicitPathOpt[0];
  }
  if (pathPrefixOpt instanceof Some) {
    getExtra(inst).pathPrefix = pathPrefixOpt[0];
  }
  if (fallbackOpt instanceof Some) {
    getExtra(inst).fallback = fallbackOpt[0];
  }
  if (onFailureOpt instanceof Some) {
    getExtra(inst).onFailure = onFailureOpt[0];
  }
  if (headlessRenderOpt instanceof Some) {
    getExtra(inst).headlessRender = headlessRenderOpt[0];
  }
  if (initialAnchorOpt instanceof Some) {
    getExtra(inst).parentAnchor = initialAnchorOpt[0];
  }
  if (stateCodecOpt instanceof Some) {
    getExtra(inst).stateCodec = stateCodecOpt[0];
  }
  if (slotsList instanceof NonEmpty) {
    inst_set_slots_list(inst, slotsList);
  }
  return inst;
}

export function inst_id(inst) {
  return inst.id;
}
export function inst_name(inst) {
  return inst.name;
}
export function inst_depth(inst) {
  return inst.depth;
}
export function inst_parent(inst) {
  return inst.parent === undefined ? NONE : new Some(inst.parent);
}
export function inst_declarer(inst) {
  return inst.declarer === undefined ? NONE : new Some(inst.declarer);
}
export function inst_path(inst) {
  const e = inst.extra;
  if (e !== undefined && e.path !== undefined) {
    return e.path;
  }
  const seg =
    escape_path_segment(inst.name) + "[" + escape_path_segment(inst.key) + "]";
  let base;
  if (e !== undefined && e.pathPrefix !== undefined) {
    base = e.pathPrefix;
  } else if (inst.parent !== undefined) {
    base = inst_path(inst.parent);
  } else {
    base = "";
  }
  const full = base === "" ? seg : base + "/" + seg;
  getExtra(inst).path = full;
  return full;
}

// Bitflags (single SMI field on LuiInstance)
export function inst_flag(inst, mask) {
  return (inst.flags & mask) !== 0;
}
export function inst_set_flag(inst, mask, v) {
  if (v) inst.flags |= mask;
  else inst.flags &= ~mask;
  return undefined;
}

// Head subtree count
export function inst_head_subtree_count(inst) {
  return inst.headSubtreeCount;
}
export function inst_adjust_head_subtree(inst, delta) {
  let cur = inst;
  while (cur !== undefined) {
    cur.headSubtreeCount += delta;
    cur = cur.parent;
  }
  return undefined;
}

// Hot direct fields on LuiInstance
export function inst_comp_def(inst) {
  return inst.compDef;
}
export function inst_set_comp_def(inst, v) {
  inst.compDef = v;
  return undefined;
}
export function inst_props(inst) {
  return inst.props;
}
export function inst_set_props(inst, v) {
  inst.props = v;
  return undefined;
}
export function inst_model(inst) {
  return inst.model;
}
export function inst_set_model(inst, v) {
  inst.model = v;
  return undefined;
}
export function inst_on_emit(inst) {
  return inst.onEmit === undefined ? NONE : new Some(inst.onEmit);
}
export function inst_mounted(inst) {
  return inst.mounted;
}
export function inst_set_mounted(inst, v) {
  inst.mounted = v;
  return undefined;
}
export function inst_parent_dom(inst) {
  return inst.parentDom;
}
export function inst_set_parent_dom(inst, v) {
  inst.parentDom = v;
  return undefined;
}
export function inst_parent_children(inst) {
  return inst.parentChildren === undefined
    ? NONE
    : new Some(inst.parentChildren);
}
export function inst_set_parent_vec(inst, vec) {
  inst.parentChildren = vec;
  const e = inst.extra;
  if (e !== undefined) {
    e.parentAnchorUp = undefined;
    e.parentAnchor = undefined;
  }
  return undefined;
}
export function inst_bind_vec(inst, vecOpt, upOpt) {
  inst.parentChildren = vecOpt instanceof Some ? vecOpt[0] : undefined;
  if (upOpt instanceof Some) {
    const e = getExtra(inst);
    e.parentAnchorUp = upOpt[0];
    e.parentAnchor = undefined;
  } else if (inst.extra !== undefined) {
    inst.extra.parentAnchorUp = undefined;
    inst.extra.parentAnchor = undefined;
  }
  return undefined;
}
export function inst_update_callbacks(inst, onEmitOpt, fallbackOpt, onFailureOpt) {
  inst.onEmit = onEmitOpt instanceof Some ? onEmitOpt[0] : undefined;
  const hasFb = fallbackOpt instanceof Some;
  const hasFail = onFailureOpt instanceof Some;
  if (hasFb || hasFail) {
    const e = getExtra(inst);
    e.fallback = hasFb ? fallbackOpt[0] : undefined;
    e.onFailure = hasFail ? onFailureOpt[0] : undefined;
  } else if (inst.extra !== undefined) {
    inst.extra.fallback = undefined;
    inst.extra.onFailure = undefined;
  }
  return undefined;
}

// Generic cold Option & lazy Map/Set/Vec accessors on `inst.extra`
export function inst_extra_opt(inst, field) {
  const e = inst.extra;
  if (e === undefined) return NONE;
  const v = e[field];
  return v === undefined ? NONE : new Some(v);
}
export function inst_extra_has(inst, field) {
  const e = inst.extra;
  return e !== undefined && e[field] !== undefined;
}
export function inst_set_extra_opt(inst, field, opt) {
  if (opt instanceof Some) {
    getExtra(inst)[field] = opt[0];
  } else if (inst.extra !== undefined) {
    inst.extra[field] = undefined;
  }
  return undefined;
}
export function inst_has_coll(inst, field) {
  const e = inst.extra;
  if (e === undefined) return false;
  const c = e[field];
  if (c === undefined) return false;
  return c.size !== undefined ? c.size > 0 : c.length > 0;
}
export function inst_map_or_new(inst, field) {
  const e = getExtra(inst);
  let m = e[field];
  if (m === undefined) {
    m = new Map();
    e[field] = m;
  }
  return m;
}
export function inst_map_get(inst, field, key) {
  const e = inst.extra;
  if (e === undefined) return NONE;
  const m = e[field];
  if (m === undefined || !m.has(key)) return NONE;
  return new Some(m.get(key));
}
export function inst_map_delete(inst, field, key) {
  const e = inst.extra;
  if (e !== undefined && e[field] !== undefined) {
    e[field].delete(key);
  }
  return undefined;
}
export function inst_set_or_new(inst, field) {
  const e = getExtra(inst);
  let s = e[field];
  if (s === undefined) {
    s = new Set();
    e[field] = s;
  }
  return s;
}
export function inst_set_delete(inst, field, val) {
  const e = inst.extra;
  if (e !== undefined && e[field] !== undefined) {
    e[field].delete(val);
  }
  return undefined;
}
export function inst_vec_or_new(inst, field) {
  const e = getExtra(inst);
  let v = e[field];
  if (v === undefined) {
    v = [];
    e[field] = v;
  }
  return v;
}
export function inst_coll_values_vec(inst, field) {
  const e = inst.extra;
  if (e === undefined) return EMPTY_VEC;
  const c = e[field];
  if (c === undefined) return EMPTY_VEC;
  if (Array.isArray(c)) return c;
  if (c.size === 0) return EMPTY_VEC;
  return Array.from(c.values());
}
export function inst_clear_coll(inst, field) {
  const e = inst.extra;
  if (e !== undefined && e[field] !== undefined) {
    const c = e[field];
    if (Array.isArray(c)) c.length = 0;
    else c.clear();
    e[field] = undefined;
  }
  return undefined;
}

// Lazy slots
export function inst_set_slots_list(inst, slotsList) {
  if (!(slotsList instanceof NonEmpty)) {
    if (inst.extra !== undefined) inst.extra.slots = undefined;
    return undefined;
  }
  const m = new Map();
  let cur = slotsList;
  while (cur instanceof NonEmpty) {
    const pair = cur.head;
    m.set(pair[0], pair[1]);
    cur = cur.tail;
  }
  getExtra(inst).slots = m;
  return undefined;
}
export function inst_get_slot(inst, name, emptyNode) {
  const e = inst.extra;
  if (e === undefined || e.slots === undefined) return emptyNode;
  const v = e.slots.get(name);
  return v === undefined ? emptyNode : v;
}

// --- Zero-Closure Context Classes (opaque ViewContext / PartContext / UpdateContext) ---

class FastViewContext {
  constructor(inst, readFn, runningFn) {
    this.instance_id = inst.id;
    this._inst = inst;
    this._readFn = readFn;
    this._runningFn = runningFn;
  }
  get_path() {
    return inst_path(this._inst);
  }
  read_shared(keyId) {
    return this._readFn(this._inst, keyId);
  }
  is_running_cmd(cmdName, groupOpt) {
    return this._runningFn(this._inst, cmdName, groupOpt);
  }
}

export function make_fast_view_context(inst, readFn, runningFn) {
  return new FastViewContext(inst, readFn, runningFn);
}

class FastPartContext {
  constructor(inst, readFn, runningFn) {
    this.instance_id = inst.id;
    this.depth = inst.depth;
    this._inst = inst;
    this._readFn = readFn;
    this._runningFn = runningFn;
  }
  get_path() {
    return inst_path(this._inst);
  }
  read_shared(keyId) {
    return this._readFn(this._inst, keyId);
  }
  is_running_cmd(cmdName, groupOpt) {
    return this._runningFn(this._inst, cmdName, groupOpt);
  }
}

export function make_fast_part_context(inst, readFn, runningFn) {
  return new FastPartContext(inst, readFn, runningFn);
}

class FastUpdateContext {
  constructor(props, inst, readFn) {
    this.props = props;
    this._inst = inst;
    this._readFn = readFn;
  }
  read_shared(keyId) {
    return this._readFn(this._inst, keyId);
  }
}

export function make_fast_update_context(props, inst, readFn) {
  return new FastUpdateContext(props, inst, readFn);
}

// --- In-Place MountedNode Updaters (Zero Allocation on Patch!) ---

export function mounted_text_set(node, content) {
  node.content = content;
  return node;
}

export function mounted_el_update(
  node,
  key,
  className,
  attrs,
  styles,
  events,
  activeMounts,
  refs,
  refOwner,
  children,
  live,
) {
  node.key = key;
  node.class_name = className;
  node.attrs = attrs;
  node.styles = styles;
  node.events = events;
  node.active_mounts = activeMounts;
  node.refs = refs;
  node.ref_owner = refOwner;
  node.children = children;
  node.live = live;
  return node;
}

export function mounted_frag_update(node, children, live) {
  node.children = children;
  node.live = live;
  return node;
}

export function mounted_lazy_update(node, arg1, arg2, arg3, inner, live) {
  node.arg1 = arg1;
  node.arg2 = arg2;
  node.arg3 = arg3;
  node.inner = inner;
  node.live = live;
  return node;
}

// --- Zero-Closure FastEventRecord & Static Bound Dispatch ---

const SINGLE_EVENT_NAMES = /*#__PURE__*/ Object.create(null);

export function single_event_names(name) {
  let cached = SINGLE_EVENT_NAMES[name];
  if (cached === undefined) {
    cached = new NonEmpty(name, EMPTY_LIST);
    SINGLE_EVENT_NAMES[name] = cached;
  }
  return cached;
}

class FastEventRecord {
  constructor(eventNames, tree, mounted, dispatchFn, optionsFn, isStaticFn) {
    this.event_names = eventNames;
    this._tree = tree;
    this._mounted = mounted;
    this._dispatchFn = dispatchFn;
    this._optionsFn = optionsFn;
    this._isStaticFn = isStaticFn;
  }
  dispatch(name, payload) {
    return this._dispatchFn(
      this._tree,
      this._mounted.ref_owner,
      this._mounted.events,
      name,
      payload,
    );
  }
  options_for(name) {
    return this._optionsFn(this._mounted.events, name);
  }
  _isStatic(name) {
    return this._isStaticFn(this._mounted.events, name);
  }
}

export function make_fast_event_record(
  eventNames,
  tree,
  mounted,
  dispatchFn,
  optionsFn,
  isStaticFn,
) {
  return new FastEventRecord(
    eventNames,
    tree,
    mounted,
    dispatchFn,
    optionsFn,
    isStaticFn,
  );
}

export function make_static_bound_dispatch(erasedMsg) {
  const fn = () => new Some(erasedMsg);
  fn._lui_static_msg = erasedMsg;
  fn._lui_is_static = true;
  return fn;
}

export function is_static_bound_dispatch(fn) {
  return fn !== null && fn !== undefined && fn._lui_is_static === true;
}

export function get_static_bound_msg(fn) {
  return fn._lui_static_msg;
}

// --- Native Stable List Sort (replaces 10.4 KB gleam/list.sort merge-sort) ---

export function str_cmp_int(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

export function sort_list(list, cmpInt) {
  if (!(list instanceof NonEmpty) || !(list.tail instanceof NonEmpty)) {
    return list;
  }
  const arr = [];
  let cur = list;
  while (cur instanceof NonEmpty) {
    arr.push(cur.head);
    cur = cur.tail;
  }
  arr.sort(cmpInt);
  return toList(arr);
}

// --- Tree-Shakeable Head Engine Registry (Registered only when `*_with_head*` is called) ---

let registeredHeadFold = null;
let registeredHeadSig = null;
let registeredBrowserApplyHead = null;

export function register_head_engine(foldFn, sigFn, browserApplyFn) {
  registeredHeadFold = foldFn;
  registeredHeadSig = sigFn;
  registeredBrowserApplyHead = browserApplyFn;
  return undefined;
}

export function call_head_fold(rootNode, fallback) {
  if (registeredHeadFold === null) return fallback;
  return registeredHeadFold(rootNode);
}

export function call_head_sig(resolved) {
  if (registeredHeadSig === null) return "";
  return registeredHeadSig(resolved);
}

export function call_browser_apply_head(resolved) {
  if (registeredBrowserApplyHead !== null) {
    registeredBrowserApplyHead(resolved);
  }
  return undefined;
}

// --- Tree-Shakeable Element Mount Engine Registry ---

let regMountAttach = null;
let regMountPatch = null;
let regMountStopAll = null;
let regMountRestartAll = null;

export function register_mount_engine(attachFn, patchFn, stopAllFn, restartAllFn) {
  regMountAttach = attachFn;
  regMountPatch = patchFn;
  regMountStopAll = stopAllFn;
  regMountRestartAll = restartAllFn;
  return undefined;
}

export function call_mount_attach(env, dom, mounts) {
  return regMountAttach === null ? NONE : regMountAttach(env, dom, mounts);
}

export function call_mount_patch(env, dom, oldMounts, newMounts) {
  return regMountPatch === null
    ? NONE
    : regMountPatch(env, dom, oldMounts, newMounts);
}

export function call_mount_stop_all(vec) {
  if (regMountStopAll !== null) regMountStopAll(vec);
  return undefined;
}

export function call_mount_restart_all(env, vec) {
  if (regMountRestartAll !== null) regMountRestartAll(env, vec);
  return undefined;
}

// --- Tree-Shakeable Command, Subscription & Shared-State Engine Registries ---

let regCmdEnqueue = null;
let regCmdCancelAll = null;
let regCmdIsRunning = null;
let regCmdCollectPending = null;

export function register_cmd_engine(enqueueFn, cancelAllFn, isRunningFn, collectFn) {
  regCmdEnqueue = enqueueFn;
  regCmdCancelAll = cancelAllFn;
  regCmdIsRunning = isRunningFn;
  regCmdCollectPending = collectFn;
  return undefined;
}
export function call_cmd_enqueue(env, inst, cmd) {
  if (regCmdEnqueue !== null) regCmdEnqueue(env, inst, cmd);
  return undefined;
}
export function call_cmd_cancel_all(env, inst) {
  if (regCmdCancelAll !== null) regCmdCancelAll(env, inst);
  return undefined;
}
export function call_cmd_is_running(inst, name, groupOpt) {
  return regCmdIsRunning === null ? false : regCmdIsRunning(inst, name, groupOpt);
}
export function call_cmd_collect_pending(insts, out, makeInfo) {
  if (regCmdCollectPending !== null) regCmdCollectPending(insts, out, makeInfo);
  return undefined;
}

let regSubReconcile = null;
let regSubStopAll = null;

export function register_sub_engine(reconcileFn, stopAllFn) {
  regSubReconcile = reconcileFn;
  regSubStopAll = stopAllFn;
  return undefined;
}
export function call_sub_reconcile(env, inst, subTree) {
  if (regSubReconcile !== null) regSubReconcile(env, inst, subTree);
  return undefined;
}
export function call_sub_stop_all(env, inst) {
  if (regSubStopAll !== null) regSubStopAll(env, inst);
  return undefined;
}

let regShareInit = null;
let regShareBind = null;
let regShareUnbind = null;
let regShareRead = null;
let regShareSync = null;
let regShareSend = null;

export function register_share_engine(initFn, bindFn, unbindFn, readFn, syncFn, sendFn) {
  regShareInit = initFn;
  regShareBind = bindFn;
  regShareUnbind = unbindFn;
  regShareRead = readFn;
  regShareSync = syncFn;
  regShareSend = sendFn;
  return undefined;
}
export function call_share_init(inst, shares, unpack, model, props) {
  return regShareInit === null
    ? new Ok(undefined)
    : regShareInit(inst, shares, unpack, model, props);
}
export function call_share_bind(inst, reads, unpack) {
  return regShareBind === null ? new Ok(undefined) : regShareBind(inst, reads, unpack);
}
export function call_share_unbind(inst) {
  if (regShareUnbind !== null) regShareUnbind(inst);
  return undefined;
}
export function call_share_read(inst, keyId) {
  return regShareRead === null ? NONE : regShareRead(inst, keyId);
}
export function call_share_sync(env, inst) {
  if (regShareSync !== null) regShareSync(env, inst);
  return undefined;
}
export function call_share_send(env, inst, keyId, msg) {
  if (regShareSend !== null) regShareSend(env, inst, keyId, msg);
  return undefined;
}

let regKaRestore = null;
let regKaPark = null;
let regKaSweep = null;
let regKaEvict = null;

export function register_ka_engine(restoreFn, parkFn, sweepFn, evictFn) {
  regKaRestore = restoreFn;
  regKaPark = parkFn;
  regKaSweep = sweepFn;
  regKaEvict = evictFn;
  return undefined;
}
export function call_ka_restore(env, owner, key, parentDom, anchor, patchFn, mountFresh) {
  return regKaRestore === null
    ? mountFresh()
    : regKaRestore(env, owner, key, parentDom, anchor, patchFn, mountFresh);
}
export function call_ka_park(env, owner, key, policy, inner, disposing) {
  return regKaPark === null
    ? false
    : regKaPark(env, owner, key, policy, inner, disposing);
}
export function call_ka_sweep(env, owner) {
  if (regKaSweep !== null) regKaSweep(env, owner);
  return undefined;
}
export function call_ka_evict(env, batch) {
  if (regKaEvict !== null) regKaEvict(env, batch);
  return undefined;
}
