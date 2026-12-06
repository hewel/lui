import {
  List$Empty,
  List$NonEmpty,
  List$isNonEmpty,
  List$NonEmpty$first,
  List$NonEmpty$rest,
  Result$Ok,
  Result$Error,
} from "./gleam.mjs";
import {
  Option$Some,
  Option$None,
  Option$isSome,
  Option$Some$0,
} from "../gleam_stdlib/gleam/option.mjs";

const EMPTY_VEC = /*#__PURE__*/ Object.freeze([]);
const HAS_OWN = Object.prototype.hasOwnProperty;
let uidCounter = 0;

function formatError(err) {
  if (err instanceof Error) {
    return err.message || String(err);
  }
  return String(err);
}

function arrayToList(arr) {
  let list = List$Empty();
  for (let i = arr.length - 1; i >= 0; i--) {
    list = List$NonEmpty(arr[i], list);
  }
  return list;
}

// --- Coercion, identity, UID ---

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

const OBJECT_IDENTITY_TOKENS = /*#__PURE__*/ new WeakMap();

export function object_identity_token(value) {
  if (
    value === null ||
    (typeof value !== "object" && typeof value !== "function")
  ) {
    return next_uid();
  }
  let tok = OBJECT_IDENTITY_TOKENS.get(value);
  if (tok === undefined) {
    tok = next_uid();
    OBJECT_IDENTITY_TOKENS.set(value, tok);
  }
  return tok;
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
  while (List$isNonEmpty(cur)) {
    out.push(List$NonEmpty$first(cur));
    cur = List$NonEmpty$rest(cur);
  }
  return out;
}

export function vec_to_list(vec) {
  return arrayToList(vec);
}

export function vec_length(vec) {
  return vec.length;
}

export function vec_get(vec, index) {
  return vec[index];
}

export function vec_get_opt(vec, index) {
  if (index >= 0 && index < vec.length) {
    return Option$Some(vec[index]);
  }
  return Option$None();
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
    return Option$None();
  }
  return Option$Some(vec.pop());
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
    return Option$Some(map.get(key));
  }
  return Option$None();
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
  return arrayToList(Array.from(map.values()));
}

export function map_keys(map) {
  return arrayToList(Array.from(map.keys()));
}

export function map_entries(map) {
  return arrayToList(Array.from(map.entries()));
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
  return arrayToList(Array.from(set.values()));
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
  if (
    handle.kind === "raf" &&
    typeof globalThis.cancelAnimationFrame === "function"
  ) {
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
  if (
    globalThis.performance &&
    typeof globalThis.performance.now === "function"
  ) {
    return globalThis.performance.now();
  }
  return Date.now();
}

// --- Error Boundaries ---

export function try_call(fn) {
  try {
    return Result$Ok(fn());
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function try_call1(fn, a) {
  try {
    return Result$Ok(fn(a));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function try_call2(fn, a, b) {
  try {
    return Result$Ok(fn(a, b));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function try_call3(fn, a, b, c) {
  try {
    return Result$Ok(fn(a, b, c));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function try_finally(body, cleanup) {
  try {
    return body();
  } finally {
    cleanup();
  }
}

export function throw_error(message) {
  throw new Error(message);
}

// --- JSON, Query v2 Snapshot, Escaping, URI & Security ---

export function json_stringify(value) {
  try {
    const out = JSON.stringify(value);
    if (out === undefined) {
      return Result$Error("Value is not JSON-serializable");
    }
    return Result$Ok(out);
  } catch (err) {
    return Result$Error(formatError(err));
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
    return Result$Ok(canonicalize(value));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function json_parse(raw) {
  try {
    return Result$Ok(JSON.parse(raw));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function encode_query_snapshot(rows) {
  try {
    const outRows = [];
    let cur = rows;
    while (List$isNonEmpty(cur)) {
      const row = List$NonEmpty$first(cur);
      const name = row[0];
      const subkey = row[1];
      const val = row[2];
      const updatedAt = row[3];
      if (typeof name !== "string" || typeof subkey !== "string") {
        return Result$Error("Query snapshot row requires string name and subkey");
      }
      if (
        typeof updatedAt !== "number" ||
        !Number.isSafeInteger(updatedAt) ||
        updatedAt < 0
      ) {
        return Result$Error("Query snapshot updatedAt must be a non-negative safe integer");
      }
      if (JSON.stringify(val) === undefined) {
        return Result$Error("Query snapshot value is not JSON-serializable");
      }
      outRows.push([name, subkey, val, updatedAt]);
      cur = List$NonEmpty$rest(cur);
    }
    const encoded = JSON.stringify({ v: 2, rows: outRows });
    if (encoded === undefined) {
      return Result$Error("Query snapshot is not JSON-serializable");
    }
    return Result$Ok(encoded);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function decode_query_snapshot(rawJson) {
  try {
    const parsed = JSON.parse(rawJson);
    if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
      return Result$Error("Invalid query snapshot: expected v2 envelope object");
    }
    if (parsed.v !== 2) {
      return Result$Error("Unsupported query snapshot version: expected v2");
    }
    if (!Array.isArray(parsed.rows)) {
      return Result$Error("Invalid query snapshot: expected rows array");
    }
    const seen = new Set();
    const validated = new Array(parsed.rows.length);
    for (let i = 0; i < parsed.rows.length; i++) {
      const row = parsed.rows[i];
      if (!Array.isArray(row) || row.length !== 4) {
        return Result$Error("Invalid query snapshot row: expected 4-element tuple");
      }
      const name = row[0];
      const subkey = row[1];
      const val = row[2];
      const updatedAt = row[3];
      if (typeof name !== "string" || typeof subkey !== "string") {
        return Result$Error("Invalid query snapshot row: name and subkey must be strings");
      }
      if (
        typeof updatedAt !== "number" ||
        !Number.isSafeInteger(updatedAt) ||
        updatedAt < 0
      ) {
        return Result$Error("Invalid query snapshot row: updatedAt must be a non-negative safe integer");
      }
      const dedupKey = JSON.stringify([name, subkey]);
      if (seen.has(dedupKey)) {
        return Result$Error("Duplicate query snapshot row for key: " + name + "/" + subkey);
      }
      seen.add(dedupKey);
      validated[i] = [name, subkey, val, updatedAt];
    }
    return Result$Ok(arrayToList(validated));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function decode_json_string(value) {
  if (typeof value === "string") {
    return Result$Ok(value);
  }
  return Result$Error("Expected JSON string");
}

export function decode_json_int(value) {
  if (typeof value === "number" && Number.isSafeInteger(value)) {
    return Result$Ok(value);
  }
  return Result$Error("Expected JSON safe integer");
}

export function decode_json_float(value) {
  if (typeof value === "number" && Number.isFinite(value)) {
    return Result$Ok(value);
  }
  return Result$Error("Expected JSON finite number");
}

export function decode_json_bool(value) {
  if (typeof value === "boolean") {
    return Result$Ok(value);
  }
  return Result$Error("Expected JSON boolean");
}

const SCRIPT_ESCAPE_RE = /[<\u2028\u2029]/g;

export function escape_json_for_script(json) {
  return json.replace(SCRIPT_ESCAPE_RE, (ch) => {
    if (ch === "<") return "\\u003c";
    if (ch === "\u2028") return "\\u2028";
    return "\\u2029";
  });
}

// --- Fast Pure HTML Escaping & SSR State JSON Serialization (Host-Neutral / Node-Safe) ---

const HTML_TEXT_ESCAPE_RE = /[&<>]/;
const HTML_ATTR_ESCAPE_RE = /[&"<>]/;

export function escape_html_text(str) {
  if (!HTML_TEXT_ESCAPE_RE.test(str)) return str;
  let out = "";
  let last = 0;
  for (let i = 0; i < str.length; i++) {
    const c = str.charCodeAt(i);
    let rep = null;
    if (c === 38) rep = "&amp;";
    else if (c === 60) rep = "&lt;";
    else if (c === 62) rep = "&gt;";
    if (rep !== null) {
      if (last !== i) out += str.slice(last, i);
      out += rep;
      last = i + 1;
    }
  }
  return last === 0 ? str : out + str.slice(last);
}

export function escape_html_attr(str) {
  if (!HTML_ATTR_ESCAPE_RE.test(str)) return str;
  let out = "";
  let last = 0;
  for (let i = 0; i < str.length; i++) {
    const c = str.charCodeAt(i);
    let rep = null;
    if (c === 38) rep = "&amp;";
    else if (c === 34) rep = "&quot;";
    else if (c === 60) rep = "&lt;";
    else if (c === 62) rep = "&gt;";
    if (rep !== null) {
      if (last !== i) out += str.slice(last, i);
      out += rep;
      last = i + 1;
    }
  }
  return last === 0 ? str : out + str.slice(last);
}

export function encode_ssr_state(rootKey, isStatic, statesMap, deferredVec) {
  const statesObj = Object.create(null);
  if (statesMap && statesMap.size > 0) {
    for (const [k, v] of statesMap.entries()) {
      statesObj[k] = v;
    }
  }
  const payload = {
    v: 1,
    rootKey: String(rootKey ?? ""),
    static: Boolean(isStatic),
    states: statesObj,
    deferred: Array.isArray(deferredVec) ? deferredVec : [],
  };
  return escape_json_for_script(JSON.stringify(payload));
}

export function decode_ssr_state(rawJson) {
  if (!rawJson || rawJson.trim() === "") {
    return Result$Ok(["", false, new Map(), new Set()]);
  }
  try {
    const parsed = JSON.parse(rawJson);
    if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
      return Result$Error("Invalid SSR state JSON: expected object");
    }
    if (parsed.v !== 1) {
      return Result$Error("Invalid SSR state JSON: expected version 1");
    }
    if (parsed.rootKey !== undefined && typeof parsed.rootKey !== "string") {
      return Result$Error("Invalid SSR state JSON: rootKey must be a string");
    }
    if (parsed.static !== undefined && typeof parsed.static !== "boolean") {
      return Result$Error("Invalid SSR state JSON: static must be a boolean");
    }
    const rootKey = parsed.rootKey ?? "";
    const isStatic = parsed.static ?? false;
    const states = new Map();
    if (parsed.states !== undefined) {
      if (
        parsed.states === null ||
        typeof parsed.states !== "object" ||
        Array.isArray(parsed.states)
      ) {
        return Result$Error("Invalid SSR state JSON: states must be an object");
      }
      const keys = Object.keys(parsed.states);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        if (HAS_OWN.call(parsed.states, k)) {
          states.set(k, parsed.states[k]);
        }
      }
    }
    const deferred = new Set();
    if (parsed.deferred !== undefined) {
      if (!Array.isArray(parsed.deferred)) {
        return Result$Error("Invalid SSR state JSON: deferred must be an array");
      }
      for (let i = 0; i < parsed.deferred.length; i++) {
        if (typeof parsed.deferred[i] !== "string") {
          return Result$Error("Invalid SSR state JSON: deferred paths must be strings");
        }
        deferred.add(parsed.deferred[i]);
      }
    }
    return Result$Ok([rootKey, isStatic, states, deferred]);
  } catch (err) {
    return Result$Error(formatError(err));
  }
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
    return Result$Ok(decodeURIComponent(s));
  } catch (err) {
    return Result$Error(formatError(err));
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
// 1 << 3 = F_DIRTY, 1 << 4 = F_RENDERING, 1 << 5 = F_DISPOSED,
// 1 << 6 = F_PARKED, 1 << 7 = F_DEFERRED, 1 << 8 = F_LAZY_SUBSCRIBED,
// 1 << 9 = F_IN_ID_MAP, 1 << 10 = F_PARKED_SELF, 1 << 11 = F_PLACEHOLDER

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
    e = Object.create(null);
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
  const parent = Option$isSome(parentOpt) ? Option$Some$0(parentOpt) : undefined;
  const declarer = Option$isSome(declarerOpt) ? Option$Some$0(declarerOpt) : undefined;
  const onEmit = Option$isSome(onEmitOpt) ? Option$Some$0(onEmitOpt) : undefined;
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
  if (Option$isSome(explicitPathOpt)) {
    getExtra(inst).path = Option$Some$0(explicitPathOpt);
  }
  if (Option$isSome(pathPrefixOpt)) {
    getExtra(inst).pathPrefix = Option$Some$0(pathPrefixOpt);
  }
  if (Option$isSome(fallbackOpt)) {
    getExtra(inst).fallback = Option$Some$0(fallbackOpt);
  }
  if (Option$isSome(onFailureOpt)) {
    getExtra(inst).onFailure = Option$Some$0(onFailureOpt);
  }
  if (Option$isSome(headlessRenderOpt)) {
    getExtra(inst).headlessRender = Option$Some$0(headlessRenderOpt);
  }
  if (Option$isSome(initialAnchorOpt)) {
    getExtra(inst).parentAnchor = Option$Some$0(initialAnchorOpt);
  }
  if (Option$isSome(stateCodecOpt)) {
    getExtra(inst).stateCodec = Option$Some$0(stateCodecOpt);
  }
  if (List$isNonEmpty(slotsList)) {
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
  return inst.parent === undefined ? Option$None() : Option$Some(inst.parent);
}
export function inst_declarer(inst) {
  return inst.declarer === undefined
    ? Option$None()
    : Option$Some(inst.declarer);
}
export function inst_path(inst) {
  const e = inst.extra;
  if (e !== undefined && HAS_OWN.call(e, "path")) {
    return e.path;
  }
  const seg =
    escape_path_segment(inst.name) + "[" + escape_path_segment(inst.key) + "]";
  let base;
  if (e !== undefined && HAS_OWN.call(e, "pathPrefix")) {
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
  return inst.onEmit === undefined ? Option$None() : Option$Some(inst.onEmit);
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
    ? Option$None()
    : Option$Some(inst.parentChildren);
}
export function inst_set_parent_vec(inst, vec) {
  inst.parentChildren = vec;
  const e = inst.extra;
  if (e !== undefined) {
    delete e.parentAnchorUp;
    delete e.parentAnchor;
  }
  return undefined;
}
export function inst_bind_vec(inst, vecOpt, upOpt) {
  inst.parentChildren = Option$isSome(vecOpt)
    ? Option$Some$0(vecOpt)
    : undefined;
  if (Option$isSome(upOpt)) {
    const e = getExtra(inst);
    e.parentAnchorUp = Option$Some$0(upOpt);
    delete e.parentAnchor;
  } else if (inst.extra !== undefined) {
    delete inst.extra.parentAnchorUp;
    delete inst.extra.parentAnchor;
  }
  return undefined;
}
export function inst_update_callbacks(inst, onEmitOpt, fallbackOpt, onFailureOpt) {
  inst.onEmit = Option$isSome(onEmitOpt) ? Option$Some$0(onEmitOpt) : undefined;
  const hasFb = Option$isSome(fallbackOpt);
  const hasFail = Option$isSome(onFailureOpt);
  if (hasFb || hasFail) {
    const e = getExtra(inst);
    if (hasFb) e.fallback = Option$Some$0(fallbackOpt);
    else delete e.fallback;
    if (hasFail) e.onFailure = Option$Some$0(onFailureOpt);
    else delete e.onFailure;
  } else if (inst.extra !== undefined) {
    delete inst.extra.fallback;
    delete inst.extra.onFailure;
  }
  return undefined;
}

// Generic cold Option & lazy Map/Set/Vec accessors on `inst.extra`
// Presence is tracked explicitly via hasOwnProperty/delete so `Some(Nil)` (`undefined`)
// is never confused with `None`.
export function inst_extra_opt(inst, field) {
  const e = inst.extra;
  if (e === undefined || !HAS_OWN.call(e, field)) return Option$None();
  return Option$Some(e[field]);
}
export function inst_extra_has(inst, field) {
  const e = inst.extra;
  return e !== undefined && HAS_OWN.call(e, field);
}
export function inst_set_extra_opt(inst, field, opt) {
  if (Option$isSome(opt)) {
    getExtra(inst)[field] = Option$Some$0(opt);
  } else if (inst.extra !== undefined) {
    delete inst.extra[field];
  }
  return undefined;
}
export function inst_has_coll(inst, field) {
  const e = inst.extra;
  if (e === undefined || !HAS_OWN.call(e, field)) return false;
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
  if (e === undefined || !HAS_OWN.call(e, field)) return Option$None();
  const m = e[field];
  if (m === undefined || !m.has(key)) return Option$None();
  return Option$Some(m.get(key));
}
export function inst_map_delete(inst, field, key) {
  const e = inst.extra;
  if (e !== undefined && HAS_OWN.call(e, field) && e[field] !== undefined) {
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
  if (e !== undefined && HAS_OWN.call(e, field) && e[field] !== undefined) {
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
  if (e === undefined || !HAS_OWN.call(e, field)) return EMPTY_VEC;
  const c = e[field];
  if (c === undefined) return EMPTY_VEC;
  if (Array.isArray(c)) return c;
  if (c.size === 0) return EMPTY_VEC;
  return Array.from(c.values());
}
export function inst_clear_coll(inst, field) {
  const e = inst.extra;
  if (e !== undefined && HAS_OWN.call(e, field)) {
    const c = e[field];
    if (c !== undefined) {
      if (Array.isArray(c)) c.length = 0;
      else c.clear();
    }
    delete e[field];
  }
  return undefined;
}

// Lazy slots
export function inst_set_slots_list(inst, slotsList) {
  if (!List$isNonEmpty(slotsList)) {
    if (inst.extra !== undefined) delete inst.extra.slots;
    return undefined;
  }
  const m = new Map();
  let cur = slotsList;
  while (List$isNonEmpty(cur)) {
    const pair = List$NonEmpty$first(cur);
    m.set(pair[0], pair[1]);
    cur = List$NonEmpty$rest(cur);
  }
  getExtra(inst).slots = m;
  return undefined;
}
export function inst_get_slot(inst, name, emptyNode) {
  const e = inst.extra;
  if (e === undefined || !HAS_OWN.call(e, "slots") || e.slots === undefined) {
    return emptyNode;
  }
  return e.slots.has(name) ? e.slots.get(name) : emptyNode;
}

// --- Cached Single Event Name List & Static Bound Dispatch ---

const SINGLE_EVENT_NAMES = /*#__PURE__*/ Object.create(null);

export function single_event_names(name) {
  let cached = SINGLE_EVENT_NAMES[name];
  if (cached === undefined) {
    cached = List$NonEmpty(name, List$Empty());
    SINGLE_EVENT_NAMES[name] = cached;
  }
  return cached;
}

export function make_static_bound_dispatch(erasedMsg) {
  const fn = () => Option$Some(erasedMsg);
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

// --- Native Stable List Sort ---

export function str_cmp_int(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

export function sort_list(list, cmpInt) {
  if (!List$isNonEmpty(list) || !List$isNonEmpty(List$NonEmpty$rest(list))) {
    return list;
  }
  const arr = [];
  let cur = list;
  while (List$isNonEmpty(cur)) {
    arr.push(List$NonEmpty$first(cur));
    cur = List$NonEmpty$rest(cur);
  }
  arr.sort(cmpInt);
  return arrayToList(arr);
}

// --- Tree-Shakeable Head Engine Registry (Registered only when `*_with_head*` is called) ---

let registeredHeadFold = null;
let registeredHeadSig = null;

export function register_head_engine(foldFn, sigFn) {
  registeredHeadFold = foldFn;
  registeredHeadSig = sigFn;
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

// --- Tree-Shakeable Element Mount Engine Registry ---

let regMountAttach = null;
let regMountPatch = null;
let regMountStopAll = null;
let regMountRestartAll = null;

export function register_mount_engine(
  attachFn,
  patchFn,
  stopAllFn,
  restartAllFn,
) {
  regMountAttach = attachFn;
  regMountPatch = patchFn;
  regMountStopAll = stopAllFn;
  regMountRestartAll = restartAllFn;
  return undefined;
}

export function call_mount_attach(env, dom, mounts) {
  return regMountAttach === null
    ? Option$None()
    : regMountAttach(env, dom, mounts);
}

export function call_mount_patch(env, dom, oldMounts, newMounts) {
  return regMountPatch === null
    ? Option$None()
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

export function register_cmd_engine(
  enqueueFn,
  cancelAllFn,
  isRunningFn,
  collectFn,
) {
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
  return regCmdIsRunning === null
    ? false
    : regCmdIsRunning(inst, name, groupOpt);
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

export function register_share_engine(
  initFn,
  bindFn,
  unbindFn,
  readFn,
  syncFn,
  sendFn,
) {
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
    ? Result$Ok(undefined)
    : regShareInit(inst, shares, unpack, model, props);
}
export function call_share_bind(inst, reads, unpack) {
  return regShareBind === null
    ? Result$Ok(undefined)
    : regShareBind(inst, reads, unpack);
}
export function call_share_unbind(inst) {
  if (regShareUnbind !== null) regShareUnbind(inst);
  return undefined;
}
export function call_share_read(inst, keyId) {
  return regShareRead === null ? Option$None() : regShareRead(inst, keyId);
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
export function call_ka_restore(
  env,
  owner,
  key,
  parentDom,
  anchor,
  patchFn,
  mountFresh,
) {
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
