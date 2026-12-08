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
// Sentinel distinguishing absent optional slots from present `Nil` (`undefined`)
// without calling `delete` on monomorphic `LuiExtra` instances.
const ABSENT = /*#__PURE__*/ Symbol("lui.absent");
let uidCounter = 0;

let featureRegistryKeySingleton = ABSENT;
export function feature_registry_key_once(make) {
  if (featureRegistryKeySingleton === ABSENT) {
    featureRegistryKeySingleton = make();
  }
  return featureRegistryKeySingleton;
}

let queryClientKeySingleton = ABSENT;
export function query_client_key_once(make) {
  if (queryClientKeySingleton === ABSENT) {
    queryClientKeySingleton = make();
  }
  return queryClientKeySingleton;
}

let featureProviderSingleton = ABSENT;
export function feature_provider_once(make) {
  if (featureProviderSingleton === ABSENT) {
    featureProviderSingleton = make();
  }
  return featureProviderSingleton;
}

let htmlSubDocKeySingleton = ABSENT;
export function html_sub_document_key_once(make) {
  if (htmlSubDocKeySingleton === ABSENT) {
    htmlSubDocKeySingleton = make();
  }
  return htmlSubDocKeySingleton;
}

let htmlSubWinKeySingleton = ABSENT;
export function html_sub_window_key_once(make) {
  if (htmlSubWinKeySingleton === ABSENT) {
    htmlSubWinKeySingleton = make();
  }
  return htmlSubWinKeySingleton;
}

let htmlSubRafKeySingleton = ABSENT;
export function html_sub_raf_key_once(make) {
  if (htmlSubRafKeySingleton === ABSENT) {
    htmlSubRafKeySingleton = make();
  }
  return htmlSubRafKeySingleton;
}

let htmlSubEveryKeySingleton = ABSENT;
export function html_sub_every_key_once(make) {
  if (htmlSubEveryKeySingleton === ABSENT) {
    htmlSubEveryKeySingleton = make();
  }
  return htmlSubEveryKeySingleton;
}

let htmlSubPopstateKeySingleton = ABSENT;
export function html_sub_popstate_key_once(make) {
  if (htmlSubPopstateKeySingleton === ABSENT) {
    htmlSubPopstateKeySingleton = make();
  }
  return htmlSubPopstateKeySingleton;
}

const TEST_NODE_BRANDS = /*#__PURE__*/ new WeakSet();
const BROWSER_HOST_BRANDS = /*#__PURE__*/ new WeakSet();
const BROWSER_NODE_BRANDS = /*#__PURE__*/ new WeakSet();

export function register_test_node(node) {
  if (node !== null && typeof node === "object") {
    TEST_NODE_BRANDS.add(node);
  }
  return node;
}

export function is_test_node(node) {
  return node !== null && typeof node === "object" && TEST_NODE_BRANDS.has(node);
}

export function mark_browser_host(host) {
  if (host !== null && typeof host === "object") {
    BROWSER_HOST_BRANDS.add(host);
  }
  return host;
}

export function is_browser_host(host) {
  return host !== null && typeof host === "object" && BROWSER_HOST_BRANDS.has(host);
}

export function register_browser_node(node) {
  if (node !== null && typeof node === "object" && !TEST_NODE_BRANDS.has(node)) {
    BROWSER_NODE_BRANDS.add(node);
  }
  return node;
}

export function is_browser_node(node) {
  return node !== null && typeof node === "object" && BROWSER_NODE_BRANDS.has(node);
}

export function formatError(err) {
  try {
    if (err instanceof Error) {
      return err.message || String(err);
    }
    return String(err);
  } catch (_) {
    return "Unknown error";
  }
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

// Conservative single-level shallow equality pre-check for plain records (Option A).
// Isolation layer over Gleam's `prelude.mjs:isEqual` allocation overhead:
// ONLY returns `true` when guaranteed equal to Gleam `a == b`; returns `false`
// for every non-plain, custom-equals, 0-key, nested-unequal, or NaN case so the
// Gleam caller unconditionally falls back to native `a == b`.
export function shallow_record_equal(a, b) {
  if (a === b) return true;
  if (typeof a !== "object" || typeof b !== "object" || a === null || b === null) {
    return false;
  }
  const ctor = a.constructor;
  if (ctor !== b.constructor) return false;
  if (
    Array.isArray(a) ||
    a instanceof Date ||
    a instanceof RegExp ||
    a instanceof Map ||
    a instanceof Set ||
    a instanceof globalThis.Error ||
    a instanceof Promise ||
    a instanceof WeakMap ||
    a instanceof WeakSet ||
    (a.buffer instanceof ArrayBuffer && a.BYTES_PER_ELEMENT)
  ) {
    return false;
  }
  const proto = Object.getPrototypeOf(a);
  if (proto !== null && typeof proto.equals === "function") return false;
  let countA = 0;
  for (const k in a) {
    if (!HAS_OWN.call(a, k) || !HAS_OWN.call(b, k) || a[k] !== b[k]) {
      return false;
    }
    countA++;
  }
  if (countA === 0) return false;
  let countB = 0;
  for (const k in b) {
    if (!HAS_OWN.call(b, k)) return false;
    countB++;
  }
  return countA === countB;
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

export function try_call1_phase(fn, a, phase) {
  try {
    return Result$Ok(fn(a));
  } catch (err) {
    return Result$Error([phase, formatError(err)]);
  }
}

export function try_call3_phase(fn, a, b, c, phase) {
  try {
    return Result$Ok(fn(a, b, c));
  } catch (err) {
    return Result$Error([phase, formatError(err)]);
  }
}

export function try_finally(body, cleanup) {
  try {
    return body();
  } finally {
    cleanup();
  }
}

// --- JSON, Query v2 Snapshot, Escaping, URI & Security ---

export function is_safe_int(value) {
  return typeof value === "number" && Number.isSafeInteger(value);
}

export function is_finite_float(value) {
  return typeof value === "number" && Number.isFinite(value);
}

function isJsonWirePrimitive(value) {
  if (value === null) return true;
  const t = typeof value;
  return t === "string" || t === "boolean" || (t === "number" && Number.isFinite(value));
}

function checkJsonWire(value, visiting, verified) {
  if (isJsonWirePrimitive(value)) return true;
  if (typeof value !== "object") return false;
  if (visiting.has(value)) return false;
  if (verified.has(value)) return true;

  if (Array.isArray(value)) {
    if (Object.getPrototypeOf(value) !== Array.prototype) return false;
    if (Object.getOwnPropertySymbols(value).length > 0) return false;
    const len = value.length;
    if (Object.getOwnPropertyNames(value).length !== len + 1) return false;
    visiting.add(value);
    for (let i = 0; i < len; i++) {
      const desc = Object.getOwnPropertyDescriptor(value, i);
      if (!desc || !("value" in desc) || !desc.enumerable) {
        visiting.delete(value);
        return false;
      }
      const elem = desc.value;
      if (!isJsonWirePrimitive(elem) && !checkJsonWire(elem, visiting, verified)) {
        visiting.delete(value);
        return false;
      }
    }
    visiting.delete(value);
    verified.add(value);
    return true;
  }

  const proto = Object.getPrototypeOf(value);
  if (proto !== Object.prototype && proto !== null) return false;
  if (Object.getOwnPropertySymbols(value).length > 0) return false;
  const keys = Object.getOwnPropertyNames(value);
  visiting.add(value);
  for (let i = 0; i < keys.length; i++) {
    const desc = Object.getOwnPropertyDescriptor(value, keys[i]);
    if (!desc || !("value" in desc) || !desc.enumerable) {
      visiting.delete(value);
      return false;
    }
    const v = desc.value;
    if (!isJsonWirePrimitive(v) && !checkJsonWire(v, visiting, verified)) {
      visiting.delete(value);
      return false;
    }
  }
  visiting.delete(value);
  verified.add(value);
  return true;
}

export function is_json_wire(value) {
  if (isJsonWirePrimitive(value)) return true;
  if (typeof value !== "object") return false;
  return checkJsonWire(value, new Set(), new Set());
}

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
      if (val === undefined) {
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

export function try_encode_uri_component(s) {
  try {
    return Result$Ok(encodeURIComponent(s));
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

function toWellFormedUtf16(s) {
  if (typeof s.toWellFormed === "function") return s.toWellFormed();
  let out = "";
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdbff) {
      const next = i + 1 < s.length ? s.charCodeAt(i + 1) : 0;
      if (next >= 0xdc00 && next <= 0xdfff) {
        out += s[i] + s[i + 1];
        i++;
      } else {
        out += "\uFFFD";
      }
    } else if (c >= 0xdc00 && c <= 0xdfff) {
      out += "\uFFFD";
    } else {
      out += s[i];
    }
  }
  return out;
}

export function encode_uri_component_lossy(s) {
  try {
    return encodeURIComponent(s);
  } catch (_) {
    return encodeURIComponent(toWellFormedUtf16(String(s)));
  }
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

// --- Host-Neutral HTML/SVG Tag, Attribute, Style, Data & URL Validators ---

function isAsciiAlpha(cp) {
  return (cp >= 97 && cp <= 122) || (cp >= 65 && cp <= 90);
}

function isAsciiDigit(cp) {
  return cp >= 48 && cp <= 57;
}

function isNonCharacter(cp) {
  return (cp >= 0xfdd0 && cp <= 0xfdef) || (cp & 0xffff) >= 0xfffe;
}

function isPcenUnicode(cp) {
  return (
    cp === 0xb7 ||
    (cp >= 0xc0 && cp <= 0xd6) ||
    (cp >= 0xd8 && cp <= 0xf6) ||
    (cp >= 0xf8 && cp <= 0x37d) ||
    (cp >= 0x37f && cp <= 0x1fff) ||
    cp === 0x200c ||
    cp === 0x200d ||
    cp === 0x203f ||
    cp === 0x2040 ||
    (cp >= 0x2070 && cp <= 0x218f) ||
    (cp >= 0x2c00 && cp <= 0x2fef) ||
    (cp >= 0x3001 && cp <= 0xd7ff) ||
    (cp >= 0xf900 && cp <= 0xfdcf) ||
    (cp >= 0xfdf0 && cp <= 0xfffd) ||
    (cp >= 0x10000 && cp <= 0xeffff && !isNonCharacter(cp))
  );
}

export function ascii_lower(s) {
  let out = null;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 65 && c <= 90) {
      if (out === null) out = s.slice(0, i);
      out += String.fromCharCode(c + 32);
    } else if (out !== null) {
      out += s[i];
    }
  }
  return out === null ? s : out;
}

function eqAsciiLower(s, lowerLit) {
  for (let i = 0; i < lowerLit.length; i++) {
    const expected = lowerLit.charCodeAt(i);
    const actual = s.charCodeAt(i);
    if (actual === expected) continue;
    if (expected >= 97 && expected <= 122 && actual === expected - 32) continue;
    return false;
  }
  return true;
}

function isForbiddenAttrAscii(c) {
  return (
    c <= 0x20 ||
    c === 0x22 ||
    c === 0x27 ||
    c === 0x2f ||
    c === 0x3c ||
    c === 0x3d ||
    c === 0x3e ||
    c === 0x60 ||
    c === 0x7f
  );
}

function isForbiddenAttrNonAscii(cp) {
  return cp <= 0x9f || cp === 0x2028 || cp === 0x2029 || isNonCharacter(cp);
}

function validCustomStyleFrom(s, start) {
  const len = s.length;
  for (let i = start; i < len; i++) {
    const c = s.charCodeAt(i);
    if (c < 0x80) {
      if (
        c <= 0x20 ||
        c === 0x22 ||
        c === 0x27 ||
        c === 0x28 ||
        c === 0x29 ||
        c === 0x2f ||
        c === 0x3a ||
        c === 0x3b ||
        c === 0x3c ||
        c === 0x3e ||
        c === 0x5c ||
        c === 0x7b ||
        c === 0x7d ||
        c === 0x7f
      ) {
        return false;
      }
    } else {
      const cp = s.codePointAt(i);
      if (cp > 0xffff) i++;
      if (cp <= 0x9f || cp === 0x2028 || cp === 0x2029 || isNonCharacter(cp)) {
        return false;
      }
    }
  }
  return true;
}

export function valid_tag_name_js(svg, name) {
  const len = name.length;
  if (len === 0) return false;
  if (!isAsciiAlpha(name.charCodeAt(0))) return false;
  if (svg) {
    for (let i = 1; i < len; i++) {
      const c = name.charCodeAt(i);
      if (!(isAsciiAlpha(c) || isAsciiDigit(c) || c === 45)) return false;
    }
    return true;
  }
  for (let i = 1; i < len; i++) {
    const c = name.charCodeAt(i);
    if (c < 0x80) {
      if (
        !(
          (c >= 97 && c <= 122) ||
          (c >= 65 && c <= 90) ||
          (c >= 48 && c <= 57) ||
          c === 45 ||
          c === 46 ||
          c === 95
        )
      ) {
        return false;
      }
    } else {
      const cp = name.codePointAt(i);
      if (cp > 0xffff) i++;
      if (!isPcenUnicode(cp)) return false;
    }
  }
  return true;
}

export function valid_attribute_name_js(svg, name) {
  const len = name.length;
  if (len === 0) return false;
  if (len === 8 && eqAsciiLower(name, "data-eui")) return false;
  if (!svg) {
    let prevWasColon = false;
    for (let i = 0; i < len; i++) {
      const c = name.charCodeAt(i);
      if (c < 0x80) {
        if ((c >= 97 && c <= 122) || c === 45) {
          prevWasColon = false;
          continue;
        }
        if (isForbiddenAttrAscii(c)) return false;
        if (c === 58) {
          if (i === 0 || prevWasColon) return false;
          prevWasColon = true;
        } else {
          prevWasColon = false;
        }
      } else {
        const cp = name.codePointAt(i);
        if (cp > 0xffff) i++;
        if (isForbiddenAttrNonAscii(cp)) return false;
        prevWasColon = false;
      }
    }
    return !prevWasColon;
  }
  let expectSegmentStart = true;
  let seenColon = false;
  for (let i = 0; i < len; i++) {
    const c = name.charCodeAt(i);
    if (c < 0x80) {
      if (isForbiddenAttrAscii(c)) return false;
      if (c === 58) {
        if (expectSegmentStart || seenColon) return false;
        expectSegmentStart = true;
        seenColon = true;
      } else if (expectSegmentStart) {
        if (!isAsciiAlpha(c) && c !== 95) return false;
        expectSegmentStart = false;
      }
    } else {
      if (expectSegmentStart) return false;
      const cp = name.codePointAt(i);
      if (cp > 0xffff) i++;
      if (isForbiddenAttrNonAscii(cp)) return false;
    }
  }
  return !expectSegmentStart;
}

export function valid_style_name_js(name) {
  const len = name.length;
  if (len === 0) return false;
  const c0 = name.charCodeAt(0);
  if (c0 === 45 && name.charCodeAt(1) === 45) {
    return len > 2 && validCustomStyleFrom(name, 2);
  }
  const start = c0 === 45 ? 1 : 0;
  if (!isAsciiAlpha(name.charCodeAt(start))) return false;
  for (let i = start + 1; i < len; i++) {
    const c = name.charCodeAt(i);
    if (!(isAsciiAlpha(c) || isAsciiDigit(c) || c === 45)) return false;
  }
  return true;
}

export function valid_data_attribute_js(name) {
  if (
    name.length <= 5 ||
    (name.charCodeAt(0) | 32) !== 100 ||
    (name.charCodeAt(1) | 32) !== 97 ||
    (name.charCodeAt(2) | 32) !== 116 ||
    (name.charCodeAt(3) | 32) !== 97 ||
    name.charCodeAt(4) !== 45
  ) {
    return false;
  }
  return valid_attribute_name_js(false, name);
}

export function url_attribute_js(svg, name) {
  switch (name.length) {
    case 2:
      return svg && (eqAsciiLower(name, "to") || eqAsciiLower(name, "by"));
    case 3:
      return eqAsciiLower(name, "src");
    case 4:
      return (
        eqAsciiLower(name, "href") ||
        eqAsciiLower(name, "data") ||
        (svg && eqAsciiLower(name, "from"))
      );
    case 6:
      return (
        eqAsciiLower(name, "action") || (svg && eqAsciiLower(name, "values"))
      );
    case 10:
      return (
        eqAsciiLower(name, "formaction") || eqAsciiLower(name, "xlink:href")
      );
    default:
      return false;
  }
}

// --- Unified Host-Neutral HTML, Event & Head Policy (Candidate #5) ---

const DIRECT_EVENTS = /*#__PURE__*/ new Set([
  "focus",
  "blur",
  "scroll",
  "load",
  "error",
  "mouseenter",
  "mouseleave",
  "pointerenter",
  "pointerleave",
  "toggle",
  "close",
  "cancel",
]);

export function is_direct_event(name) {
  return DIRECT_EVENTS.has(name);
}

const HTML_BOOLEAN_ATTRS = /*#__PURE__*/ new Set([
  "disabled",
  "hidden",
  "checked",
  "selected",
  "readonly",
  "required",
  "multiple",
  "autofocus",
  "open",
  "novalidate",
  "controls",
  "autoplay",
  "loop",
  "muted",
  "playsinline",
  "defer",
  "async",
  "ismap",
  "reversed",
  "inert",
  "allowfullscreen",
  "nomodule",
  "default",
]);

export function is_html_boolean_attr(name) {
  return HTML_BOOLEAN_ATTRS.has(ascii_lower(name));
}

const CONTROLLED_PROPS = /*#__PURE__*/ new Set([
  "value",
  "checked",
  "selected",
  "open",
  "popoverOpen",
]);

export function is_controlled_prop(name) {
  return CONTROLLED_PROPS.has(name);
}

export function allow_head_link_attr(name, value) {
  if (!valid_attribute_name_js(false, name)) return false;
  const lower = ascii_lower(name);
  if (
    lower === "rel" ||
    lower === "href" ||
    lower === "data-eui" ||
    (lower.length >= 2 &&
      lower.charCodeAt(0) === 111 &&
      lower.charCodeAt(1) === 110)
  ) {
    return false;
  }
  if (url_attribute_js(false, name) && is_blocked_url(value)) {
    return false;
  }
  return true;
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
const F_PARKED_SELF = 1 << 10;
const F_PLACEHOLDER = 1 << 11;
const F_NS_SVG = 1 << 12;
const F_FAILED = 1 << 13;
const F_HAS_LAST_PARTS = 1 << 14;

class LuiExtra {
  constructor() {
    this.path = ABSENT;
    this.escapedPath = ABSENT;
    this.pathPrefix = ABSENT;
    this.fallback = ABSENT;
    this.onFailure = ABSENT;
    this.failureReason = ABSENT;
    this.headlessRender = ABSENT;
    this.lastParts = ABSENT;
    this.lazyUnsub = ABSENT;
    this.mountCursor = ABSENT;
    this.parentAnchor = ABSENT;
    this.parentAnchorUp = ABSENT;
    this.stateCodec = ABSENT;
    this.keptBacklink = ABSENT;
    this.pendingObservers = ABSENT;
    this.slots = undefined;
    this.slotOutlets = undefined;
    this.refs = undefined;
    this.children = undefined;
    this.keptChildren = undefined;
    this.activeSubs = undefined;
    this.activeObservers = undefined;
    this.runningCmds = undefined;
    this.readBindings = undefined;
    this.sharedChannels = undefined;
    this.custom = null;
  }
}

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
    this.defId = 0;
    this.props = props;
    this.model = ABSENT;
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
    e = new LuiExtra();
    inst.extra = e;
  }
  return e;
}

function getColl(e, field) {
  if (field !== "custom" && HAS_OWN.call(e, field)) return e[field];
  return e.custom !== null ? e.custom.get(field) : undefined;
}

function setColl(e, field, val) {
  if (field !== "custom" && HAS_OWN.call(e, field)) {
    e[field] = val;
  } else if (val === undefined) {
    if (e.custom !== null) e.custom.delete(field);
  } else {
    if (e.custom === null) e.custom = new Map();
    e.custom.set(field, val);
  }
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
export function inst_key(inst) {
  return inst.key;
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
  if (e !== undefined && e.path !== ABSENT) {
    return e.path;
  }
  const seg =
    escape_path_segment(inst.name) + "[" + escape_path_segment(inst.key) + "]";
  let base;
  if (e !== undefined && e.pathPrefix !== ABSENT) {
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

// Live ContextInstance accessors (zero-closure ViewContext / PartContext / UpdateContext)
export function ctx_instance_id(inst) {
  return inst.id;
}
export function ctx_instance_depth(inst) {
  return inst.depth;
}
export function ctx_instance_path(inst) {
  return inst_path(inst);
}
export function ctx_instance_escaped_path(inst) {
  const e = inst.extra;
  if (e !== undefined && e.escapedPath !== ABSENT) {
    return e.escapedPath;
  }
  if (e !== undefined && e.path !== ABSENT) {
    const esc = escape_id_segment(e.path);
    e.escapedPath = esc;
    return esc;
  }
  if (
    (e === undefined || e.pathPrefix === ABSENT) &&
    !PATH_SPECIAL_RE.test(inst.name) &&
    !PATH_SPECIAL_RE.test(inst.key)
  ) {
    const seg =
      escape_id_segment(inst.name) + "_2j_" + escape_id_segment(inst.key) + "_2l_";
    const full =
      inst.parent !== undefined
        ? ctx_instance_escaped_path(inst.parent) + "_1b_" + seg
        : seg;
    getExtra(inst).escapedPath = full;
    return full;
  }
  const esc = escape_id_segment(inst_path(inst));
  getExtra(inst).escapedPath = esc;
  return esc;
}

// Dedicated fast flag & LuiExtra accessors (zero `Some` boxing on hot paths)
export function inst_is_headless(inst) { return (inst.flags & F_IS_HEADLESS) !== 0; }
export function inst_has_head(inst) { return (inst.flags & F_HAS_HEAD) !== 0; }
export function inst_restores_state(inst) { return (inst.flags & F_RESTORE) !== 0; }
export function inst_is_dirty(inst) { return (inst.flags & F_DIRTY) !== 0; }
export function inst_is_rendering(inst) { return (inst.flags & F_RENDERING) !== 0; }
export function inst_is_disposed(inst) { return (inst.flags & F_DISPOSED) !== 0; }
export function inst_is_parked(inst) { return (inst.flags & F_PARKED) !== 0; }
export function inst_is_deferred(inst) { return (inst.flags & F_DEFERRED) !== 0; }
export function inst_is_lazy_subscribed(inst) { return (inst.flags & F_LAZY_SUBSCRIBED) !== 0; }
export function inst_is_in_id_map(inst) { return (inst.flags & F_IN_ID_MAP) !== 0; }
export function inst_is_parked_self(inst) { return (inst.flags & F_PARKED_SELF) !== 0; }
export function inst_is_placeholder(inst) { return (inst.flags & F_PLACEHOLDER) !== 0; }
export function inst_is_disposed_or_parked(inst) { return (inst.flags & (F_DISPOSED | F_PARKED)) !== 0; }
export function inst_is_disposed_or_failed(inst) { return (inst.flags & (F_DISPOSED | F_FAILED)) !== 0; }
export function inst_set_dirty(inst, v) { if (v) inst.flags |= F_DIRTY; else inst.flags &= ~F_DIRTY; }
export function inst_set_rendering(inst, v) { if (v) inst.flags |= F_RENDERING; else inst.flags &= ~F_RENDERING; }
export function inst_set_disposed(inst, v) { if (v) inst.flags |= F_DISPOSED; else inst.flags &= ~F_DISPOSED; }
export function inst_set_parked(inst, v) { if (v) inst.flags |= F_PARKED; else inst.flags &= ~F_PARKED; }
export function inst_set_deferred(inst, v) { if (v) inst.flags |= F_DEFERRED; else inst.flags &= ~F_DEFERRED; }
export function inst_set_lazy_subscribed(inst, v) { if (v) inst.flags |= F_LAZY_SUBSCRIBED; else inst.flags &= ~F_LAZY_SUBSCRIBED; }
export function inst_set_in_id_map(inst, v) { if (v) inst.flags |= F_IN_ID_MAP; else inst.flags &= ~F_IN_ID_MAP; }
export function inst_set_parked_self(inst, v) { if (v) inst.flags |= F_PARKED_SELF; else inst.flags &= ~F_PARKED_SELF; }
export function inst_set_placeholder(inst, v) { if (v) inst.flags |= F_PLACEHOLDER; else inst.flags &= ~F_PLACEHOLDER; }
export function inst_is_svg(inst) {
  return (inst.flags & F_NS_SVG) !== 0;
}
export function inst_set_svg(inst, isSvg) {
  if (isSvg) inst.flags |= F_NS_SVG;
  else inst.flags &= ~F_NS_SVG;
  return undefined;
}
export function inst_is_failed(inst) {
  return (inst.flags & F_FAILED) !== 0;
}
export function inst_set_failed(inst, reason) {
  inst.flags |= F_FAILED;
  getExtra(inst).failureReason = reason;
  return undefined;
}
export function inst_failure_reason(inst) {
  if ((inst.flags & F_FAILED) === 0) return Option$None();
  const e = inst.extra;
  return Option$Some(
    e !== undefined && e.failureReason !== ABSENT ? e.failureReason : "",
  );
}
export function inst_headless_render(inst) {
  const e = inst.extra;
  if (e === undefined || e.headlessRender === ABSENT) return Option$None();
  return Option$Some(e.headlessRender);
}
export function inst_update_headless_render(inst, renderFn) {
  const e = getExtra(inst);
  const same = Object.is(e.headlessRender, renderFn);
  e.headlessRender = renderFn;
  return same;
}
export function inst_has_last_parts(inst) {
  return (inst.flags & F_HAS_LAST_PARTS) !== 0;
}
export function inst_last_parts(inst) {
  if ((inst.flags & F_HAS_LAST_PARTS) === 0) return Option$None();
  return Option$Some(
    inst.extra !== undefined ? inst.extra.lastParts : undefined,
  );
}
export function inst_last_parts_unchecked(inst) {
  return inst.extra.lastParts;
}
export function inst_set_last_parts(inst, parts) {
  getExtra(inst).lastParts = parts;
  inst.flags |= F_HAS_LAST_PARTS;
  return undefined;
}
export function inst_clear_last_parts(inst) {
  inst.flags &= ~F_HAS_LAST_PARTS;
  const e = inst.extra;
  if (e !== undefined && e.lastParts !== ABSENT) {
    e.lastParts = ABSENT;
  }
  return undefined;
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
export function inst_def_id(inst) {
  return inst.defId;
}
export function inst_set_def_id(inst, id) {
  inst.defId = id;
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
export function inst_model_opt(inst) {
  return inst.model === ABSENT ? Option$None() : Option$Some(inst.model);
}
export function inst_set_model(inst, v) {
  inst.model = v;
  return undefined;
}
export function inst_on_emit(inst) {
  return inst.onEmit === undefined ? Option$None() : Option$Some(inst.onEmit);
}
export function inst_set_on_emit(inst, fn) {
  inst.onEmit = fn;
  return undefined;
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
    e.parentAnchorUp = ABSENT;
    e.parentAnchor = ABSENT;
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
    e.parentAnchor = ABSENT;
  } else {
    const e = inst.extra;
    if (e !== undefined) {
      e.parentAnchorUp = ABSENT;
      e.parentAnchor = ABSENT;
    }
  }
  return undefined;
}
export function inst_update_callbacks(inst, onEmitOpt, fallbackOpt, onFailureOpt) {
  inst.onEmit = Option$isSome(onEmitOpt) ? Option$Some$0(onEmitOpt) : undefined;
  return inst_update_error_callbacks(inst, fallbackOpt, onFailureOpt);
}
export function inst_update_callbacks_with_emit(inst, onEmit, fallbackOpt, onFailureOpt) {
  inst.onEmit = onEmit;
  return inst_update_error_callbacks(inst, fallbackOpt, onFailureOpt);
}
export function inst_update_callbacks_no_emit(inst, fallbackOpt, onFailureOpt) {
  inst.onEmit = undefined;
  return inst_update_error_callbacks(inst, fallbackOpt, onFailureOpt);
}
function inst_update_error_callbacks(inst, fallbackOpt, onFailureOpt) {
  const hasFb = Option$isSome(fallbackOpt);
  const hasFail = Option$isSome(onFailureOpt);
  if (hasFb || hasFail) {
    const e = getExtra(inst);
    e.fallback = hasFb ? Option$Some$0(fallbackOpt) : ABSENT;
    e.onFailure = hasFail ? Option$Some$0(onFailureOpt) : ABSENT;
  } else {
    const e = inst.extra;
    if (e !== undefined) {
      if (e.fallback !== ABSENT) e.fallback = ABSENT;
      if (e.onFailure !== ABSENT) e.onFailure = ABSENT;
    }
  }
  return undefined;
}

function isOptExtraSlot(field) {
  switch (field) {
    case "path":
    case "pathPrefix":
    case "fallback":
    case "onFailure":
    case "failureReason":
    case "headlessRender":
    case "lastParts":
    case "lazyUnsub":
    case "mountCursor":
    case "parentAnchor":
    case "parentAnchorUp":
    case "stateCodec":
    case "keptBacklink":
    case "pendingObservers":
      return true;
    default:
      return false;
  }
}

// Generic cold Option & lazy Map/Set/Vec accessors on monomorphic `LuiExtra`
// Presence is tracked explicitly via `ABSENT` / flags / `Map.has` so `Some(Nil)` (`undefined`)
// is never confused with `None`, and `delete` is never called on `LuiExtra`.
export function inst_extra_opt(inst, field) {
  const e = inst.extra;
  if (e === undefined) return Option$None();
  if (isOptExtraSlot(field)) {
    const v = e[field];
    return v === ABSENT ? Option$None() : Option$Some(v);
  }
  const c = e.custom;
  if (c === null || !c.has(field)) return Option$None();
  return Option$Some(c.get(field));
}
export function inst_set_extra_opt(inst, field, opt) {
  if (Option$isSome(opt)) {
    const e = getExtra(inst);
    const val = Option$Some$0(opt);
    if (isOptExtraSlot(field)) {
      e[field] = val;
      if (field === "lastParts") inst.flags |= F_HAS_LAST_PARTS;
      else if (field === "failureReason") inst.flags |= F_FAILED;
    } else {
      if (e.custom === null) e.custom = new Map();
      e.custom.set(field, val);
    }
  } else {
    const e = inst.extra;
    if (e !== undefined) {
      if (isOptExtraSlot(field)) {
        e[field] = ABSENT;
        if (field === "lastParts") inst.flags &= ~F_HAS_LAST_PARTS;
        else if (field === "failureReason") inst.flags &= ~F_FAILED;
      } else if (e.custom !== null) {
        e.custom.delete(field);
      }
    }
  }
  return undefined;
}
export function inst_has_coll(inst, field) {
  const e = inst.extra;
  if (e === undefined) return false;
  const c = getColl(e, field);
  if (c === undefined) return false;
  return c.size !== undefined ? c.size > 0 : c.length > 0;
}
export function inst_map_or_new(inst, field) {
  const e = getExtra(inst);
  let m = getColl(e, field);
  if (m === undefined) {
    m = new Map();
    setColl(e, field, m);
  }
  return m;
}
export function inst_map_get(inst, field, key) {
  const e = inst.extra;
  if (e === undefined) return Option$None();
  const m = getColl(e, field);
  if (m === undefined || !m.has(key)) return Option$None();
  return Option$Some(m.get(key));
}
export function inst_map_delete(inst, field, key) {
  const e = inst.extra;
  if (e !== undefined) {
    const m = getColl(e, field);
    if (m !== undefined) m.delete(key);
  }
  return undefined;
}
export function inst_set_or_new(inst, field) {
  const e = getExtra(inst);
  let s = getColl(e, field);
  if (s === undefined) {
    s = new Set();
    setColl(e, field, s);
  }
  return s;
}
export function inst_set_delete(inst, field, val) {
  const e = inst.extra;
  if (e !== undefined) {
    const s = getColl(e, field);
    if (s !== undefined) s.delete(val);
  }
  return undefined;
}
export function inst_vec_or_new(inst, field) {
  const e = getExtra(inst);
  let v = getColl(e, field);
  if (v === undefined) {
    v = [];
    setColl(e, field, v);
  }
  return v;
}
export function inst_coll_values_vec(inst, field) {
  const e = inst.extra;
  if (e === undefined) return EMPTY_VEC;
  const c = getColl(e, field);
  if (c === undefined) return EMPTY_VEC;
  if (Array.isArray(c)) return c;
  if (c.size === 0) return EMPTY_VEC;
  return Array.from(c.values());
}
export function inst_clear_coll(inst, field) {
  const e = inst.extra;
  if (e !== undefined) {
    const c = getColl(e, field);
    if (c !== undefined) {
      if (Array.isArray(c)) c.length = 0;
      else c.clear();
      setColl(e, field, undefined);
    }
  }
  return undefined;
}

// Lazy slots
export function inst_set_slots_list(inst, slotsList) {
  if (!List$isNonEmpty(slotsList)) {
    const e = inst.extra;
    if (e !== undefined && e.slots !== undefined) e.slots = undefined;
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
  if (e === undefined || e.slots === undefined) {
    return emptyNode;
  }
  return e.slots.has(name) ? e.slots.get(name) : emptyNode;
}

// --- Opaque ElementEvents (0B empty sentinel, 1-object in-place browser binding) ---

const NO_ELEMENT_EVENTS = /*#__PURE__*/ Object.freeze({});

class LuiBrowserEvents {
  constructor(tree, owner, handlers) {
    this.tree = tree;
    this.owner = owner;
    this.handlers = handlers;
  }
}

class LuiRecordEvents {
  constructor(handlers, state) {
    this.handlers = handlers;
    this.state = state;
  }
}

class LuiIndividualEvents {
  constructor(handlers) {
    this.handlers = handlers;
  }
}

export function ev_none() {
  return NO_ELEMENT_EVENTS;
}
export function ev_is_none(ev) {
  return ev === NO_ELEMENT_EVENTS;
}
export function ev_new_browser(tree, owner, handlers) {
  return new LuiBrowserEvents(tree, owner, handlers);
}
export function ev_is_browser(ev) {
  return ev instanceof LuiBrowserEvents;
}
export function ev_update_browser(ev, owner, handlers) {
  ev.owner = owner;
  ev.handlers = handlers;
  return undefined;
}
export function ev_browser_tree(ev) {
  return ev.tree;
}
export function ev_browser_owner(ev) {
  return ev.owner;
}
export function ev_handlers(ev) {
  return ev === NO_ELEMENT_EVENTS ? List$Empty() : ev.handlers;
}
export function ev_new_record(handlers, state) {
  return new LuiRecordEvents(handlers, state);
}
export function ev_is_record(ev) {
  return ev instanceof LuiRecordEvents;
}
export function ev_record_state(ev) {
  return ev.state;
}
export function ev_set_handlers(ev, handlers) {
  ev.handlers = handlers;
  return undefined;
}
export function ev_new_individual(handlers) {
  return new LuiIndividualEvents(handlers);
}
export function ev_is_individual(ev) {
  return ev instanceof LuiIndividualEvents;
}

// --- Cached Single Event Name List & Static Bound Dispatch ---

const SINGLE_EVENT_NAMES = /*#__PURE__*/ Object.create(null);
const SINGLE_EVENT_NAMES_LIMIT = 64;
let singleEventNamesCount = 0;

export function single_event_names(name) {
  let cached = SINGLE_EVENT_NAMES[name];
  if (cached !== undefined) return cached;
  const list = List$NonEmpty(name, List$Empty());
  if (singleEventNamesCount < SINGLE_EVENT_NAMES_LIMIT) {
    SINGLE_EVENT_NAMES[name] = list;
    singleEventNamesCount++;
  }
  return list;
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

let regObsReconcile = null;
let regObsStopAll = null;
let regObsPark = null;
let regObsUnpark = null;

export function register_observer_engine(
  reconcileFn,
  stopAllFn,
  parkFn,
  unparkFn,
) {
  regObsReconcile = reconcileFn;
  regObsStopAll = stopAllFn;
  regObsPark = parkFn;
  regObsUnpark = unparkFn;
  return undefined;
}
export function call_observer_reconcile(env, inst, observers) {
  if (regObsReconcile !== null) regObsReconcile(env, inst, observers);
  return undefined;
}
export function call_observer_stop_all(inst) {
  if (regObsStopAll !== null) regObsStopAll(inst);
  return undefined;
}
export function call_observer_park(inst) {
  if (regObsPark !== null) regObsPark(inst);
  return undefined;
}
export function call_observer_unpark(env, inst, observers) {
  if (regObsUnpark !== null) regObsUnpark(env, inst, observers);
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

// --- Tree-Shakeable Child, Headless, Head Tree & Slot Outlet Engine Registries ---

function requireReg(fn, name) {
  if (fn === null) throw new Error("lui: " + name + " not registered");
  return fn;
}

const opsCache = [null, null, null];
export function cached_ops(id, init) {
  return opsCache[id] ?? (opsCache[id] = init());
}

let regChildMount = null;
let regChildPatch = null;
let regChildFeatureMount = null;
let regChildFeaturePatch = null;
let regChildLazyMount = null;
let regChildLazyPatch = null;
let regLazyStatus = null;
let regLazySubscribe = null;

export function register_child_normal_engine(mountFn, patchFn) {
  if (regChildMount !== null) return undefined;
  regChildMount = mountFn;
  regChildPatch = patchFn;
  return undefined;
}
export function register_child_feature_engine(mountFn, patchFn) {
  if (regChildFeatureMount !== null) return undefined;
  regChildFeatureMount = mountFn;
  regChildFeaturePatch = patchFn;
  return undefined;
}
export function register_child_lazy_engine(
  mountFn,
  patchFn,
  statusFn,
  subscribeFn,
) {
  if (regChildLazyMount !== null) return undefined;
  regChildLazyMount = mountFn;
  regChildLazyPatch = patchFn;
  regLazyStatus = statusFn;
  regLazySubscribe = subscribeFn;
  return undefined;
}
export function call_child_mount(
  ops,
  tree,
  scope,
  spec,
  parentDom,
  anchor,
  cursor,
) {
  return requireReg(regChildMount, "child_engine.mount")(
    ops,
    tree,
    scope,
    spec,
    parentDom,
    anchor,
    cursor,
  );
}
export function call_child_patch(
  ops,
  tree,
  scope,
  oldMounted,
  inst,
  spec,
  parentDom,
  anchor,
) {
  return requireReg(regChildPatch, "child_engine.patch")(
    ops,
    tree,
    scope,
    oldMounted,
    inst,
    spec,
    parentDom,
    anchor,
  );
}
export function call_child_feature_mount(
  ops,
  tree,
  scope,
  spec,
  parentDom,
  anchor,
  cursor,
) {
  return requireReg(regChildFeatureMount, "child_engine.feature_mount")(
    ops,
    tree,
    scope,
    spec,
    parentDom,
    anchor,
    cursor,
  );
}
export function call_child_feature_patch(
  ops,
  tree,
  scope,
  oldMounted,
  inst,
  spec,
  parentDom,
  anchor,
) {
  return requireReg(regChildFeaturePatch, "child_engine.feature_patch")(
    ops,
    tree,
    scope,
    oldMounted,
    inst,
    spec,
    parentDom,
    anchor,
  );
}
export function call_child_lazy_mount(
  ops,
  tree,
  scope,
  spec,
  parentDom,
  anchor,
  cursor,
) {
  return requireReg(regChildLazyMount, "child_engine.lazy_mount")(
    ops,
    tree,
    scope,
    spec,
    parentDom,
    anchor,
    cursor,
  );
}
export function call_child_lazy_patch(
  ops,
  tree,
  scope,
  oldMounted,
  inst,
  spec,
  parentDom,
  anchor,
) {
  return requireReg(regChildLazyPatch, "child_engine.lazy_patch")(
    ops,
    tree,
    scope,
    oldMounted,
    inst,
    spec,
    parentDom,
    anchor,
  );
}
export function call_lazy_status(lazyComp) {
  return requireReg(regLazyStatus, "child_engine.lazy_status")(lazyComp);
}
export function call_lazy_subscribe(lazyComp, cb) {
  return requireReg(regLazySubscribe, "child_engine.lazy_subscribe")(
    lazyComp,
    cb,
  );
}

let regHeadlessMount = null;
let regHeadlessPatch = null;
let regHeadlessRerender = null;
let regHeadlessLogicData = null;
let regHeadlessDefId = null;
let regHeadlessPartsFn = null;
let regHeadlessMakePartCtx = null;

export function register_headless_engine(
  mountFn,
  patchFn,
  rerenderFn,
  logicDataFn,
  defIdFn,
  partsFn,
  makePartCtxFn,
) {
  if (regHeadlessMount !== null) return undefined;
  regHeadlessMount = mountFn;
  regHeadlessPatch = patchFn;
  regHeadlessRerender = rerenderFn;
  regHeadlessLogicData = logicDataFn;
  regHeadlessDefId = defIdFn;
  regHeadlessPartsFn = partsFn;
  regHeadlessMakePartCtx = makePartCtxFn;
  return undefined;
}
export function call_headless_mount(
  ops,
  tree,
  scope,
  spec,
  parentDom,
  anchor,
  cursor,
) {
  return requireReg(regHeadlessMount, "headless_engine.mount")(
    ops,
    tree,
    scope,
    spec,
    parentDom,
    anchor,
    cursor,
  );
}
export function call_headless_patch(
  ops,
  tree,
  scope,
  oldMounted,
  inst,
  spec,
  parentDom,
  anchor,
) {
  return requireReg(regHeadlessPatch, "headless_engine.patch")(
    ops,
    tree,
    scope,
    oldMounted,
    inst,
    spec,
    parentDom,
    anchor,
  );
}
export function call_headless_rerender(ops, tree, inst) {
  return requireReg(regHeadlessRerender, "headless_engine.rerender")(
    ops,
    tree,
    inst,
  );
}
export function call_headless_logic_data(comp) {
  return requireReg(regHeadlessLogicData, "headless_engine.logic_data")(comp);
}
export function call_headless_def_id(comp) {
  return requireReg(regHeadlessDefId, "headless_engine.def_id")(comp);
}
export function call_headless_parts_fn(comp) {
  return requireReg(regHeadlessPartsFn, "headless_engine.parts_fn")(comp);
}
export function call_headless_make_part_ctx(ctx) {
  return requireReg(regHeadlessMakePartCtx, "headless_engine.make_part_ctx")(
    ctx,
  );
}

let regHeadTreeSync = null;
let regHeadTreeCompute = null;

export function register_head_tree_engine(syncFn, computeFn) {
  if (regHeadTreeSync !== null) return undefined;
  regHeadTreeSync = syncFn;
  regHeadTreeCompute = computeFn;
  return undefined;
}
export function call_head_tree_sync(env) {
  return requireReg(regHeadTreeSync, "head_engine.sync")(env);
}
export function call_head_tree_compute(env, fallback) {
  if (regHeadTreeCompute === null) return fallback;
  return regHeadTreeCompute(env, fallback);
}

let regSlotMount = null;
let regSlotFinish = null;
let regSlotRefresh = null;
let regSlotRefreshAll = null;

export function register_slot_engine(
  mountFn,
  finishFn,
  refreshFn,
  refreshAllFn,
) {
  if (regSlotMount !== null) return undefined;
  regSlotMount = mountFn;
  regSlotFinish = finishFn;
  regSlotRefresh = refreshFn;
  regSlotRefreshAll = refreshAllFn;
  return undefined;
}
export function call_slot_mount(ops, tree, scope, name, parentDom, anchor) {
  return requireReg(regSlotMount, "slot_engine.mount")(
    ops,
    tree,
    scope,
    name,
    parentDom,
    anchor,
  );
}
export function call_slot_finish(
  ops,
  tree,
  scope,
  name,
  owner,
  treeParent,
  prefix,
  slotVnode,
  inner,
  parentDom,
) {
  return requireReg(regSlotFinish, "slot_engine.finish")(
    ops,
    tree,
    scope,
    name,
    owner,
    treeParent,
    prefix,
    slotVnode,
    inner,
    parentDom,
  );
}
export function call_slot_refresh(ops, tree, owner, outlet, newVnode) {
  return requireReg(regSlotRefresh, "slot_engine.refresh")(
    ops,
    tree,
    owner,
    outlet,
    newVnode,
  );
}
export function call_slot_refresh_all(ops, tree, inst) {
  if (regSlotRefreshAll !== null) regSlotRefreshAll(ops, tree, inst);
  return undefined;
}
